import '../../../../core/failures.dart';
import '../entities/announcement.dart';

/// Kontrak pengumuman yang dibutuhkan domain.
///
/// Id yang tidak dikenal **bukan** exception: ia dikembalikan sebagai
/// [NotFoundFailure] di dalam record, sehingga presentation cukup
/// menampilkan pesannya.
abstract class AnnouncementRepository {
  Future<({Announcement? announcement, Failure? failure})> fetchById(String id);

  /// Semua pengumuman dari server, untuk daftar yang bisa dicari.
  ///
  /// Repository sengaja **tidak** menerima parameter query: pencarian adalah
  /// aturan domain (lihat `SearchAnnouncements`), bukan detail kueri server.
  /// Dengan demikian aturan yang sama berlaku untuk sumber data apa pun.
  Future<({List<Announcement>? announcements, Failure? failure})> fetchAll();
}
