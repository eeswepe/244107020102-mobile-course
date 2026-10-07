/// Pengumuman kampus.
///
/// Entity murni: tanpa `fromJson`/`toJson`. Sebelum refactor isi pengumuman
/// di-hardcode di dalam `announcement_page.dart`, sehingga tidak ada satu pun
/// tempat yang bisa diuji atau diganti sumbernya.
class Announcement {
  const Announcement({
    required this.id,
    required this.title,
    required this.body,
    required this.publishedAt,
  });

  final String id;
  final String title;
  final String body;
  final DateTime publishedAt;
}
