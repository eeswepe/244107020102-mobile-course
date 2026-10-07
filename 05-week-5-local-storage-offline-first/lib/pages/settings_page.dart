import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/formatters.dart';
import '../data/network_errors.dart';
import '../data/prefs_providers.dart';

/// Halaman pengaturan: toggle tema gelap dan waktu terakhir aplikasi dibuka.
///
/// Widget hanya membaca provider; seluruh akses `SharedPreferences` berada di
/// `PrefsRepository`.
class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final darkMode = ref.watch(darkModeProvider);
    final lastOpened = ref.watch(lastOpenedProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Pengaturan')),
      body: ListView(
        children: [
          darkMode.when(
            data: (value) => SwitchListTile(
              title: const Text('Tema gelap'),
              subtitle: const Text('Disimpan sebagai preferensi lokal'),
              value: value,
              onChanged: (_) =>
                  ref.read(darkModeProvider.notifier).toggle(),
            ),
            loading: () => const ListTile(
              title: Text('Tema gelap'),
              trailing: SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
            error: (error, _) => ListTile(
              title: const Text('Tema gelap'),
              subtitle: Text(friendlyErrorMessage(error)),
            ),
          ),
          const Divider(height: 1),
          lastOpened.when(
            data: (value) => ListTile(
              leading: const Icon(Icons.history),
              title: const Text('Terakhir dibuka'),
              subtitle: Text(
                value == null ? 'Belum pernah dibuka' : formatDateTime(value),
              ),
              trailing: IconButton(
                tooltip: 'Tandai dibuka sekarang',
                icon: const Icon(Icons.refresh),
                onPressed: () =>
                    ref.read(lastOpenedProvider.notifier).markNow(),
              ),
            ),
            loading: () => const ListTile(
              leading: Icon(Icons.history),
              title: Text('Terakhir dibuka'),
              trailing: SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
            error: (error, _) => ListTile(
              leading: const Icon(Icons.history),
              title: const Text('Terakhir dibuka'),
              subtitle: Text(friendlyErrorMessage(error)),
            ),
          ),
          const Divider(height: 1),
          ListTile(
            leading: const Icon(Icons.sticky_note_2_outlined),
            title: const Text('Catatan offline'),
            subtitle: const Text('CRUD catatan di SQLite perangkat'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/notes'),
          ),
          const Divider(height: 1),
          ListTile(
            leading: const Icon(Icons.cloud_download_outlined),
            title: const Text('Postingan cache-first'),
            subtitle: const Text('Cache lokal + refresh jaringan di background'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/posts'),
          ),
        ],
      ),
    );
  }
}
