import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/failures.dart';
import '../../../../core/format.dart';
import '../../../../core/routes.dart';
import '../../../../shared/widgets/error_view.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../../notifications/presentation/widgets/push_card.dart';
import '../providers/profile_providers.dart';

/// Halaman utama: bukti sesi terautentikasi dan jalur refresh token.
///
/// Seluruh data datang dari provider. Tidak ada satu pun panggilan ke
/// `Dio`, secure storage, atau FCM dari file ini — berbeda dengan versi
/// sebelum refactor, yang membaca `TokenStore` langsung dari widget.
class HomePage extends ConsumerWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(profileProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Campus Notify'),
        actions: [
          IconButton(
            tooltip: 'Keluar',
            icon: const Icon(Icons.logout),
            onPressed: () => ref.read(authStateProvider.notifier).logout(),
          ),
        ],
      ),
      body: profile.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => ErrorView(
          failure: asFailure(error),
          onRetry: () => ref.invalidate(profileProvider),
        ),
        data: (state) => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: ListTile(
                leading: const Icon(Icons.person_outline),
                title: Text(state.profile.name),
                subtitle: Text('${state.profile.nim} • ${state.profile.email}'),
              ),
            ),
            const SizedBox(height: 8),
            Card(
              child: Column(
                children: [
                  const ListTile(
                    leading: Icon(Icons.key_outlined),
                    title: Text('Status token'),
                    subtitle: Text(
                      'Access token tersimpan di secure storage, '
                      'refresh token tidak pernah masuk SharedPreferences.',
                    ),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.sync_problem_outlined),
                    title: const Text('Sesi di-refresh saat pemuatan terakhir'),
                    trailing: Text(
                      '${state.sessionRefreshes}×',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Uji jalur token',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            FilledButton.tonalIcon(
              onPressed: () => ref
                  .read(profileProvider.notifier)
                  .simulateExpiredAccessToken(),
              icon: const Icon(Icons.autorenew),
              label: const Text(
                'Kedaluwarsakan access token (401 → refresh → retry)',
              ),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () =>
                  ref.read(profileProvider.notifier).simulateDeadRefreshToken(),
              icon: const Icon(Icons.link_off),
              label: const Text('Matikan refresh token (paksa login ulang)'),
            ),
            const SizedBox(height: 16),
            const _TokenPreview(),
            const SizedBox(height: 16),
            const PushCard(),
            const SizedBox(height: 16),
            Text('Asisten AI', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            const _AssistantEntry(),
            const SizedBox(height: 16),
            Text('Pengumuman', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            const _AnnouncementsEntry(),
            const SizedBox(height: 8),
            const _AnnouncementDeepLinkEntry(),
          ],
        ),
      ),
    );
  }
}

/// Entry statis beranda. `const` membuat widget ini tidak ikut dibangun ulang
/// saat `profileProvider` memperbarui data profil.
class _AssistantEntry extends StatelessWidget {
  const _AssistantEntry();

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        leading: const CircleAvatar(child: Icon(Icons.auto_awesome)),
        title: const Text('Tanya asisten kampus'),
        subtitle: const Text('Chat tentang jadwal, UKT, dan beasiswa'),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => context.push(AppRoutes.assistant),
      ),
    );
  }
}

class _AnnouncementsEntry extends StatelessWidget {
  const _AnnouncementsEntry();

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        leading: const CircleAvatar(child: Icon(Icons.list_alt)),
        title: const Text('Daftar pengumuman'),
        subtitle: const Text('Cari, filter, dan urutkan pengumuman'),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => context.push(AppRoutes.announcements),
      ),
    );
  }
}

class _AnnouncementDeepLinkEntry extends StatelessWidget {
  const _AnnouncementDeepLinkEntry();

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        leading: const CircleAvatar(child: Text('3')),
        title: const Text('Jadwal kuliah berubah'),
        subtitle: const Text('Deep link tujuan notifikasi'),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => context.push(AppRoutes.announcementPath('3')),
      ),
    );
  }
}

/// Kartu bukti isi secure storage, dalam bentuk terpotong.
class _TokenPreview extends ConsumerWidget {
  const _TokenPreview();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(currentSessionProvider);

    return Card(
      child: session.when(
        loading: () => const ListTile(title: Text('Memuat token…')),
        error: (error, _) => ListTile(
          title: const Text('Token tidak terbaca'),
          subtitle: Text(asFailure(error).message),
        ),
        data: (session) => Column(
          children: [
            ListTile(
              leading: const Icon(Icons.vpn_key_outlined),
              title: const Text('Access token'),
              subtitle: Text(maskToken(session?.access)),
            ),
            const Divider(height: 1),
            ListTile(
              leading: const Icon(Icons.vpn_key),
              title: const Text('Refresh token'),
              subtitle: Text(maskToken(session?.refresh)),
            ),
          ],
        ),
      ),
    );
  }
}
