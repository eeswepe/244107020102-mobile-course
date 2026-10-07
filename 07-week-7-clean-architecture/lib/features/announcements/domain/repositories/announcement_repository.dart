import '../../../../core/failures.dart';
import '../entities/announcement.dart';

/// Kontrak pengumuman yang dibutuhkan domain.
///
/// Id yang tidak dikenal **bukan** exception: ia dikembalikan sebagai
/// [NotFoundFailure] di dalam record, sehingga presentation cukup
/// menampilkan pesannya.
abstract class AnnouncementRepository {
  Future<({Announcement? announcement, Failure? failure})> fetchById(String id);
}
