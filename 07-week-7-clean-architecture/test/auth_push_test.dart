import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:campus_notify/data/api_client.dart';
import 'package:campus_notify/data/api_errors.dart';
import 'package:campus_notify/data/auth_repository.dart';
import 'package:campus_notify/data/mock_campus_api.dart';
import 'package:campus_notify/data/token_store.dart';
import 'package:campus_notify/routes.dart';

/// Token store in-memory agar test tidak menyentuh platform channel
/// flutter_secure_storage.
class InMemoryTokenStore extends TokenStore {
  InMemoryTokenStore({this.access, this.refresh});

  String? access;
  String? refresh;

  int clearCount = 0;

  @override
  Future<String?> readAccess() async => access;

  @override
  Future<String?> readRefresh() async => refresh;

  @override
  Future<void> save({required String access, required String refresh}) async {
    this.access = access;
    this.refresh = refresh;
  }

  @override
  Future<void> clear() async {
    clearCount++;
    access = null;
    refresh = null;
  }
}

void main() {
  group('routeFromMessage', () {
    test('payload kosong kembali ke halaman utama', () {
      expect(routeFromMessage(const {}), AppRoutes.home);
    });

    test('rute tanpa slash di depan tetap dinormalkan', () {
      expect(
        routeFromMessage(const {'route': 'pengumuman/3'}),
        '/pengumuman/3',
      );
    });

    test('rute dengan slash tidak digandakan', () {
      expect(
        routeFromMessage(const {'route': '/pengumuman/3'}),
        '/pengumuman/3',
      );
    });

    test('data payload membawa id pengumuman', () {
      const data = {'route': '/pengumuman/3', 'id': '3'};
      expect(data['id'], '3');
      expect(routeFromMessage(data), '/pengumuman/3');
    });

    test('rute asing ditolak demi keamanan deep link', () {
      expect(
        routeFromMessage(const {'route': 'https://situs-luar.test'}),
        AppRoutes.home,
      );
      expect(
        routeFromMessage(const {'route': '/admin/rahasia'}),
        AppRoutes.home,
      );
    });

    test('nilai route yang bukan String diabaikan', () {
      expect(routeFromMessage(const {'route': 3}), AppRoutes.home);
      expect(routeFromMessage(const {'route': '   '}), AppRoutes.home);
    });
  });

  group('friendlyApiError', () {
    DioException dioError(DioExceptionType type, {int? status}) {
      return DioException(
        requestOptions: RequestOptions(path: '/profile'),
        type: type,
        response: status == null
            ? null
            : Response<dynamic>(
                requestOptions: RequestOptions(path: '/profile'),
                statusCode: status,
              ),
      );
    }

    test('401 memberi pesan sesi berakhir', () {
      expect(
        friendlyApiError(dioError(DioExceptionType.badResponse, status: 401)),
        contains('Sesi Anda berakhir'),
      );
    });

    test('timeout dan koneksi putus dibedakan', () {
      expect(
        friendlyApiError(dioError(DioExceptionType.receiveTimeout)),
        contains('timeout'),
      );
      expect(
        friendlyApiError(dioError(DioExceptionType.connectionError)),
        contains('terhubung'),
      );
    });

    test('500 dilaporkan sebagai masalah server', () {
      expect(
        friendlyApiError(dioError(DioExceptionType.badResponse, status: 500)),
        contains('Server kampus bermasalah'),
      );
    });

    test('AuthException diteruskan apa adanya', () {
      expect(
        friendlyApiError(const AuthException('Refresh token hilang.')),
        'Refresh token hilang.',
      );
    });

    test('pesan tidak membocorkan token', () {
      const token = 'mock-access-for-mahasiswa@polinema.ac.id';
      final message = friendlyApiError(
        DioException(
          requestOptions: RequestOptions(
            path: '/profile',
            headers: {'Authorization': 'Bearer $token'},
          ),
          type: DioExceptionType.connectionError,
        ),
      );
      expect(message, isNot(contains(token)));
      expect(message, isNot(contains('Bearer')));
    });
  });

  group('TokenStore.mask', () {
    test('token utuh tidak pernah ditampilkan', () {
      const token = 'mock-refresh-for-mahasiswa@polinema.ac.id';
      final masked = TokenStore.mask(token);
      expect(masked, isNot(contains('polinema')));
      expect(masked, contains('${token.length} karakter'));
    });

    test('token null atau kosong ditandai jelas', () {
      expect(TokenStore.mask(null), '(kosong)');
      expect(TokenStore.mask(''), '(kosong)');
      expect(TokenStore.mask('abc'), '****');
    });
  });

  group('AuthRepository', () {
    test('login menolak email tanpa @ dan sandi pendek', () async {
      final auth = AuthRepository();
      expect(
        () => auth.login(email: 'bukan-email', password: 'rahasia123'),
        throwsA(isA<AuthException>()),
      );
      expect(
        () => auth.login(email: 'a@b.c', password: '123'),
        throwsA(isA<AuthException>()),
      );
    });

    test('refresh token kosong ditolak', () async {
      expect(
        () => AuthRepository().refresh(''),
        throwsA(isA<AuthException>()),
      );
    });

    test('refresh yang dicabut server membuat sesi tidak bisa dipulihkan',
        () async {
      final auth = AuthRepository();
      final session = await auth.login(email: 'a@b.c', password: 'rahasia123');

      auth.killRefreshToken();

      expect(
        () => auth.refresh(session.refresh),
        throwsA(isA<AuthException>()),
      );
    });
  });

  group('Interceptor refresh-once-on-401', () {
    test('401 memicu refresh lalu retry dan berhasil', () async {
      final store = InMemoryTokenStore(
        access: 'token-lama',
        refresh: 'refresh-valid',
      );
      final api = MockCampusApi();
      final dio = buildApiClient(store, AuthRepository(), adapter: api);

      api.expireAccessToken('token-lama');

      final response = await dio.get<Map<String, dynamic>>('/profile');

      expect(response.statusCode, 200);
      expect(api.unauthorizedCount, 1, reason: '401 hanya sekali');
      expect(store.access, startsWith('mock-access-renewed-'));
      expect(store.clearCount, 0);
    });

    test('request tidak berputar tanpa henti saat token tetap ditolak',
        () async {
      final store = InMemoryTokenStore(
        access: 'token-lama',
        refresh: 'refresh-valid',
      );
      final api = MockCampusApi();

      // Token lama dan token hasil refresh sama-sama dianggap kedaluwarsa,
      // sehingga percobaan ulang juga dijawab 401.
      api.expireAccessToken('token-lama');

      final guardedStore = _AlwaysExpiredStore(store);
      var sessionExpiredCalls = 0;
      final guarded = buildApiClient(
        guardedStore,
        AuthRepository(),
        adapter: api,
        onSessionExpired: () async => sessionExpiredCalls++,
      );

      await expectLater(
        guarded.get<Map<String, dynamic>>('/profile'),
        throwsA(isA<DioException>()),
      );
      // Satu 401 awal + satu 401 pada percobaan ulang, lalu berhenti.
      expect(api.unauthorizedCount, 2);
      expect(sessionExpiredCalls, 1);
      expect(
        guardedStore.clearCount,
        1,
        reason: 'sesi dibersihkan untuk login ulang',
      );
    });

    test('refresh token mati membersihkan sesi dan memaksa login ulang',
        () async {
      final store = InMemoryTokenStore(
        access: 'token-lama',
        refresh: 'refresh-valid',
      );
      final auth = AuthRepository();
      await auth.login(email: 'a@b.c', password: 'rahasia123');
      auth.killRefreshToken();

      final api = MockCampusApi()..expireAccessToken('token-lama');
      var sessionExpired = false;
      final dio = buildApiClient(
        store,
        auth,
        adapter: api,
        onSessionExpired: () async => sessionExpired = true,
      );

      await expectLater(
        dio.get<Map<String, dynamic>>('/profile'),
        throwsA(isA<DioException>()),
      );

      expect(sessionExpired, isTrue);
      expect(store.access, isNull);
      expect(store.refresh, isNull);
    });
  });
}

/// Store yang selalu mengembalikan access token yang sama, dipakai untuk
/// membuktikan retry hanya terjadi sekali.
class _AlwaysExpiredStore extends InMemoryTokenStore {
  _AlwaysExpiredStore(InMemoryTokenStore inner)
      : super(access: inner.access, refresh: inner.refresh);

  @override
  Future<void> save({required String access, required String refresh}) async {
    // Sengaja tidak menyimpan token baru: mensimulasikan server yang tetap
    // menolak token hasil refresh.
  }
}
