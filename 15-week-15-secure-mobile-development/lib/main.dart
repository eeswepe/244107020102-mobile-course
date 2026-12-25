import 'dart:async';

import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/campus_app.dart';
import 'app/providers.dart';
import 'core/telemetry/telemetry_service.dart';
import 'features/push/data/services/push_service.dart'
    show firebaseMessagingBackgroundHandler;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  var firebaseReady = false;
  var telemetryReady = false;
  FlutterError.onError = (_) {
    unawaited(
      recordDiagnostic(
        DiagnosticCode.flutterError,
        firebaseReady: telemetryReady,
      ),
    );
  };
  PlatformDispatcher.instance.onError = (_, _) {
    unawaited(
      recordDiagnostic(
        DiagnosticCode.platformError,
        firebaseReady: telemetryReady,
      ),
    );
    return true;
  };
  try {
    await Firebase.initializeApp();
    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
    firebaseReady = true;
    await FirebaseAnalytics.instance.setAnalyticsCollectionEnabled(
      enableTelemetry,
    );
    await FirebaseCrashlytics.instance.setCrashlyticsCollectionEnabled(
      enableTelemetry,
    );
    telemetryReady = enableTelemetry;
  } catch (_) {
    if (kDebugMode) debugPrint('[Firebase] setup_incomplete');
  }
  runApp(
    ProviderScope(
      overrides: [
        firebaseReadyProvider.overrideWithValue(firebaseReady),
        telemetryReadyProvider.overrideWithValue(telemetryReady),
      ],
      child: const CampusApp(),
    ),
  );
}
