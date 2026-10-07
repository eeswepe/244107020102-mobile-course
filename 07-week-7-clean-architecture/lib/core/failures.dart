/// Kegagalan domain.
///
/// Sealed: setiap lapisan di atas `data` hanya berbicara dengan tipe ini,
/// bukan dengan `DioException`, `PlatformException`, atau exception mentah
/// lain. Karena `sealed`, `switch` atas [Failure] diperiksa tuntas oleh
/// compiler — menambah varian baru akan langsung menandai cabang yang belum
/// ditangani.
///
/// File ini murni Dart: tanpa import Flutter, Dio, atau Firebase.
sealed class Failure {
  const Failure(this.message);

  /// Pesan yang aman ditampilkan ke pengguna.
  ///
  /// Sengaja tidak pernah memuat token, URL lengkap, atau isi response, agar
  /// tidak bocor ke logcat maupun screenshot.
  final String message;
}

/// Kegagalan pada penyimpanan lokal perangkat (secure storage, database).
class LocalFailure extends Failure {
  const LocalFailure(super.message);
}

/// Kegagalan transport: timeout, koneksi putus, sertifikat, atau 5xx.
class NetworkFailure extends Failure {
  const NetworkFailure(super.message);
}

/// Sesi tidak valid atau tidak lagi diizinkan (401/403).
class AuthFailure extends Failure {
  const AuthFailure(super.message);
}

/// Data yang diminta tidak ada (404, atau id tidak dikenal).
class NotFoundFailure extends Failure {
  const NotFoundFailure(super.message);
}

/// Izin runtime ditolak pengguna (mis. izin notifikasi Android 13+).
class PermissionFailure extends Failure {
  const PermissionFailure(super.message);
}

/// Kegagalan yang tidak terpetakan ke varian lain.
class UnknownFailure extends Failure {
  const UnknownFailure([super.message = 'Terjadi kesalahan tak terduga.']);
}
