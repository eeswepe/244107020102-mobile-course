import 'dart:async';

import 'package:campus_notify/app/data/api_client.dart';
import 'package:campus_notify/app/data/mock_campus_adapter.dart';
import 'package:campus_notify/features/auth/data/sources/mock_auth_source.dart';
import 'package:campus_notify/features/auth/data/sources/token_store.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_secure_storage.dart';

class DelayedRefresh extends MockAuthSource {
  final started = Completer<void>();
  final result = Completer<String>();

  @override
  Future<String> refresh(String refreshToken) {
    started.complete();
    return result.future;
  }
}

void main() {
  test(
    'sesi lama dibuang dan pasangan baru dihapus dalam satu penyimpanan',
    () async {
      final storage = FakeSecureStorage({
        'access_token': 'old-access',
        'refresh_token': 'old-refresh',
      });
      final store = TokenStore(storage: storage);
      expect(await store.readSession(), isNull);
      expect(await storage.read(key: 'access_token'), isNull);
      expect(await storage.read(key: 'refresh_token'), isNull);
      await store.save(
        access: 'synthetic-access',
        refresh: 'synthetic-refresh',
      );
      expect((await store.readSession())?.access, 'synthetic-access');
      expect((await store.readSession())?.refresh, 'synthetic-refresh');
      await store.clear();
      expect(await store.readSession(), isNull);
    },
  );

  test('sesi tidak lengkap ditolak ketika aplikasi memulai ulang', () async {
    final store = TokenStore(
      storage: FakeSecureStorage({
        'campus_session_v2': '["synthetic-access",""]',
      }),
    );
    expect(await store.readSession(), isNull);
  });

  test(
    'hasil refresh lama tidak mengaktifkan kembali sesi setelah logout',
    () async {
      final auth = DelayedRefresh();
      final store = TokenStore(storage: FakeSecureStorage());
      await store.save(access: 'old-access', refresh: 'old-refresh');
      final dio = buildApiClient(
        store,
        auth,
        onSessionExpired: () async {
          fail('Refresh lama tidak boleh mengubah state login');
        },
      );
      addTearDown(dio.close);
      final request = dio.get<dynamic>(
        '/profile',
        options: Options(extra: {'expireAccess': true}),
      );
      final handled = expectLater(request, throwsA(isA<DioException>()));
      await auth.started.future;
      await store.clear();
      auth.result.complete('late-access');
      await handled;
      expect(await store.readSession(), isNull);
    },
  );

  test('Dio menolak origin lain sebelum meneruskan permintaan', () async {
    final adapter = MockCampusAdapter();
    final store = TokenStore(storage: FakeSecureStorage());
    await store.save(access: 'dummy-access', refresh: 'dummy-refresh');
    final dio = buildApiClient(
      store,
      MockAuthSource(),
      adapter: adapter,
      onSessionExpired: () async {},
    );
    addTearDown(dio.close);
    for (final destination in [
      'http://campus-notify.test/profile',
      'https://other.test/profile',
    ]) {
      await expectLater(
        dio.get<dynamic>(destination),
        throwsA(
          isA<DioException>().having(
            (error) => error.requestOptions.headers,
            'header',
            isNot(contains('Authorization')),
          ),
        ),
      );
    }
    expect(adapter.requests, 0);
  });
}
