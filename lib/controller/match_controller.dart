import 'dart:convert';

import '../data/local_store.dart';
import '../dto/match_dto.dart';
import '../dto/stats_dto.dart';
import 'player_controller.dart';
import 'team_controller.dart';

class MatchController {
  MatchDTO _match(Map<String, Object?> row) {
    final data = LocalStore.decodeMatch(row);
    data['idMatch'] = row['id'];
    if (data['location'] case final Map<String, dynamic> location) {
      location['id'] = row['id'];
    }
    return MatchDTO.fromJson(data);
  }

  Future<List<MatchDTO>> fetchUserMatches() async {
    final db = await LocalStore.instance.database;
    return (await db.query(
      'matches',
      where: 'finished = 1',
      orderBy: 'id DESC',
    )).map(_match).toList();
  }

  Future<MatchDTO?> checkLastUnfinishedMatch() async {
    final db = await LocalStore.instance.database;
    final rows = await db.query(
      'matches',
      where: 'finished = 0',
      orderBy: 'id DESC',
      limit: 1,
    );
    return rows.isEmpty ? null : _match(rows.single);
  }

  Future<MatchDTO?> getMatchById(int matchId) async {
    final db = await LocalStore.instance.database;
    final rows = await db.query(
      'matches',
      where: 'id = ?',
      whereArgs: [matchId],
    );
    return rows.isEmpty ? null : _match(rows.single);
  }

  Future<List<StatsDTO>?> fetchMatchStats(int matchId) async =>
      (await getMatchById(matchId))?.stats;

  Future<int?> saveOrUpdateMatch(MatchDTO match) async {
    final id = match.idMatch;
    final db = await LocalStore.instance.database;
    final roster = id == null
        ? [
            ...await PlayerController().fetchPlayersByTeamId(match.teamOne.id!),
            ...await PlayerController().fetchPlayersByTeamId(match.teamTwo.id!),
          ]
        : match.roster;
    return db.transaction((tx) async {
      final previous = id == null
          ? null
          : (await tx.query(
              'matches',
              where: 'id = ?',
              whereArgs: [id],
            )).firstOrNull;
      if (id != null && previous == null) return null;
      if (previous?['finished'] == 1) return id;
      final old = previous == null ? null : LocalStore.decodeMatch(previous);
      final players = old?['roster'] ?? roster.map((p) => p.toJson()).toList();
      final values = {
        'finished': match.finished ? 1 : 0,
        'data': jsonEncode({
          ...match.toJson(),
          'roster': players,
          'matchDate': old?['matchDate'] ?? match.matchDate,
          'location': match.location?.toJson() ?? old?['location'],
        }),
      };
      if (id == null)
        return tx.insert('matches', {
          ...values,
          'sync_id': LocalStore.newSyncId(),
        });
      await tx.update('matches', values, where: 'id = ?', whereArgs: [id]);
      return id;
    });
  }

  Future<bool> finishMatch(int id) async {
    final db = await LocalStore.instance.database;
    return db.transaction((tx) async {
      final rows = await tx.query('matches', where: 'id = ?', whereArgs: [id]);
      if (rows.isEmpty) return false;
      final data = LocalStore.decodeMatch(rows.single)..['finished'] = true;
      await tx.update(
        'matches',
        {'finished': 1, 'data': jsonEncode(data)},
        where: 'id = ?',
        whereArgs: [id],
      );
      return true;
    });
  }

  Future<bool> deleteMatch(int matchId) async {
    final db = await LocalStore.instance.database;
    return await db.delete('matches', where: 'id = ?', whereArgs: [matchId]) >
        0;
  }

  Future<bool> validateStartGame() async =>
      (await TeamController().fetchUserTeams()).length >= 2;
}
