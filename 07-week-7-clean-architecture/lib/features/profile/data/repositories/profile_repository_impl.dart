import 'package:dio/dio.dart';

import '../../../../core/failures.dart';
import '../../domain/entities/profile.dart';
import '../../domain/repositories/profile_repository.dart';
import '../../../../shared/network/failure_mapper.dart';
import '../models/profile_model.dart';

/// Implementasi [ProfileRepository] di atas REST API kampus.
///
/// [unauthorizedHits] disuntikkan sebagai fungsi, bukan sebagai objek
/// `MockCampusApi`. Lapisan data dengan begitu tidak bergantung pada kelas
/// alat pengembangan, dan pada aplikasi nyata cukup diganti dengan
/// `() => 0` atau dihapus bersama tombol demonya.
class ProfileRepositoryImpl implements ProfileRepository {
  const ProfileRepositoryImpl(this._dio, {this.unauthorizedHits});

  final Dio _dio;

  /// Berapa kali server menjawab 401 selama pemanggilan terakhir.
  final int Function()? unauthorizedHits;

  /// Diagnostik dari pemanggilan terakhir. Dibaca presentation **setelah**
  /// [fetch] selesai; tidak ikut masuk ke entity [Profile] karena ia bukan
  /// bagian dari data profil.
  int get lastUnauthorizedHits => unauthorizedHits?.call() ?? 0;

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
