import 'dart:async';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'data/statistics_sync.dart';
import 'data/local_store.dart';
import 'view/app_language.dart';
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

class OrangeScoutApp extends StatefulWidget {
  const OrangeScoutApp({super.key});

  @override
  State<OrangeScoutApp> createState() => _OrangeScoutAppState();
}

class _OrangeScoutAppState extends State<OrangeScoutApp> {
  late final _initialLanguage = LocalStore.instance.readLanguage();
  String? _currentLanguage;

  Future<void> _changeLanguage(String code) async {
    await LocalStore.instance.saveLanguage(code);
    if (mounted) setState(() => _currentLanguage = code);
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<String?>(
    future: _initialLanguage,
    builder: (context, snapshot) {
      final code = _currentLanguage ?? snapshot.data;
      return AppLanguage(
        change: _changeLanguage,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          title: 'Orange Scout',
          theme: scoutTheme(),
          supportedLocales: const [Locale('en'), Locale('pt', 'BR')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          locale: code == 'pt' ? const Locale('pt', 'BR') : const Locale('en'),
          home: snapshot.connectionState != ConnectionState.done
              ? const Scaffold(body: Center(child: CircularProgressIndicator()))
              : code == null
              ? const LanguageSetup()
              : const MainScreen(),
          routes: {
            '/main': (context) {
              final tab = ModalRoute.of(context)?.settings.arguments;
              return MainScreen(initialTab: tab is ScoutTab ? tab.index : 0);
            },
            '/history': (_) => const HistoryScreen(),
            '/createTeam': (_) => const CreateTeamScreen(teamId: null),
          },
        ),
      );
    },
  );
}
