import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:campus_notify/features/announcements/data/datasources/announcement_cache.dart';
import 'package:campus_notify/features/announcements/data/repositories/announcement_repository_impl.dart';
import 'package:campus_notify/shared/network/mock_campus_api.dart';

/// Membungkus server tiruan agar jumlah request `/announcements` bisa dihitung
/// dan kegagalan jaringan bisa disimulasikan.
class CountingAdapter implements HttpClientAdapter {
  final MockCampusApi _inner = MockCampusApi();

  int listCalls = 0;
  bool fail = false;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) {
    if (options.path == '/announcements') listCalls++;
    if (fail) {
      throw DioException.connectionError(
        requestOptions: options,
        reason: 'offline',
      );
    }
    return _inner.fetch(options, requestStream, cancelFuture);
  }

  @override
  void close({bool force = false}) => _inner.close(force: force);
}

Dio _dio(CountingAdapter adapter) {
  final dio = Dio(
    BaseOptions(
      baseUrl: 'https://example-campus-api.test',
      headers: {'Authorization': 'Bearer cache-test'},
    ),
  );
  dio.httpClientAdapter = adapter;
  return dio;
}

void main() {
  test('daftar dalam TTL tidak memanggil server dua kali', () async {
    final adapter = CountingAdapter();
    final repository = AnnouncementRepositoryImpl(
      _dio(adapter),
      cache: AnnouncementCache(ttl: const Duration(minutes: 1)),
    );

    final first = await repository.fetchAll();
    final second = await repository.fetchAll();

    expect(first.announcements, hasLength(6));
    expect(second.announcements, hasLength(6));
    expect(adapter.listCalls, 1);
  });

  test('detail memakai item dari cache daftar tanpa request baru', () async {
    final adapter = CountingAdapter();
    final repository = AnnouncementRepositoryImpl(
      _dio(adapter),
      cache: AnnouncementCache(ttl: const Duration(minutes: 1)),
    );

    await repository.fetchAll();
    adapter.fail = true;
    final detail = await repository.fetchById('3');

    expect(detail.failure, isNull);
    expect(detail.announcement?.title, 'Jadwal kuliah berubah');
    expect(adapter.listCalls, 1);
  });

  test(
    'cache kedaluwarsa dipakai sebagai fallback saat jaringan gagal',
    () async {
      final adapter = CountingAdapter();
      final repository = AnnouncementRepositoryImpl(
        _dio(adapter),
        cache: AnnouncementCache(ttl: Duration.zero),
      );

      await repository.fetchAll();
      adapter.fail = true;
      final fallback = await repository.fetchAll();

      expect(fallback.failure, isNull);
      expect(fallback.announcements, hasLength(6));
    },
  );

  test('kegagalan tanpa cache tetap dilaporkan', () async {
    final adapter = CountingAdapter()..fail = true;
    final repository = AnnouncementRepositoryImpl(
      _dio(adapter),
      cache: AnnouncementCache(),
    );

    final result = await repository.fetchAll();

    expect(result.announcements, isNull);
    expect(result.failure, isNotNull);
  });
}
