import 'dart:async';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'data/statistics_sync.dart';
import 'data/telemetry.dart';
import 'view/createTeamScreen.dart';
import 'view/data_settings.dart';
import 'view/historyScreen.dart';
import 'view/mainScreen.dart';
import 'view/scout_theme.dart';
import 'view/scout_scaffold.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    Telemetry.instance.recordError(
      details.exception,
      details.stack,
      fatal: true,
    );
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    Telemetry.instance.recordError(error, stack, fatal: true);
    return false;
  };
  runApp(const OrangeScoutApp());
  WidgetsBinding.instance.addPostFrameCallback((_) {
    unawaited(StatisticsSync.instance.flush());
    unawaited(_initializeTelemetry());
  });
}

Future<void> _initializeTelemetry() async {
  final prefs = await SharedPreferences.getInstance();
  await Telemetry.instance.configure(
    prefs.getBool(DataSettings.telemetryPreference) ?? false,
  );
}

class OrangeScoutApp extends StatelessWidget {
  const OrangeScoutApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'Orange Scout',
    theme: scoutTheme(),
    home: const MainScreen(),
    routes: {
      '/main': (context) {
        final tab = ModalRoute.of(context)?.settings.arguments;
        return MainScreen(initialTab: tab is ScoutTab ? tab.index : 0);
      },
      '/history': (_) => const HistoryScreen(),
      '/createTeam': (_) => const CreateTeamScreen(teamId: null),
    },
  );
}
