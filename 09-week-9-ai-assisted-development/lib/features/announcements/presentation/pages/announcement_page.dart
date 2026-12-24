import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/failures.dart';
import '../../../../core/format.dart';
import '../../../../shared/widgets/error_view.dart';
import '../providers/announcement_providers.dart';

/// Halaman tujuan deep link dari notifikasi (`/pengumuman/:id`).
///
/// Sebelum refactor halaman ini adalah `StatelessWidget` berisi teks yang
/// ditulis di dalam `build()`. Sekarang ia hanya membaca provider; isi
/// pengumuman datang dari repository lewat use case, dan kegagalan (mis. id
/// tidak dikenal) tampil sebagai pesan yang ramah.
class AnnouncementPage extends ConsumerWidget {
  const AnnouncementPage({required this.id, super.key});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(announcementProvider(id));

    return Scaffold(
      appBar: AppBar(title: const Text('Pengumuman')),
      body: state.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => ErrorView(
          failure: asFailure(error),
          onRetry: () => ref.invalidate(announcementProvider(id)),
        ),
        data: (announcement) => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              announcement.title,
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerLeft,
              child: Chip(
                avatar: const Icon(Icons.tag, size: 18),
                label: Text('ID pengumuman: ${announcement.id}'),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              formatTanggal(announcement.publishedAt),
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 4),
            const Divider(height: 32),
            Text(announcement.body),
          ],
        ),
      ),
    );
  }
}
