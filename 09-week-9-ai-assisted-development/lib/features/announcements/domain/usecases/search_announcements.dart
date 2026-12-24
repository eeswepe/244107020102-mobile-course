import '../entities/announcement.dart';
import '../entities/announcement_sort.dart';

/// Aturan bisnis pencarian dan pengurutan daftar pengumuman.
///
/// Use case ini murni Dart: tidak mengimpor Flutter, Dio, atau SQLite, sehingga
/// bisa diuji tanpa widget dan tanpa jaringan. Inilah satu-satunya tempat
/// aturan berikut hidup:
///
/// - pencarian hanya mencocokkan **judul**, bukan isi pengumuman;
/// - huruf besar/kecil diabaikan (`JADWAL` = `jadwal`);
/// - spasi di tepi query dibuang, query kosong berarti "tampilkan semua";
/// - urutan ditentukan [AnnouncementSort], dengan `id` sebagai pemecah seri
///   agar hasil selalu sama untuk data yang sama.
class SearchAnnouncements {
  const SearchAnnouncements();

  List<Announcement> call(
    List<Announcement> source, {
    String query = '',
    AnnouncementSort sort = AnnouncementSort.newest,
  }) {
    final needle = query.trim().toLowerCase();
    final matches = needle.isEmpty
        ? List<Announcement>.of(source)
        : source
              .where((item) => item.title.toLowerCase().contains(needle))
              .toList();

    matches.sort((a, b) {
      final byChoice = switch (sort) {
        AnnouncementSort.newest => b.publishedAt.compareTo(a.publishedAt),
        AnnouncementSort.oldest => a.publishedAt.compareTo(b.publishedAt),
        AnnouncementSort.titleAsc => a.title.toLowerCase().compareTo(
          b.title.toLowerCase(),
        ),
      };
      if (byChoice != 0) return byChoice;
      return a.id.compareTo(b.id);
    });

    return matches;
  }
}
