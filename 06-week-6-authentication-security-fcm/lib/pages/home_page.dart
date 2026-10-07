import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/api_errors.dart';
import '../data/token_store.dart';
import '../providers/auth_provider.dart';
import '../providers/profile_provider.dart';
import '../routes.dart';

/// Halaman utama: bukti sesi terautentikasi dan jalur refresh token.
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
        error: (error, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.error_outline, size: 40),
                const SizedBox(height: 12),
                Text(
                  friendlyApiError(error),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: () => ref.invalidate(profileProvider),
                  child: const Text('Coba lagi'),
                ),
              ],
            ),
          ),
        ),
        data: (result) => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: ListTile(
                leading: const Icon(Icons.person_outline),
                title: Text(result.profile.name),
                subtitle: Text(
                  '${result.profile.nim} • ${result.profile.email}',
                ),
              ),
            ),
            const SizedBox(height: 8),
            Card(
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.key_outlined),
                    title: const Text('Status token'),
                    subtitle: const Text(
                      'Access token tersimpan di secure storage, '
                      'refresh token tidak pernah masuk SharedPreferences.',
                    ),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.sync_problem_outlined),
                    title: const Text('401 diterima saat pemuatan terakhir'),
                    trailing: Text(
                      '${result.unauthorizedHits}×',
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
              label: const Text('Kedaluwarsakan access token (401 → refresh → retry)'),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () => ref
                  .read(profileProvider.notifier)
                  .simulateDeadRefreshToken(),
              icon: const Icon(Icons.link_off),
              label: const Text('Matikan refresh token (paksa login ulang)'),
            ),
            const SizedBox(height: 16),
            const _TokenPreview(),
            const SizedBox(height: 16),
            Text(
              'Pengumuman',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Card(
              child: ListTile(
                leading: const CircleAvatar(child: Text('3')),
                title: const Text('Jadwal kuliah berubah'),
                subtitle: const Text('Deep link tujuan notifikasi'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push(AppRoutes.announcementPath('3')),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Menampilkan token dalam bentuk terpotong saja, sebagai bukti bahwa token
/// tidak pernah dicetak utuh.
class _TokenPreview extends ConsumerWidget {
  const _TokenPreview();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final store = ref.watch(tokenStoreProvider);

    return Card(
      child: FutureBuilder<List<String?>>(
        future: Future.wait([store.readAccess(), store.readRefresh()]),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const ListTile(title: Text('Memuat token…'));
          }
          final access = snapshot.data![0];
          final refresh = snapshot.data![1];
          return Column(
            children: [
              ListTile(
                leading: const Icon(Icons.vpn_key_outlined),
                title: const Text('Access token'),
                subtitle: Text(TokenStore.mask(access)),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.vpn_key),
                title: const Text('Refresh token'),
                subtitle: Text(TokenStore.mask(refresh)),
              ),
            ],
          );
        },
      ),
    );
  }
}
