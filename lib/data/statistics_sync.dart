import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'local_store.dart';
import '../dto/stats_dto.dart';

class StatisticsSync {
  static final instance = StatisticsSync();
  static const _defaultEndpoint = String.fromEnvironment('SYNC_API_URL');
  static const preference = 'share_statistics';
  StatisticsSync({
    String endpoint = _defaultEndpoint,
    http.Client Function()? clientFactory,
  }) : _uri = Uri.tryParse(endpoint),
       _clientFactory = clientFactory ?? http.Client.new;

  final Uri? _uri;
  final http.Client Function() _clientFactory;
  static bool get configured => instance._configured;
  bool get _configured =>
      _uri?.scheme == 'https' &&
      _uri!.host.isNotEmpty &&
      !_uri!.hasQuery &&
      !_uri!.hasFragment &&
      _uri!.userInfo.isEmpty;
  Future<void>? _running;

  Future<void> flush() =>
      _running ??= _upload().whenComplete(() => _running = null);

  Future<void> _upload() async {
    if (!_configured) return;
    final client = _clientFactory();
    try {
      final prefs = await SharedPreferences.getInstance();
      final db = await LocalStore.instance.database;
      final url = _uri!.replace(
        path: '${_uri!.path.replaceFirst(RegExp(r'/$'), '')}/v1/matches',
      );
      while (prefs.getBool(preference) == true) {
        final rows = await db.query(
          'matches',
          where: 'finished = 1 AND synced = 0',
          orderBy: 'id',
          limit: 10,
        );
        if (rows.isEmpty) return;
        final response = await client
            .post(
              url,
              headers: {'Content-Type': 'application/json'},
              body: jsonEncode({'matches': rows.map(_payload).toList()}),
            )
            .timeout(const Duration(seconds: 8));
        if (response.statusCode != 200) return;
        final body = jsonDecode(response.body) as Map<String, dynamic>;
        final acknowledged = (body['accepted'] as List)
            .whereType<String>()
            .toSet();
        final batch = db.batch();
        var updated = 0;
        for (final row in rows) {
          if (acknowledged.contains(row['sync_id'])) {
            batch.update(
              'matches',
              {'synced': 1},
              where: 'id = ? AND sync_id = ?',
              whereArgs: [row['id'], row['sync_id']],
            );
            updated++;
          }
        }
        if (updated == 0) return;
        await batch.commit(noResult: true);
      }
    } catch (_) {
      // Offline or temporary service failure. Try again on next launch.
    } finally {
      client.close();
    }
  }

  static Map<String, Object?> _payload(Map<String, Object?> row) {
    final data = LocalStore.decodeMatch(row);
    final players = (data['roster'] as List? ?? [])
        .cast<Map<String, dynamic>>();
    final stats = (data['stats'] as List).cast<Map<String, dynamic>>();
    final statsByPlayer = {for (final stat in stats) stat['playerId']: stat};
    final teamOneId = (data['teamOne'] as Map)['id'];
    final location = data['location'] as Map?;
    num? coarse(dynamic value) =>
        value is num ? num.parse(value.toStringAsFixed(2)) : null;
    return {
      'id': row['sync_id'],
      'date': data['matchDate'],
      'mode': data['gameMode'],
      'scores': [data['teamOneScore'], data['teamTwoScore']],
      'location': location == null
          ? null
          : {
              'city': location['city'],
              'latitude': coarse(location['latitude']),
              'longitude': coarse(location['longitude']),
            },
      'players': [
        for (final player in players)
          {
            'side': player['teamId'] == teamOneId ? 1 : 2,
            for (final key in StatsDTO.metricNames)
              key: statsByPlayer[player['id_player']]?[key] ?? 0,
          },
      ],
    };
  }
}
