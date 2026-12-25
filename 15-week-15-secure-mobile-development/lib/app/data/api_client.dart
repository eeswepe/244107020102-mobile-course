import 'package:dio/dio.dart';

import '../../features/auth/data/sources/mock_auth_source.dart';
import '../../features/auth/data/sources/token_store.dart';
import 'mock_campus_adapter.dart';

final _campusOrigin = Uri.https('campus-notify.test');

Dio buildApiClient(
  TokenStore store,
  MockAuthSource auth, {
  MockCampusAdapter? adapter,
  required Future<void> Function() onSessionExpired,
}) {
  // Token demo hanya dipakai oleh adapter lokal, termasuk pada build release.
  final dio = Dio(BaseOptions(baseUrl: _campusOrigin.origin))
    ..httpClientAdapter = adapter ?? MockCampusAdapter();
  Future<String>? refreshing;
  int? refreshGeneration;

  Future<void> expireSession(int generation) async {
    try {
      if (!await store.clearIfCurrent(generation)) return;
    } catch (_) {
      // Kunci UI meski penghapusan melalui platform gagal.
    }
    await onSessionExpired();
  }

  Future<String> renew(int generation, bool failRefresh) async {
    final refresh = await store.readRefresh();
    if (failRefresh || refresh == null || refresh.isEmpty) {
      throw StateError('Sesi berakhir');
    }
    final access = await auth.refresh(refresh);
    if (!await store.replaceAccess(
      expectedGeneration: generation,
      access: access,
      refresh: refresh,
    )) {
      throw StateError('Sesi berubah');
    }
    return access;
  }

  dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) async {
        try {
          final uri = options.uri;
          if (uri.scheme != 'https' ||
              uri.origin != _campusOrigin.origin ||
              uri.userInfo.isNotEmpty) {
            throw StateError('Tujuan API tidak diizinkan');
          }
          options.followRedirects = false;
          final generation = store.generation;
          final access = await store.readAccess();
          final expected = options.extra['sessionGeneration'] ?? generation;
          if (generation != store.generation || expected != generation) {
            throw StateError('Sesi berubah');
          }
          options.extra['sessionGeneration'] = generation;
          if (access != null) {
            options.headers['Authorization'] = 'Bearer $access';
          }
          handler.next(options);
        } catch (_) {
          handler.reject(DioException(requestOptions: options));
        }
      },
      onError: (error, handler) async {
        final generation = error.requestOptions.extra['sessionGeneration'];
        if (error.response?.statusCode != 401 ||
            generation != store.generation ||
            generation is! int) {
          return handler.next(error);
        }
        if (error.requestOptions.extra['authRetried'] == true) {
          await expireSession(generation);
          return handler.next(error);
        }
        try {
          if (refreshGeneration != generation) {
            refreshing = null;
            refreshGeneration = generation;
          }
          final active = refreshing ??= renew(
            generation,
            error.requestOptions.extra['failRefresh'] == true,
          );
          try {
            await active;
          } finally {
            if (identical(refreshing, active)) refreshing = null;
          }
        } catch (_) {
          await expireSession(generation);
          return handler.next(error);
        }
        try {
          final request = error.requestOptions.copyWith(
            extra: {...error.requestOptions.extra, 'authRetried': true},
          );
          handler.resolve(await dio.fetch<dynamic>(request));
        } on DioException catch (retryError) {
          handler.next(retryError);
        }
      },
    ),
  );
  return dio;
}
