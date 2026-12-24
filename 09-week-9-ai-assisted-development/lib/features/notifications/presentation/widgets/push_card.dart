import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/failures.dart';
import '../../../../core/format.dart';
import '../../domain/repositories/notification_repository.dart';
import '../providers/notification_providers.dart';

/// Kartu bukti status FCM: izin, token (terpotong), langganan topik, dan
/// apakah token sudah terkirim ke backend.
///
/// Dipisah dari `home_page.dart` supaya halaman beranda tidak lagi memuat dua
/// widget besar sekaligus — sebelum refactor `home_page.dart` berisi
/// `_PushCard` **dan** `_TokenPreview` di dalam satu file 245 baris.
class PushCard extends ConsumerWidget {
  const PushCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final push = ref.watch(pushProvider);

    return Card(
      child: push.when(
        loading: () => const ListTile(
          leading: SizedBox(
            width: 24,
            height: 24,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
          title: Text('Menyiapkan notifikasi…'),
        ),
        error: (error, _) => ListTile(
          leading: const Icon(Icons.notifications_off_outlined),
          title: const Text('Notifikasi belum aktif'),
          subtitle: Text(asFailure(error).message),
        ),
        data: (status) => Column(
          children: [
            ListTile(
              leading: Icon(
                status.permissionGranted
                    ? Icons.notifications_active_outlined
                    : Icons.notifications_off_outlined,
              ),
              title: const Text('Izin notifikasi'),
              trailing: Text(
                status.permissionGranted ? 'Diberikan' : 'Ditolak',
              ),
            ),
            const Divider(height: 1),
            ListTile(
              leading: const Icon(Icons.confirmation_number_outlined),
              title: const Text('Token FCM'),
              subtitle: Text(maskToken(status.token, prefix: 6)),
            ),
            const Divider(height: 1),
            ListTile(
              leading: const Icon(Icons.podcasts_outlined),
              title: const Text('Topik $kAnnouncementTopic'),
              trailing: Text(status.subscribed ? 'Berlangganan' : 'Belum'),
            ),
            const Divider(height: 1),
            ListTile(
              leading: const Icon(Icons.cloud_upload_outlined),
              title: const Text('Token terkirim ke POST /devices'),
              trailing: Text(status.registeredWithBackend ? 'Ya' : 'Belum'),
            ),
            if (status.failure != null)
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  status.failure!.message,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
