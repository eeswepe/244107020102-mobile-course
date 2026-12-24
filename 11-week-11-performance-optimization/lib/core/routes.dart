/// Konstanta rute aplikasi.
///
/// Dipakai bersama oleh GoRouter dan deep link dari FCM, sehingga rute tidak
/// pernah ditulis sebagai string lepas di dua tempat.
///
/// Murni Dart: tidak mengimpor GoRouter maupun Flutter.
class AppRoutes {
  const AppRoutes._();

  static const login = '/login';
  static const home = '/';
  static const announcements = '/pengumuman';
  static const announcement = '/pengumuman/:id';
  static const assistant = '/asisten';

  static String announcementPath(String id) => '/pengumuman/$id';
}
