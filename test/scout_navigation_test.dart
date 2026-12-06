import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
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
    expect(find.text('Histórico'), findsOneWidget);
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

  testWidgets('os modos do Figma aparecem em cartões sem imagens de fundo', (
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
    expect(find.byType(Image), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
