import 'package:campus_notify/app/providers.dart';
import 'package:campus_notify/core/telemetry/telemetry_service.dart';
import 'package:campus_notify/features/monitoring/presentation/widgets/beta_monitoring_card.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class FakeTelemetryService implements TelemetryService {
  FakeTelemetryService({this.isFirebaseEnabled = true});

  @override
  final bool isFirebaseEnabled;

  final List<(String, Map<String, Object>)> events = [];
  final List<(Object, String)> nonFatalErrors = [];
  int fatalCrashCalls = 0;

  @override
  Future<void> logEvent({
    required String name,
    Map<String, Object> parameters = const {},
  }) async {
    events.add((name, sanitizeTelemetryParameters(parameters)));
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
    nonFatalErrors.add((error, reason));
  }

  @override
  Future<void> triggerTestFatalCrash() async {
    fatalCrashCalls++;
  }
}

void main() {
  group('sanitizeTelemetryParameters', () {
    test('hanya menerima nama field dan nilai telemetry yang diizinkan', () {
      final result = sanitizeTelemetryParameters({
        'screen_name': 'home',
        'rating': 'helpful',
        'count': 2,
        'email': 'mahasiswa@kampus.test',
        'password': 'secret-password',
        'token': 'abc123token',
        'api_key': 'AIzaSyFakeKey',
        'feedback_text': 'Isi pesan pribadi user',
        'nim': '000000000123',
        'note': 'Hubungi dosen@kampus.test',
        'auth_header': 'Bearer secret_token_value',
      });

      expect(result, {'screen_name': 'home', 'rating': 'helpful'});
    });

    test('mengabaikan string kosong atau terlalu panjang', () {
      final result = sanitizeTelemetryParameters({
        'screen_name': 'home',
        'empty': '   ',
        'oversized': 'a' * 100,
      });

      expect(result, {'screen_name': 'home'});
    });
  });

  group('FirebaseTelemetryService', () {
    test(
      'mengirim event ter-sanitasi, non-fatal, dan fatal saat Firebase aktif',
      () async {
        final loggedEvents = <(String, Map<String, Object>)>[];
        final recordedErrors = <(Object, String)>[];
        var crashTriggered = false;

        final service = FirebaseTelemetryService(
          firebaseReady: true,
          analyticsLogger: (name, params) async {
            loggedEvents.add((name, params));
          },
          nonFatalRecorder: (error, _, reason) async {
            recordedErrors.add((error, reason));
          },
          fatalCrashTrigger: () async {
            crashTriggered = true;
          },
        );

        await service.logBetaFeedbackSent(screenName: 'home');
        await service.recordNonFatalError(
          const BetaTelemetryCheckException('probe'),
          StackTrace.empty,
          reason: 'cek non-fatal',
        );
        await service.triggerTestFatalCrash();

        expect(loggedEvents, hasLength(1));
        expect(loggedEvents.single.$1, 'beta_feedback_sent');
        expect(loggedEvents.single.$2, {
          'screen_name': 'home',
          'rating': 'helpful',
          'release_version': appReleaseVersion,
        });
        expect(recordedErrors, hasLength(1));
        expect(recordedErrors.single.$1, 'betaProbe');
        expect(recordedErrors.single.$2, 'betaProbe');
        expect(crashTriggered, isTrue);
      },
    );

    test('sink menolak nama bebas serta menyingkirkan exception, reason, dan stack mentah', () async {
      var sentEvent = false;
      final diagnostics = <(Object, String, String)>[];
      final service = FirebaseTelemetryService(
        firebaseReady: true,
        analyticsLogger: (_, _) async => sentEvent = true,
        nonFatalRecorder: (error, stack, reason) async {
          diagnostics.add((error, stack.toString(), reason));
        },
      );
      await service.logEvent(name: 'UNSAFE_MARKER');
      await service.recordNonFatalError(
        StateError('UNSAFE_MARKER'),
        StackTrace.fromString('UNSAFE_MARKER'),
        reason: 'UNSAFE_MARKER',
      );
      expect(sanitizeTelemetryParameters({'rating': 'UNSAFE_MARKER'}), isEmpty);
      expect(sentEvent, isFalse);
      expect(diagnostics, [('nonFatalError', '', 'nonFatalError')]);
    });

    test(
      'jatuh aman tanpa memanggil SDK saat Firebase belum dikonfigurasi',
      () async {
        var sdkCalled = false;
        final service = FirebaseTelemetryService(
          firebaseReady: false,
          analyticsLogger: (_, _) async => sdkCalled = true,
          nonFatalRecorder: (_, _, _) async => sdkCalled = true,
          fatalCrashTrigger: () async => sdkCalled = true,
        );

        await service.logBetaFeedbackSent(screenName: 'home');
        await service.recordNonFatalError(
          const BetaTelemetryCheckException('probe'),
          StackTrace.empty,
          reason: 'cek lokal',
        );
        await service.triggerTestFatalCrash();

        expect(service.isFirebaseEnabled, isFalse);
        expect(sdkCalled, isFalse);
      },
    );
  });

  group('BetaMonitoringCard widget', () {
    Widget buildCard(TelemetryService service) => ProviderScope(
      overrides: [telemetryServiceProvider.overrideWithValue(service)],
      child: const MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(child: BetaMonitoringCard()),
        ),
      ),
    );

    testWidgets('tombol feedback mengirim event beta_feedback_sent tanpa PII', (
      tester,
    ) async {
      final fake = FakeTelemetryService();
      await tester.pumpWidget(buildCard(fake));

      await tester.tap(find.byKey(const ValueKey('beta-feedback-button')));
      await tester.pumpAndSettle();

      expect(fake.events, hasLength(1));
      expect(fake.events.single.$1, 'beta_feedback_sent');
      expect(fake.events.single.$2, {
        'screen_name': 'home',
        'rating': 'helpful',
        'release_version': appReleaseVersion,
      });
      expect(
        find.text('Event beta_feedback_sent terkirim ke Firebase Analytics.'),
        findsOneWidget,
      );
    });

    testWidgets('tombol non-fatal merekam BetaTelemetryCheckException', (
      tester,
    ) async {
      final fake = FakeTelemetryService();
      await tester.pumpWidget(buildCard(fake));

      await tester.tap(find.byKey(const ValueKey('non-fatal-error-button')));
      await tester.pumpAndSettle();

      expect(fake.nonFatalErrors, hasLength(1));
      expect(fake.nonFatalErrors.single.$1, isA<BetaTelemetryCheckException>());
      expect(
        find.text('Error non-fatal terkirim ke Firebase Crashlytics.'),
        findsOneWidget,
      );
    });

    testWidgets('uji crash fatal membutuhkan konfirmasi dialog', (
      tester,
    ) async {
      final fake = FakeTelemetryService();
      await tester.pumpWidget(buildCard(fake));

      await tester.tap(find.byKey(const ValueKey('fatal-crash-button')));
      await tester.pumpAndSettle();
      expect(find.text('Uji Crash Fatal?'), findsOneWidget);

      await tester.tap(find.text('Batal'));
      await tester.pumpAndSettle();
      expect(fake.fatalCrashCalls, 0);

      await tester.tap(find.byKey(const ValueKey('fatal-crash-button')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Picu Crash Uji'));
      await tester.pumpAndSettle();
      expect(fake.fatalCrashCalls, 1);
    });
  });
}
