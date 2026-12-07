import 'dart:convert';
import 'dart:io';
import 'dart:ffi';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:orange_scout/controller/match_controller.dart';
import 'package:orange_scout/controller/player_controller.dart';
import 'package:orange_scout/controller/team_controller.dart';
import 'package:orange_scout/data/local_store.dart';
import 'package:orange_scout/data/statistics_sync.dart';
import 'package:orange_scout/dto/location_dto.dart';
import 'package:orange_scout/dto/match_dto.dart';
import 'package:orange_scout/dto/match_action.dart';
import 'package:orange_scout/dto/stats_dto.dart';
import 'package:orange_scout/dto/team_dto.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:sqlite3/open.dart';

void _initializeSqlite() {
  sqfliteFfiInit();
  if (Platform.isLinux) {
    open.overrideFor(
      OperatingSystem.linux,
      () => DynamicLibrary.open('libsqlite3.so.0'),
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('reserva, substituição e fila idempotente independem da rede', () async {
    final factory = createDatabaseFactoryFfi(ffiInit: _initializeSqlite);
    databaseFactory = factory;
    final temp = await Directory.systemTemp.createTemp('orange-scout-sqlite-');
    await factory.setDatabasesPath(temp.path);
    addTearDown(() async {
      await (await LocalStore.instance.database).close();
      await temp.delete(recursive: true);
    });
    SharedPreferences.setMockInitialValues({StatisticsSync.preference: true});
    expect(await LocalStore.instance.readLanguage(), isNull);
    await LocalStore.instance.saveLanguage('pt');
    expect(await LocalStore.instance.readLanguage(), 'pt');
    await LocalStore.instance.saveLanguage('en');
    expect(await LocalStore.instance.readLanguage(), 'en');

    final teams = TeamController();
    final players = PlayerController();
    final matches = MatchController();

    for (final name in ['Casa', 'Visitante']) {
      expect(
        (await teams.saveOrUpdateTeam(
          TeamDTO(teamName: name, abbreviation: name.substring(0, 3)),
        )).success,
        isTrue,
      );
    }
    final [home, away] = await teams.fetchUserTeams();
    for (final (name, number, team) in [
      ('Ana', '1', home),
      ('Bia', '2', home),
      ('Caio', '3', away),
    ]) {
      expect(
        (await players.addPlayer(
          playerName: name,
          jerseyNumber: number,
          teamId: team.id!,
        )).success,
        isTrue,
      );
    }
    final [starter, reserve] = await players.fetchPlayersByTeamId(home.id!);
    final [opponent] = await players.fetchPlayersByTeamId(away.id!);
    MatchDTO match({int? id, required bool finished}) => MatchDTO(
      idMatch: id,
      gameMode: '1x1',
      matchDate: '2026-12-06',
      teamOneScore: 2,
      teamTwoScore: 0,
      teamOne: home,
      teamTwo: away,
      startersTeam1: [finished ? reserve : starter],
      startersTeam2: [opponent],
      location: LocationDTO(
        city: 'Natal',
        latitude: -5.79448,
        longitude: -35.211,
        venueName: 'Natal',
      ),
      finished: finished,
      actions: const [MatchAction(side: 1, stat: 'twoPointers', player: 'Ana')],
      stats: [
        StatsDTO(
          playerId: starter.idPlayer,
          threePointers: 0,
          twoPointers: 1,
          onePointers: 0,
          missedThreePointers: 0,
          missedTwoPointers: 0,
          missedOnePointers: 0,
          steals: 0,
          turnovers: 0,
          blocks: 0,
          assists: 0,
          offensiveRebounds: 0,
          defensiveRebounds: 0,
          fouls: 0,
          courtSeconds: 54,
        ),
      ],
    );
    final id = (await matches.saveOrUpdateMatch(match(finished: false)))!;
    final resumed = (await matches.checkLastUnfinishedMatch())!;
    expect(resumed.roster.length, 3);
    expect(resumed.actions.single.toJson(), {
      'side': 1,
      'stat': 'twoPointers',
      'player': 'Ana',
      'count': 1,
    });
    expect(
      MatchDTO.fromJson(resumed.toJson()..remove('actions')).actions,
      isEmpty,
    );
    expect(await matches.saveOrUpdateMatch(match(id: id, finished: true)), id);
    expect((await matches.fetchUserMatches()).single.roster.length, 3);
    expect(await matches.checkLastUnfinishedMatch(), isNull);

    final sent = <String>[];
    var online = false;
    final sync = StatisticsSync(
      endpoint: 'https://sync.example.test',
      clientFactory: () => MockClient((request) async {
        expect(request.url.path, '/v1/matches');
        final record =
            (jsonDecode(request.body)['matches'] as List).single as Map;
        sent.add(record['id'] as String);
        expect(record['players'].length, 3);
        expect(record['players'].first['courtSeconds'], 54);
        expect(record['players'][1]['courtSeconds'], 0);
        expect(record['location']['city'], 'Natal');
        expect(record['location']['latitude'], -5.79);
        expect(request.body, isNot(contains('Ana')));
        expect(request.body, isNot(contains('Casa')));
        return online
            ? http.Response(
                jsonEncode({
                  'accepted': [record['id']],
                }),
                200,
              )
            : http.Response('', 503);
      }),
    );

    await sync.flush();
    online = true;
    await Future.wait([sync.flush(), sync.flush()]);
    await sync.flush();
    expect(sent.length, 2);
    expect(sent.first, sent.last);
    expect((await matches.fetchUserMatches()).single.idMatch, id);
  });
}
