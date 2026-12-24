import 'package:dio/dio.dart';

import '../../../../core/failures.dart';
import '../../domain/entities/profile.dart';
import '../../domain/repositories/profile_repository.dart';
import '../../../../shared/network/failure_mapper.dart';
import '../models/profile_model.dart';

/// Implementasi [ProfileRepository] di atas REST API kampus.
///
/// Tidak ada satu pun `DioException` yang bocor ke atas: semuanya dipetakan
/// lewat [mapToFailure] menjadi [Failure].
class ProfileRepositoryImpl implements ProfileRepository {
  const ProfileRepositoryImpl(this._dio);

  final Dio _dio;

  @override
  Future<({Profile? profile, Failure? failure})> fetch() async {
    try {
      final response = await _dio.get<Map<String, dynamic>>('/profile');
      final json = response.data;
      if (json == null) {
        return (
          profile: null,
          failure: const NotFoundFailure('Profil tidak ditemukan.'),
        );
      }
      return (profile: ProfileModel.fromJson(json).toEntity(), failure: null);
    } on Object catch (error) {
      return (profile: null, failure: mapToFailure(error));
    }
  }
}
