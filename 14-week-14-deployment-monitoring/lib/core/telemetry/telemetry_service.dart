import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';

/// Versi rilis kandidat beta saat ini (selaras dengan `pubspec.yaml`).
const appReleaseVersion = '1.2.0+3';

/// Exception buatan yang tidak sensitif untuk memverifikasi pelaporan
/// error non-fatal di Firebase Crashlytics tanpa mencampur data pribadi.
class BetaTelemetryCheckException implements Exception {
  const BetaTelemetryCheckException(this.code);

  final String code;

  @override
  String toString() => 'BetaTelemetryCheckException($code)';
}

/// Daftar kunci yang dilarang dikirim ke Analytics atau Crashlytics.
const _blockedKeys = <String>{
  'email',
  'password',
  'pass',
  'token',
  'access_token',
  'refresh_token',
  'fcm_token',
  'api_key',
  'authorization',
  'cookie',
  'phone',
  'nim',
  'secret',
  'user_id',
  'feedback_text',
  'message',
  'payload',
};

final _emailPattern = RegExp(r'[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}');
final _bearerPattern = RegExp(r'\bBearer\s+\S+', caseSensitive: false);
final _jwtPattern = RegExp(
  r'\beyJ[A-Za-z0-9_-]{8,}\.[A-Za-z0-9_-]{8,}\.[A-Za-z0-9_-]{8,}\b',
);

/// Menyaring parameter event agar tidak ada kredensial atau data pribadi (PII)
/// yang terkirim ke layanan telemetry.
Map<String, Object> sanitizeTelemetryParameters(Map<String, Object> raw) {
  final sanitized = <String, Object>{};
  for (final entry in raw.entries) {
    final normalizedKey = entry.key.trim().toLowerCase();
    if (normalizedKey.isEmpty || _blockedKeys.contains(normalizedKey)) {
      continue;
    }
    final value = entry.value;
    if (value is String) {
      if (_containsSensitiveText(value)) {
        continue;
      }
      final trimmed = value.trim();
      if (trimmed.isEmpty || trimmed.length > 64) {
        continue;
      }
      sanitized[normalizedKey] = trimmed;
    } else if (value is num) {
      sanitized[normalizedKey] = value;
    }
  }
  return sanitized;
}

bool _containsSensitiveText(String value) =>
    _emailPattern.hasMatch(value) ||
    _bearerPattern.hasMatch(value) ||
    _jwtPattern.hasMatch(value);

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

/// Implementasi telemetry berbasis Firebase Crashlytics & Firebase Analytics.
///
/// Ketika Firebase belum terkonfigurasi (misalnya di runner CI tanpa
/// `google-services.json`), pemanggilan jatuh secara aman ke log debug lokal.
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
    final safeParams = sanitizeTelemetryParameters(parameters);
    if (!firebaseReady) {
      debugPrint('[Telemetry][Local] event=$name params=$safeParams');
      return;
    }
    final logger = analyticsLogger;
    if (logger != null) {
      await logger(name, safeParams);
      return;
    }
    await FirebaseAnalytics.instance.logEvent(
      name: name,
      parameters: safeParams,
    );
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
  }) async {
    if (!firebaseReady) {
      debugPrint('[Telemetry][Local] non_fatal reason=$reason error=$error');
      return;
    }
    final recorder = nonFatalRecorder;
    if (recorder != null) {
      await recorder(error, stackTrace, reason);
      return;
    }
    await FirebaseCrashlytics.instance.recordError(
      error,
      stackTrace,
      reason: reason,
      fatal: false,
    );
  }

  @override
  Future<void> triggerTestFatalCrash() async {
    if (!firebaseReady) {
      debugPrint('[Telemetry][Local] fatal crash test dilewati (non-Firebase)');
      return;
    }
    final trigger = fatalCrashTrigger;
    if (trigger != null) {
      await trigger();
      return;
    }
    FirebaseCrashlytics.instance.crash();
  }
}
