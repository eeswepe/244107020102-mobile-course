import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/network_errors.dart';
import '../data/paged_posts.dart';

class PagedPostPage extends ConsumerStatefulWidget {
  const PagedPostPage({super.key});

  @override
  ConsumerState<PagedPostPage> createState() => _PagedPostPageState();
}

class _PagedPostPageState extends ConsumerState<PagedPostPage> {
  final _controller = ScrollController();

  @override
  void initState() {
    super.initState();
    _controller.addListener(_loadNextPageWhenNearEnd);
  }

  void _loadNextPageWhenNearEnd() {
    if (!_controller.hasClients) return;
    if (_controller.position.pixels >=
        _controller.position.maxScrollExtent - 200) {
      ref.read(pagedPostsProvider.notifier).loadNextPage();
    }
  }

  @override
  void dispose() {
    _controller
      ..removeListener(_loadNextPageWhenNearEnd)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(pagedPostsProvider);

    if (state.items.isEmpty && state.error != null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Posts Pagination')),
        body: _ErrorView(
          message: friendlyErrorMessage(state.error!),
          onRetry: () => ref.read(pagedPostsProvider.notifier).loadFirstPage(),
        ),
      );
    }

    if (state.items.isEmpty) {
      return const Scaffold(
        appBar: _PagedAppBar(),
        body: Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      appBar: const _PagedAppBar(),
      body: ListView.separated(
        controller: _controller,
        padding: const EdgeInsets.symmetric(vertical: 8),
        itemCount: state.items.length + 1,
        separatorBuilder: (_, index) => index < state.items.length - 1
            ? const Divider(height: 1)
            : const SizedBox.shrink(),
        itemBuilder: (context, index) {
          if (index == state.items.length) {
            return _PaginationFooter(state: state);
          }

          final post = state.items[index];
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
    );
  }
}

class _PagedAppBar extends StatelessWidget implements PreferredSizeWidget {
  const _PagedAppBar();

  @override
  Widget build(BuildContext context) {
    return AppBar(title: const Text('Posts Pagination'));
  }

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);
}

class _PaginationFooter extends StatelessWidget {
  const _PaginationFooter({required this.state});

  final PagedPostsState state;

  @override
  Widget build(BuildContext context) {
    if (state.isLoadingMore) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: Center(child: CircularProgressIndicator()),
      );
    }

    if (!state.hasMore) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: Center(child: Text('Semua data termuat.')),
      );
    }

    if (state.error != null) {
      return Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Text(friendlyErrorMessage(state.error!)),
            const SizedBox(height: 8),
            const Text('Scroll lagi untuk mencoba kembali.'),
          ],
        ),
      );
    }

    return const SizedBox(height: 16);
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            FilledButton(onPressed: onRetry, child: const Text('Coba lagi')),
          ],
        ),
      ),
    );
  }
}
