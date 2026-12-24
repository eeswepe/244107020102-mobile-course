import '../entities/session.dart';

/// Kontrak penyimpanan sesi.
///
/// Domain hanya peduli bahwa sesi bisa dibaca, ditulis, dan dihapus. Apakah
/// di belakangnya Keystore, Keychain, atau memori tidak diketahui domain.
///
/// Sebelum refactor, widget memanggil `TokenStore` (kelas data konkret)
/// langsung dari `build()`; sekarang presentation melewati kontrak ini.
abstract class SessionRepository {
  /// `null` bila belum login atau salah satu token tidak lengkap.
  Future<Session?> read();

  Future<void> save(Session session);

  Future<void> clear();
}
