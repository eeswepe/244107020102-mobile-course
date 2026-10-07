import '../../../../core/failures.dart';
import '../entities/announcement.dart';
import '../repositories/announcement_repository.dart';

/// Operasi bisnis: ambil satu pengumuman berdasarkan id dari deep link.
///
/// Use case ini menyimpan **satu** aturan yang tidak dimiliki repository:
/// id kosong/rusak tidak boleh menghasilkan permintaan jaringan sama sekali.
/// Payload notifikasi datang dari luar, jadi id bisa saja kosong.
class GetAnnouncement {
  const GetAnnouncement(this._repository);

  final AnnouncementRepository _repository;

  Future<({Announcement? announcement, Failure? failure})> call(String id) {
    final trimmed = id.trim();
    if (trimmed.isEmpty) {
      return Future.value((
        announcement: null,
        failure: const NotFoundFailure('Pengumuman tidak ditemukan.'),
      ));
    }
    return _repository.fetchById(trimmed);
  }
}
