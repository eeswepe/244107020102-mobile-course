import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'models/post.dart';
import 'network_errors.dart';
import 'providers.dart';

/// Toggle simulasi offline yang deterministik.
///
/// Dipakai agar demo dan testing tidak bergantung pada kondisi Wi-Fi kelas.
class ForceOfflineNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  void toggle() => state = !state;
}

final forceOfflineProvider = NotifierProvider<ForceOfflineNotifier, bool>(
  ForceOfflineNotifier.new,
);

/// Snapshot cache-first: data yang sedang tampil beserta asalnya.
class PostsSnapshot {
  const PostsSnapshot({
    required this.posts,
    this.cachedAt,
    this.fromCache = false,
    this.refreshing = false,
    this.error,
  });

  final List<Post> posts;
  final DateTime? cachedAt;
  final bool fromCache;
  final bool refreshing;
  final Object? error;

  PostsSnapshot copyWith({
    List<Post>? posts,
    DateTime? cachedAt,
    bool? fromCache,
    bool? refreshing,
    Object? error,
    bool clearError = false,
  }) {
    return PostsSnapshot(
      posts: posts ?? this.posts,
      cachedAt: cachedAt ?? this.cachedAt,
      fromCache: fromCache ?? this.fromCache,
      refreshing: refreshing ?? this.refreshing,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

class PostsNotifier extends AsyncNotifier<PostsSnapshot> {
  @override
  Future<PostsSnapshot> build() async {
    final sync = ref.watch(syncServiceProvider);
    final cached = await sync.loadPostsCacheFirst();
    final cachedAt = await sync.readCachedAt();

    // 1. Kembalikan cache segera supaya UI tidak blank saat offline.
    // 2. Refresh dari jaringan di background, lalu simpan hasilnya.
    unawaited(_refreshInBackground());

    return PostsSnapshot(posts: cached, cachedAt: cachedAt, fromCache: true);
  }

  Future<void> refresh() async {
    final current = state.value ?? const PostsSnapshot(posts: []);

    if (ref.read(forceOfflineProvider)) {
      state = AsyncData(
        current.copyWith(
          refreshing: false,
          error: const OfflineSimulationError(),
        ),
      );
      return;
    }

    state = AsyncData(current.copyWith(refreshing: true, clearError: true));
    try {
      state = AsyncData(await _fetchAndCache());
    } catch (error) {
      state = AsyncData(current.copyWith(refreshing: false, error: error));
    }
  }

  Future<void> _refreshInBackground() async {
    if (ref.read(forceOfflineProvider)) {
      state = AsyncData(
        (state.value ?? const PostsSnapshot(posts: [])).copyWith(
          refreshing: false,
          error: const OfflineSimulationError(),
        ),
      );
      return;
    }

    try {
      state = AsyncData(await _fetchAndCache());
    } catch (error) {
      // Data cache tetap ditampilkan; kegagalan refresh hanya dilaporkan.
      final current = state.value ?? const PostsSnapshot(posts: []);
      state = AsyncData(
        current.copyWith(refreshing: false, fromCache: true, error: error),
      );
    }
  }

  Future<PostsSnapshot> _fetchAndCache() async {
    final sync = ref.read(syncServiceProvider);
    final posts = await sync.refreshPosts();
    return PostsSnapshot(posts: posts, cachedAt: await sync.readCachedAt());
  }
}

final postsProvider = AsyncNotifierProvider<PostsNotifier, PostsSnapshot>(
  PostsNotifier.new,
  retry: (retryCount, error) => null,
);
