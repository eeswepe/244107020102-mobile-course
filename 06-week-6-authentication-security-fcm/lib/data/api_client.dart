import 'package:dio/dio.dart';

import 'auth_repository.dart';
import 'token_store.dart';

/// Membangun Dio dengan penambahan header Authorization dan refresh otomatis.
///
/// Alur saat server menjawab 401:
/// 1. tukar refresh token menjadi access token baru;
/// 2. simpan access token baru;
/// 3. ulangi request **satu kali** dengan token baru;
/// 4. bila refresh ikut mati, bersihkan sesi dan paksa login ulang.
Dio buildApiClient(
  TokenStore store,
  AuthRepository auth, {
  HttpClientAdapter? adapter,
  Future<void> Function()? onSessionExpired,
}) {
  final dio = Dio(
    BaseOptions(
      baseUrl: 'https://example-campus-api.test',
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 10),
      headers: {'Accept': 'application/json'},
    ),
  );
  if (adapter != null) dio.httpClientAdapter = adapter;

  dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) async {
        final access = await store.readAccess();
        if (access != null) {
          options.headers['Authorization'] = 'Bearer $access';
        }
        handler.next(options);
      },
      onError: (e, handler) async {
        final options = e.requestOptions;

        // Tanpa penanda ini, request ulang yang tetap 401 akan memicu
        // onError lagi dan berputar tanpa henti.
        final alreadyRetried = options.extra[_retriedKey] == true;
        if (e.response?.statusCode != 401 || alreadyRetried) {
          return handler.next(e);
        }

        final refresh = await store.readRefresh();
        if (refresh == null) return handler.next(e);

        try {
          final renewed = await auth.refresh(refresh);
          await store.save(access: renewed, refresh: refresh);
          options.extra[_retriedKey] = true;
          options.headers['Authorization'] = 'Bearer $renewed';
          final retry = await dio.fetch<dynamic>(options);
          return handler.resolve(retry);
        } catch (_) {
          // Refresh token ikut mati -> sesi tidak bisa dipulihkan.
          await store.clear();
          await onSessionExpired?.call();
          return handler.next(e);
        }
      },
    ),
  );

  return dio;
}

const _retriedKey = 'auth_retried';
