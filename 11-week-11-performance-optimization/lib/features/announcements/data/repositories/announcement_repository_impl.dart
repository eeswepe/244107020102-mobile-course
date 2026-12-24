import 'package:dio/dio.dart';

import '../../../../core/failures.dart';
import '../../domain/entities/announcement.dart';
import '../../domain/repositories/announcement_repository.dart';
import '../../../../shared/network/failure_mapper.dart';
import '../datasources/announcement_cache.dart';
import '../models/announcement_model.dart';

/// Implementasi [AnnouncementRepository] di atas REST API kampus.
///
/// Tidak ada satu pun `DioException` yang bocor ke atas: semuanya dipetakan
/// lewat [mapToFailure] menjadi [Failure].
///
/// Performa: daftar pengumuman di-cache di memori dengan TTL. Membuka ulang
/// daftar dalam TTL tidak memanggil server; bila server gagal, data lama
/// dipakai sebagai fallback alih-alih menampilkan layar error.
class AnnouncementRepositoryImpl implements AnnouncementRepository {
  AnnouncementRepositoryImpl(this._dio, {AnnouncementCache? cache})
    : _cache = cache ?? AnnouncementCache();

  final Dio _dio;
  final AnnouncementCache _cache;

  @override
  Future<({List<Announcement>? announcements, Failure? failure})>
  fetchAll() async {
    final cached = _cache.fresh;
    if (cached != null) {
      return (announcements: cached, failure: null);
    }

    try {
      final response = await _dio.get<List<dynamic>>('/announcements');
      final rows = response.data ?? const <dynamic>[];
      final announcements = rows
          .whereType<Map<String, dynamic>>()
          .map((json) => AnnouncementModel.fromJson(json).toEntity())
          .toList(growable: false);
      _cache.store(announcements);
      return (announcements: announcements, failure: null);
    } on Object catch (error) {
      final stale = _cache.stale;
      if (stale != null) {
        return (announcements: stale, failure: null);
      }
      return (announcements: null, failure: mapToFailure(error));
    }
  }

  @override
  Future<({Announcement? announcement, Failure? failure})> fetchById(
    String id,
  ) async {
    final cached = _cache.findById(id);
    if (cached != null) {
      return (announcement: cached, failure: null);
    }

    try {
      final response = await _dio.get<Map<String, dynamic>>(
        '/announcements/$id',
      );
      final json = response.data;
      if (json == null) {
        return (
          announcement: null,
          failure: const NotFoundFailure('Pengumuman tidak ditemukan.'),
        );
      }
      return (
        announcement: AnnouncementModel.fromJson(json).toEntity(),
        failure: null,
      );
    } on Object catch (error) {
      return (announcement: null, failure: mapToFailure(error));
    }
  }
}
