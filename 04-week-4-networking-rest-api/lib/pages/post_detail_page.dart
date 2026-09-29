import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/comment_providers.dart';
import '../data/models/post.dart';
import '../data/network_errors.dart';

class PostDetailPage extends ConsumerWidget {
  const PostDetailPage({required this.post, super.key});

  final Post post;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final commentsAsync = ref.watch(commentsProvider(post.id));

    return Scaffold(
      appBar: AppBar(title: const Text('Detail Post')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(post.title, style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 12),
          Text(post.body, style: Theme.of(context).textTheme.bodyLarge),
          const SizedBox(height: 28),
          Text('Komentar', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          commentsAsync.when(
            loading: () => const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (error, _) => _CommentsError(
              message: friendlyErrorMessage(error),
              onRetry: () => ref.invalidate(commentsProvider(post.id)),
            ),
            data: (comments) {
              if (comments.isEmpty) {
                return const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Text('Belum ada komentar.'),
                );
              }

              return Column(
                children: [
                  for (final comment in comments)
                    Card(
                      child: ListTile(
                        title: Text(comment.name),
                        subtitle: Text('${comment.email}\n${comment.body}'),
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _CommentsError extends StatelessWidget {
  const _CommentsError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(message),
        const SizedBox(height: 8),
        FilledButton(onPressed: onRetry, child: const Text('Coba lagi')),
      ],
    );
  }
}
