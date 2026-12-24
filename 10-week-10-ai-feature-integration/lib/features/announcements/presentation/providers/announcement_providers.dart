import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../di/providers.dart';
import '../../domain/entities/announcement.dart';
import '../../domain/entities/announcement_sort.dart';

/// Satu pengumuman berdasarkan id dari deep link.
///
/// `family` dipakai karena id adalah parameter — bukan state global. Sebelum
/// refactor, isi pengumuman di-hardcode di dalam widget, sehingga rute apa pun
/// menampilkan teks yang sama.
final announcementProvider = FutureProvider.family<Announcement, String>((
  ref,
  id,
) async {
  final result = await ref.watch(getAnnouncementProvider).call(id);
  final failure = result.failure;
  if (failure != null) throw failure;
  return result.announcement!;
});

/// Seluruh pengumuman dari server, sebelum disaring.
///
/// Provider ini sengaja tidak menyimpan query: ia hanya mengambil data.
/// Penyaringan dan pengurutan dilakukan [SearchAnnouncements] lewat
/// [filteredAnnouncementsProvider].
final announcementsProvider = FutureProvider<List<Announcement>>((ref) async {
  final result = await ref.watch(announcementRepositoryProvider).fetchAll();
  final failure = result.failure;
  if (failure != null) throw failure;
  return result.announcements ?? const <Announcement>[];
});

/// State pencarian yang sedang aktif di halaman daftar pengumuman.
class AnnouncementQuery {
  const AnnouncementQuery({
    this.keyword = '',
    this.sort = AnnouncementSort.newest,
  });

  final String keyword;
  final AnnouncementSort sort;

  AnnouncementQuery copyWith({String? keyword, AnnouncementSort? sort}) =>
      AnnouncementQuery(
        keyword: keyword ?? this.keyword,
        sort: sort ?? this.sort,
      );
}

class AnnouncementQueryNotifier extends Notifier<AnnouncementQuery> {
  @override
  AnnouncementQuery build() {
    // Query pencarian adalah state milik pengguna yang sedang masuk. Saat
    // logout/login/sesi kedaluwarsa, kata kunci pengguna sebelumnya tidak
    // boleh terbawa. Pola yang sama dipakai `ProfileNotifier` di Minggu 7.
    ref.watch(sessionRevisionProvider);
    return const AnnouncementQuery();
  }

  void setKeyword(String keyword) => state = state.copyWith(keyword: keyword);

  void setSort(AnnouncementSort sort) => state = state.copyWith(sort: sort);

  void clear() => state = AnnouncementQuery(sort: state.sort);
}

final announcementQueryProvider =
    NotifierProvider<AnnouncementQueryNotifier, AnnouncementQuery>(
      AnnouncementQueryNotifier.new,
    );

/// Hasil pencarian: daftar mentah dari [announcementsProvider] disaring dan
/// diurutkan oleh use case domain [SearchAnnouncements].
///
/// Provider ini hanya meneruskan input ke use case; tidak ada aturan filter
/// yang ditulis ulang di sini maupun di widget.
final filteredAnnouncementsProvider = FutureProvider<List<Announcement>>((
  ref,
) async {
  final query = ref.watch(announcementQueryProvider);
  final source = await ref.watch(announcementsProvider.future);
  return ref
      .watch(searchAnnouncementsProvider)
      .call(source, query: query.keyword, sort: query.sort);
});
