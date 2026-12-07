import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orange_scout/dto/player_dto.dart';
import 'package:orange_scout/dto/stats_dto.dart';
import 'package:orange_scout/dto/match_action.dart';
import 'package:orange_scout/dto/team_dto.dart';
import 'package:orange_scout/view/gameScreen.dart';
import 'package:orange_scout/view/scout_scaffold.dart';
import 'package:orange_scout/view/scout_theme.dart';
import 'package:orange_scout/view/selectGameScreen.dart';

void main() {
  testWidgets('os três atalhos permanecem acessíveis em telas secundárias', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: scoutTheme(),
        home: const ScoutScaffold(
          tab: ScoutTab.teams,
          body: Center(child: Text('Editar elenco')),
        ),
        routes: {
          '/main': (context) => Scaffold(
            body: Text(
              (ModalRoute.of(context)!.settings.arguments! as ScoutTab).label,
            ),
          ),
        },
      ),
    );

    for (final tab in ScoutTab.values) {
      expect(find.byKey(ValueKey('nav-${tab.name}')), findsOneWidget);
    }
    await tester.tap(find.byKey(const ValueKey('nav-history')));
    await tester.pumpAndSettle();
    expect(find.text('Editar elenco'), findsNothing);
    expect(find.text('History'), findsOneWidget);
  });

  testWidgets(
    'a barra compacta em paisagem aguarda o salvamento antes de sair',
    (tester) async {
      tester.view.physicalSize = const Size(720, 360);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final save = Completer<bool>();

      await tester.pumpWidget(
        MaterialApp(
          theme: scoutTheme(),
          home: ScoutScaffold(
            tab: ScoutTab.modes,
            beforeTabChange: () => save.future,
            body: const Center(child: Text('Partida em andamento')),
          ),
          routes: {'/main': (_) => const Scaffold(body: Text('Destino'))},
        ),
      );

      await tester.tap(find.byKey(const ValueKey('nav-teams')));
      await tester.pump();
      expect(find.text('Partida em andamento'), findsOneWidget);
      save.complete(true);
      await tester.pumpAndSettle();
      expect(find.text('Destino'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('os modos do Figma aparecem em cartões com fotos de fundo', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: scoutTheme(),
        home: const ScoutScaffold(
          tab: ScoutTab.modes,
          body: SelectGameScreen(),
        ),
      ),
    );
    expect(find.text('5 × 5'), findsOneWidget);
    expect(find.text('3 × 3'), findsOneWidget);
    expect(find.text('1 × 1'), findsOneWidget);
    expect(find.byType(Image), findsNWidgets(3));
    final first = tester.getRect(find.byKey(const ValueKey('mode-5')));
    final last = tester.getRect(find.byKey(const ValueKey('mode-1')));
    final content = tester.getRect(find.byType(SelectGameScreen));
    expect(first.height, 140);
    expect(first.center.dx, content.center.dx);
    expect((first.top + last.bottom) / 2, closeTo(content.center.dy, 1));
    expect(tester.takeException(), isNull);
  });

  for (final legacy in [false, true]) {
    testWidgets(
      legacy
          ? 'restores legacy totals in landscape'
          : 'restores saved cards in landscape',
      (tester) async {
        tester.view.physicalSize = const Size(640, 280);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          MaterialApp(
            theme: scoutTheme(),
            home: GameScreen(
              team1: TeamDTO(id: 1, teamName: 'Home', abbreviation: 'HOM'),
              team2: TeamDTO(id: 2, teamName: 'Away', abbreviation: 'AWY'),
              startersTeam1: [
                PlayerDTO(
                  idPlayer: 1,
                  playerName: 'Iago José',
                  jerseyNumber: '22',
                ),
              ],
              startersTeam2: [
                PlayerDTO(
                  idPlayer: 2,
                  playerName: 'Li Silva',
                  jerseyNumber: '33',
                ),
              ],
              gameMode: '1x1',
              initialPlayerStats: legacy
                  ? [
                      StatsDTO.fromJson({
                        'playerId': 2,
                        for (final key in StatsDTO.metricNames)
                          key: key == 'assists' ? 2 : 0,
                      }),
                    ]
                  : [],
              initialActions: legacy
                  ? const []
                  : const [
                      MatchAction(
                        side: 2,
                        stat: 'assists',
                        player: 'Li S',
                        count: 2,
                      ),
                    ],
              userId: 1,
              teamOneScore: 0,
              teamTwoScore: 0,
            ),
          ),
        );
        for (final tab in ScoutTab.values) {
          expect(find.byKey(ValueKey('nav-${tab.name}')), findsNothing);
        }
        expect(find.text('Li S'), findsOneWidget);
        expect(find.text('Assist ×2'), findsOneWidget);
        await tester.tap(find.text('22'));
        await tester.tap(find.byKey(const ValueKey('score-1')));
        await tester.pump();
        expect(find.text('1 point made'), findsOneWidget);
        expect(find.text('Iag J'), findsOneWidget);
        await tester.tap(find.byTooltip('Options'));
        await tester.pumpAndSettle();
        expect(find.text('Finish match'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('the navigation labels follow the configured locale', (
    tester,
  ) async {
    Widget app(Locale locale) => MaterialApp(
      locale: locale,
      supportedLocales: const [Locale('en'), Locale('pt', 'BR')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: scoutTheme(),
      home: const ScoutScaffold(tab: ScoutTab.modes, body: SizedBox.expand()),
    );

    await tester.pumpWidget(app(const Locale('en')));
    await tester.pumpAndSettle();
    expect(find.text('Game modes'), findsOneWidget);
    await tester.pumpWidget(app(const Locale('pt', 'BR')));
    await tester.pumpAndSettle();
    expect(find.text('Modos de jogo'), findsOneWidget);
  });
}
