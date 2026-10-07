import 'package:dio/dio.dart';

import '../../features/auth/domain/entities/session.dart';
import '../../features/auth/domain/repositories/auth_repository.dart';
import '../../features/auth/domain/repositories/session_repository.dart';

/// Membangun Dio dengan penambahan header Authorization dan refresh otomatis.
///
/// Alur saat server menjawab 401:
/// 1. tukar refresh token menjadi access token baru;
/// 2. simpan access token baru;
/// 3. ulangi request **satu kali** dengan token baru;
/// 4. bila refresh ikut mati, bersihkan sesi dan paksa login ulang.
///
/// Dependensinya adalah **kontrak domain** ([SessionRepository] dan
/// [AuthRepository]), bukan `TokenStore` konkret seperti sebelum refactor.
/// Karena itu lapisan ini tidak tahu secure storage dipakai atau tidak.
Dio buildApiClient({
  required SessionRepository sessions,
  required AuthRepository auth,
  required void Function() onSessionExpired,
  void Function()? onSessionRefreshed,
  HttpClientAdapter? adapter,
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
        final session = await sessions.read();
        if (session != null) {
          options.headers['Authorization'] = 'Bearer ${session.access}';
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

        final session = await sessions.read();
        if (session == null) return handler.next(e);

        try {
          final renewed = await auth.refresh(session.refresh);
          if (renewed.access == null) {
            // Refresh token ikut mati -> sesi tidak bisa dipulihkan.
            await sessions.clear();
            onSessionExpired();
            return handler.next(e);
          }

          await sessions.save(
            Session(access: renewed.access!, refresh: session.refresh),
          );
          onSessionRefreshed?.call();
          options.extra[_retriedKey] = true;
          options.headers['Authorization'] = 'Bearer ${renewed.access}';
          final retry = await dio.fetch<dynamic>(options);
          return handler.resolve(retry);
        } catch (_) {
          // Percobaan ulang pun gagal -> bersihkan sesi, jangan ulangi lagi.
          await sessions.clear();
          onSessionExpired();
          return handler.next(e);
        }
      },
    ),
  );

  return dio;
}

const _retriedKey = 'auth_retried';
