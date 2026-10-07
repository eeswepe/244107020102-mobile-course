/// Konstanta rute dipakai bersama oleh GoRouter dan deep link dari FCM,
/// sehingga rute tidak pernah ditulis sebagai string lepas di dua tempat.
class AppRoutes {
  const AppRoutes._();

  static const login = '/login';
  static const home = '/';
  static const announcement = '/pengumuman/:id';

  static String announcementPath(String id) => '/pengumuman/$id';
}

/// Mengubah `data` payload FCM menjadi rute aplikasi yang valid.
///
/// Fungsi murni tanpa dependensi Firebase agar bisa diunit-test, dan tetap
/// aman terhadap payload kosong, tanpa slash di depan, maupun rute asing.
String routeFromMessage(Map<String, dynamic> data) {
  final raw = data['route'];
  if (raw is! String || raw.trim().isEmpty) return AppRoutes.home;

  final trimmed = raw.trim();
  final normalized = trimmed.startsWith('/') ? trimmed : '/$trimmed';

  // Hanya izinkan rute yang dikenal; payload dari luar tidak boleh
  // mengarahkan aplikasi ke halaman sembarangan.
  const allowedPrefixes = [AppRoutes.home, '/pengumuman', AppRoutes.login];
  final allowed = allowedPrefixes.any(
    (prefix) => normalized == prefix || normalized.startsWith('$prefix/'),
  );
  return allowed ? normalized : AppRoutes.home;
}
