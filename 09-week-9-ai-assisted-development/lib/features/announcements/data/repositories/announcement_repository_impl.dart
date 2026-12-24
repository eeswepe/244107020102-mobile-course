import 'package:dio/dio.dart';

import '../../../../core/failures.dart';
import '../../domain/entities/announcement.dart';
import '../../domain/repositories/announcement_repository.dart';
import '../../../../shared/network/failure_mapper.dart';
import '../models/announcement_model.dart';

/// Implementasi [AnnouncementRepository] di atas REST API kampus.
///
/// Tidak ada satu pun `DioException` yang bocor ke atas: semuanya dipetakan
/// lewat [mapToFailure] menjadi [Failure].
class AnnouncementRepositoryImpl implements AnnouncementRepository {
  const AnnouncementRepositoryImpl(this._dio);

  final Dio _dio;

  @override
  Future<({List<Announcement>? announcements, Failure? failure})>
  fetchAll() async {
    try {
      final response = await _dio.get<List<dynamic>>('/announcements');
      final rows = response.data ?? const <dynamic>[];
      return (
        announcements: rows
            .whereType<Map<String, dynamic>>()
            .map((json) => AnnouncementModel.fromJson(json).toEntity())
            .toList(growable: false),
        failure: null,
      );
    } on Object catch (error) {
      return (announcements: null, failure: mapToFailure(error));
    }
  }

  @override
  Future<({Announcement? announcement, Failure? failure})> fetchById(
    String id,
  ) async {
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
