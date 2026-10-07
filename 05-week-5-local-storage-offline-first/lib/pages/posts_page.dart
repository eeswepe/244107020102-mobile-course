import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/formatters.dart';
import '../data/network_errors.dart';
import '../data/post_providers.dart';

/// Halaman post dengan pola cache-first.
///
/// Data lokal ditampilkan lebih dulu, refresh jaringan berjalan di background,
/// dan toggle mode offline memaksa aplikasi memakai cache saja.
class PostsPage extends ConsumerWidget {
  const PostsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final snapshot = ref.watch(postsProvider);
    final forceOffline = ref.watch(forceOfflineProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Postingan Cache-First'),
        actions: [
          IconButton(
            tooltip: forceOffline
                ? 'Mode offline simulasi aktif'
                : 'Mode offline simulasi nonaktif',
            icon: Icon(forceOffline ? Icons.wifi_off : Icons.wifi),
            onPressed: () {
              ref.read(forceOfflineProvider.notifier).toggle();
              ref.read(postsProvider.notifier).refresh();
            },
          ),
          IconButton(
            tooltip: 'Refresh dari jaringan',
            icon: const Icon(Icons.refresh),
            onPressed: () => ref.read(postsProvider.notifier).refresh(),
          ),
        ],
      ),
      body: snapshot.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(friendlyErrorMessage(error), textAlign: TextAlign.center),
          ),
        ),
        data: (data) {
          return Column(
            children: [
              _CacheBanner(snapshot: data, forceOffline: forceOffline),
              if (data.error != null)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Text(
                    friendlyErrorMessage(data.error!),
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              Expanded(
                child: data.posts.isEmpty
                    ? const Center(
                        child: Padding(
                          padding: EdgeInsets.all(24),
                          child: Text(
                            'Cache kosong.\nMatikan mode offline lalu refresh '
                            'untuk mengunduh data.',
                            textAlign: TextAlign.center,
                          ),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        itemCount: data.posts.length,
                        separatorBuilder: (_, _) => const Divider(height: 1),
                        itemBuilder: (context, index) {
                          final post = data.posts[index];
                          return ListTile(
                            leading: CircleAvatar(child: Text('${post.id}')),
                            title: Text(
                              post.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            subtitle: Text(
                              post.body,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          );
                        },
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _CacheBanner extends StatelessWidget {
  const _CacheBanner({required this.snapshot, required this.forceOffline});

  final PostsSnapshot snapshot;
  final bool forceOffline;

  @override
  Widget build(BuildContext context) {
    final cachedAt = snapshot.cachedAt;
    final label = StringBuffer();

    if (forceOffline) {
      label.write('Mode offline simulasi: hanya cache lokal yang dipakai.');
    } else if (snapshot.fromCache) {
      label.write('Menampilkan cache lokal.');
    } else {
      label.write('Data terbaru dari jaringan.');
    }
    if (cachedAt != null) {
      label.write(' Cache: ${formatDateTime(cachedAt)}.');
    }

    return Container(
      width: double.infinity,
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: [
          if (snapshot.refreshing)
            const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          else
            const Icon(Icons.save_alt, size: 18),
          const SizedBox(width: 8),
          Expanded(child: Text(label.toString())),
        ],
      ),
    );
  }
}
