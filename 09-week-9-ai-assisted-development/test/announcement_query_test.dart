import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:campus_notify/di/providers.dart';
import 'package:campus_notify/features/announcements/domain/entities/announcement_sort.dart';
import 'package:campus_notify/features/announcements/presentation/providers/announcement_providers.dart';

void main() {
  test('query dan urutan pengguna direset saat identitas berganti', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    final notifier = container.read(announcementQueryProvider.notifier);
    notifier.setKeyword('jadwal');
    notifier.setSort(AnnouncementSort.oldest);

    expect(container.read(announcementQueryProvider).keyword, 'jadwal');
    expect(
      container.read(announcementQueryProvider).sort,
      AnnouncementSort.oldest,
    );

    // Login, logout, atau sesi kedaluwarsa menaikkan revisi sesi.
    container.read(sessionRevisionProvider.notifier).bump();

    final reset = container.read(announcementQueryProvider);
    expect(reset.keyword, isEmpty);
    expect(reset.sort, AnnouncementSort.newest);
  });
}
