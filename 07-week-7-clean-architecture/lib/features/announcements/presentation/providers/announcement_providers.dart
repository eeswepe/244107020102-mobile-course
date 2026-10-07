import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../di/providers.dart';
import '../../domain/entities/announcement.dart';

/// Satu pengumuman berdasarkan id dari deep link.
///
/// `family` dipakai karena id adalah parameter — bukan state global. Sebelum
/// refactor, isi pengumuman di-hardcode di dalam widget, sehingga rute apa pun
/// menampilkan teks yang sama.
final announcementProvider =
    FutureProvider.family<Announcement, String>((ref, id) async {
  final result = await ref.watch(getAnnouncementProvider).call(id);
  final failure = result.failure;
  if (failure != null) throw failure;
  return result.announcement!;
});
