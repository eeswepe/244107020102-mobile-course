import '../entities/push_status.dart';

/// Topik broadcast kampus.
///
/// Topik dipakai untuk siaran ke banyak penerima (semua mahasiswa, satu kelas,
/// satu UKM). Untuk pesan personal seperti nilai atau tagihan, selalu gunakan
/// token perangkat, bukan topik.
const kAnnouncementTopic = 'pengumuman-kampus';

/// Kontrak notifikasi yang dibutuhkan domain.
///
/// Sebelum refactor tidak ada kontrak sama sekali: `PushService` (212 baris)
/// hidup di `lib/messaging/`, di luar tiga layer, dan provider presentation
/// memanggilnya langsung. Akibatnya tidak ada cara menguji alur push tanpa
/// Firebase.
abstract class NotificationRepository {
  /// Rute dari klik banner lokal (foreground).
  Stream<String> get deepLinks;

  /// Minta izin runtime, ambil token, kirim ke backend, langganan topik.
  Future<PushStatus> initialise({
    required Future<void> Function(String token) onTokenRegistered,
  });

  /// Pasang listener pesan foreground dan klik notifikasi background.
  void listen(void Function(String route) go);

  /// Baca rute dari notifikasi yang membuka aplikasi saat terminated.
  Future<void> handleTerminated(void Function(String route) go);
}
