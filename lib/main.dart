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

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    Telemetry.instance
        .recordError(details.exception, details.stack, fatal: true);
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
  await Telemetry.instance
      .configure(prefs.getBool(DataSettings.telemetryPreference) ?? false);
}

class OrangeScoutApp extends StatelessWidget {
  const OrangeScoutApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'Orange Scout',
        theme:
            ThemeData(colorSchemeSeed: Colors.deepOrange, fontFamily: 'Inter'),
        home: const MainScreen(),
        routes: {
          '/main': (_) => const MainScreen(),
          '/history': (_) => const HistoryScreen(),
          '/createTeam': (_) => const CreateTeamScreen(teamId: null),
        },
      );
}
