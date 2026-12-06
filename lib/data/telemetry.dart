import 'dart:async';

import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';

class Telemetry {
  static final instance = Telemetry();
  static bool get configured =>
      !kIsWeb &&
      defaultTargetPlatform == TargetPlatform.android &&
      const bool.fromEnvironment('ENABLE_FIREBASE');

  bool _enabled = false;

  Future<void> configure(bool enabled) async {
    _enabled = false;
    if (!configured || (Firebase.apps.isEmpty && !enabled)) return;
    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp();
      }
      await FirebaseAnalytics.instance.setAnalyticsCollectionEnabled(enabled);
      if (defaultTargetPlatform == TargetPlatform.android) {
        await FirebaseCrashlytics.instance
            .setCrashlyticsCollectionEnabled(enabled);
        if (!enabled) await FirebaseCrashlytics.instance.deleteUnsentReports();
      }
      _enabled = enabled;
      if (enabled) logEvent(name: 'scout_diagnostics_started');
    } catch (_) {
      debugPrint('Firebase indisponível.');
    }
  }

  Future<void> _send(Future<void> Function() send) async {
    if (!_enabled) return;
    try {
      await send();
    } catch (_) {
      debugPrint('Evento de diagnóstico indisponível.');
    }
  }

  void logEvent({required String name, Map<String, Object?>? parameters}) {
    // Legacy callers pass names, IDs and locations. Only the event name leaves the device.
    unawaited(_send(() => FirebaseAnalytics.instance.logEvent(name: name)));
  }

  void logScreenView(
      {String? screenName,
      String? screenClass,
      Map<String, Object?>? parameters}) {
    unawaited(_send(() => FirebaseAnalytics.instance.logScreenView(
          screenName: screenName,
          screenClass: screenClass,
        )));
  }

  void log(String message) {
    // Legacy message strings may contain private data.
  }

  void recordError(
    Object error,
    StackTrace? stack, {
    String? reason,
    bool fatal = false,
    Iterable<Object> information = const [],
  }) {
    if (defaultTargetPlatform != TargetPlatform.android) return;
    unawaited(_send(() => FirebaseCrashlytics.instance.recordError(
          error.runtimeType.toString(),
          stack,
          fatal: fatal,
        )));
  }
}
