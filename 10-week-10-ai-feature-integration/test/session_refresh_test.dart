import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:campus_notify/core/failures.dart';
import 'package:campus_notify/features/auth/domain/entities/session.dart';
import 'package:campus_notify/features/auth/domain/repositories/auth_repository.dart';
import 'package:campus_notify/features/auth/domain/repositories/session_repository.dart';
import 'package:campus_notify/shared/network/api_client.dart';
import 'package:campus_notify/shared/network/mock_campus_api.dart';

class InMemorySessions implements SessionRepository {
  InMemorySessions({this.stored});

  Session? stored;
  int saveCount = 0;
  int clearCount = 0;

  @override
  Future<Session?> read() async => stored;

  @override
  Future<void> save(Session session) async {
    saveCount++;
    stored = session;
  }

  @override
  Future<void> clear() async {
    clearCount++;
    stored = null;
  }
}

/// Tidak pernah menyimpan token baru: mensimulasikan server yang tetap
/// menolak token hasil refresh.
class AlwaysExpiredSessions extends InMemorySessions {
  AlwaysExpiredSessions({required super.stored});

  @override
  Future<void> save(Session session) async => saveCount++;
}

class FakeAuth implements AuthRepository {
  FakeAuth({this.dead = false});

  /// Bila `true`, refresh token dianggap dicabut server.
  bool dead;

  int refreshCalls = 0;

  @override
  Future<({Session? session, Failure? failure})> login({
    required String email,
    required String password,
  }) => throw UnimplementedError();

  @override
  Future<({String? access, Failure? failure})> refresh(
    String refreshToken,
  ) async {
    refreshCalls++;
    if (dead) {
      return (
        access: null,
        failure: const AuthFailure('Refresh token sudah kedaluwarsa.'),
      );
    }
    return (access: 'mock-access-renewed', failure: null);
  }
}

void main() {
  group('Interceptor refresh-once-on-401', () {
    test('401 memicu refresh lalu retry dan berhasil', () async {
      final sessions = InMemorySessions(
        stored: const Session(access: 'token-lama', refresh: 'refresh-valid'),
      );
      final api = MockCampusApi()..expireAccessToken('token-lama');
      var refreshed = 0;
      var expired = 0;

      final dio = buildApiClient(
        sessions: sessions,
        auth: FakeAuth(),
        adapter: api,
        onSessionExpired: () => expired++,
        onSessionRefreshed: () => refreshed++,
      );

      final response = await dio.get<Map<String, dynamic>>('/profile');

      expect(response.statusCode, 200);
      expect(api.unauthorizedCount, 1, reason: '401 hanya sekali');
      expect(sessions.stored?.access, 'mock-access-renewed');
      expect(sessions.clearCount, 0);
      expect(refreshed, 1);
      expect(expired, 0);
    });

    test(
      'request tidak berputar tanpa henti saat token tetap ditolak',
      () async {
        final sessions = AlwaysExpiredSessions(
          stored: const Session(access: 'token-lama', refresh: 'refresh-valid'),
        );
        final api = MockCampusApi()..expireAccessToken('token-lama');
        var expired = 0;

        final dio = buildApiClient(
          sessions: sessions,
          auth: FakeAuth(),
          adapter: api,
          onSessionExpired: () => expired++,
        );

        await expectLater(
          dio.get<Map<String, dynamic>>('/profile'),
          throwsA(isA<DioException>()),
        );

        // Satu 401 awal + satu 401 pada percobaan ulang, lalu berhenti.
        expect(api.unauthorizedCount, 2);
        expect(expired, 1);
        expect(
          sessions.clearCount,
          1,
          reason: 'sesi dibersihkan untuk login ulang',
        );
      },
    );

    test(
      'refresh token mati membersihkan sesi dan memaksa login ulang',
      () async {
        final sessions = InMemorySessions(
          stored: const Session(access: 'token-lama', refresh: 'refresh-valid'),
        );
        final api = MockCampusApi()..expireAccessToken('token-lama');
        final auth = FakeAuth(dead: true);
        var expired = 0;

        final dio = buildApiClient(
          sessions: sessions,
          auth: auth,
          adapter: api,
          onSessionExpired: () => expired++,
        );

        await expectLater(
          dio.get<Map<String, dynamic>>('/profile'),
          throwsA(isA<DioException>()),
        );

        expect(auth.refreshCalls, 1);
        expect(expired, 1);
        expect(sessions.stored, isNull);
        expect(
          api.unauthorizedCount,
          1,
          reason: 'tanpa token baru, tidak ada percobaan ulang',
        );
      },
    );

    test('request tanpa sesi tidak mencoba refresh', () async {
      final sessions = InMemorySessions();
      final api = MockCampusApi();
      final auth = FakeAuth();

      final dio = buildApiClient(
        sessions: sessions,
        auth: auth,
        adapter: api,
        onSessionExpired: () {},
      );

      await expectLater(
        dio.get<Map<String, dynamic>>('/profile'),
        throwsA(isA<DioException>()),
      );

      expect(auth.refreshCalls, 0);
      expect(api.unauthorizedCount, 1);
    });
  });
}
