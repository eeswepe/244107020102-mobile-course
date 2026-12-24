import '../../../../core/failures.dart';
import '../entities/session.dart';

/// Kontrak autentikasi yang dibutuhkan domain.
///
/// Interface tinggal di `domain`, implementasinya di
/// `data/repositories/auth_repository_impl.dart`. Kalau posisi ini dibalik
/// (kontrak ikut pindah ke `data`), domain terpaksa mengimpor lapisan data —
/// dan use case tidak lagi bisa diuji tanpa secure storage.
abstract class AuthRepository {
  /// Menukar kredensial menjadi sesi.
  ///
  /// Memakai *record* Dart agar sukses/gagal eksplisit dan exception tidak
  /// bocor ke presentation.
  Future<({Session? session, Failure? failure})> login({
    required String email,
    required String password,
  });

  /// Menukar refresh token menjadi access token baru.
  Future<({String? access, Failure? failure})> refresh(String refreshToken);
}
