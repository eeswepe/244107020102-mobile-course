import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';

const appReleaseVersion = '1.3.0+4';
const enableTelemetry = bool.fromEnvironment('ENABLE_TELEMETRY');

class BetaTelemetryCheckException implements Exception {
  const BetaTelemetryCheckException(this.code);

  final String code;

  @override
  String toString() => 'BetaTelemetryCheckException($code)';
}

/// Nilai yang boleh keluar dari aplikasi untuk satu-satunya event manual.
Map<String, Object> sanitizeTelemetryParameters(Map<String, Object> raw) => {
  if (raw['screen_name'] == 'home') 'screen_name': 'home',
  if (raw['rating'] == 'helpful') 'rating': 'helpful',
  if (raw['rating'] == 'unhelpful') 'rating': 'unhelpful',
  if (raw['release_version'] == appReleaseVersion)
    'release_version': appReleaseVersion,
};

enum DiagnosticCode { flutterError, platformError, nonFatalError, betaProbe }

/// Hanya kode tetap yang diteruskan ke sink. Error, reason dan stack dari
/// caller bisa berisi header, payload, URL, atau nilai yang dimasukkan pengguna.
Future<void> recordDiagnostic(
  DiagnosticCode code, {
  required bool firebaseReady,
  NonFatalErrorRecorder? recorder,
}) async {
  if (firebaseReady) {
    try {
      if (recorder != null) {
        await recorder(code.name, StackTrace.empty, code.name);
      } else {
        await FirebaseCrashlytics.instance.recordError(
          code.name,
          StackTrace.empty,
          reason: code.name,
          fatal:
              code == DiagnosticCode.flutterError ||
              code == DiagnosticCode.platformError,
        );
      }
    } catch (_) {
      if (kDebugMode) debugPrint('[Telemetry] report_failed');
    }
  } else if (kDebugMode) {
    debugPrint('[Telemetry] ${code.name}');
  }
}

abstract interface class TelemetryService {
  bool get isFirebaseEnabled;

  Future<void> logEvent({
    required String name,
    Map<String, Object> parameters = const {},
  });

  Future<void> logBetaFeedbackSent({
    required String screenName,
    String rating = 'helpful',
  });

  Future<void> recordNonFatalError(
    Object error,
    StackTrace stackTrace, {
    required String reason,
  });

  Future<void> triggerTestFatalCrash();
}

typedef AnalyticsEventLogger = Future<void> Function(
  String name,
  Map<String, Object> parameters,
);
typedef NonFatalErrorRecorder = Future<void> Function(
  Object error,
  StackTrace stackTrace,
  String reason,
);
typedef FatalCrashTrigger = Future<void> Function();

class FirebaseTelemetryService implements TelemetryService {
  FirebaseTelemetryService({
    required this.firebaseReady,
    this.analyticsLogger,
    this.nonFatalRecorder,
    this.fatalCrashTrigger,
  });

  final bool firebaseReady;
  @visibleForTesting
  final AnalyticsEventLogger? analyticsLogger;
  @visibleForTesting
  final NonFatalErrorRecorder? nonFatalRecorder;
  @visibleForTesting
  final FatalCrashTrigger? fatalCrashTrigger;

  @override
  bool get isFirebaseEnabled => firebaseReady;

  @override
  Future<void> logEvent({
    required String name,
    Map<String, Object> parameters = const {},
  }) async {
    if (!firebaseReady || name != 'beta_feedback_sent') return;
    final safeParams = sanitizeTelemetryParameters(parameters);
    if (analyticsLogger case final logger?) {
      await logger('beta_feedback_sent', safeParams);
    } else {
      await FirebaseAnalytics.instance.logEvent(
        name: 'beta_feedback_sent',
        parameters: safeParams,
      );
    }
  }

  @override
  Future<void> logBetaFeedbackSent({
    required String screenName,
    String rating = 'helpful',
  }) => logEvent(
    name: 'beta_feedback_sent',
    parameters: {
      'screen_name': screenName,
      'rating': rating,
      'release_version': appReleaseVersion,
    },
  );

  @override
  Future<void> recordNonFatalError(
    Object error,
    StackTrace stackTrace, {
    required String reason,
  }) => recordDiagnostic(
    error is BetaTelemetryCheckException
        ? DiagnosticCode.betaProbe
        : DiagnosticCode.nonFatalError,
    firebaseReady: firebaseReady,
    recorder: nonFatalRecorder,
  );

  @override
  Future<void> triggerTestFatalCrash() async {
    if (!kDebugMode || !firebaseReady) return;
    if (fatalCrashTrigger case final trigger?) {
      await trigger();
    } else {
      FirebaseCrashlytics.instance.crash();
    }
  }
}
