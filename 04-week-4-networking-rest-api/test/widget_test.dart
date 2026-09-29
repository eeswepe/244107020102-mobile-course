import 'package:flutter/material.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:week4_networking_rest_api/data/comment_providers.dart';
import 'package:week4_networking_rest_api/data/models/comment.dart';
import 'package:week4_networking_rest_api/data/models/post.dart';
import 'package:week4_networking_rest_api/data/providers.dart';
import 'package:week4_networking_rest_api/data/repositories/comment_repository.dart';
import 'package:week4_networking_rest_api/data/repositories/post_repository.dart';
import 'package:week4_networking_rest_api/pages/paged_post_page.dart';
import 'package:week4_networking_rest_api/widgets/post_tile.dart';
import 'package:week4_networking_rest_api/pages/post_detail_page.dart';

void main() {
  const post = Post(
    userId: 1,
    id: 1,
    title: 'Test title',
    body: 'Test body',
  );

  testWidgets('PostTile displays post content and handles taps', (
    tester,
  ) async {
    var tapped = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PostTile(post: post, onTap: () => tapped = true),
        ),
      ),
    );

    expect(find.text('Test title'), findsOneWidget);
    expect(find.text('Test body'), findsOneWidget);
    await tester.tap(find.byType(PostTile));

    expect(tapped, isTrue);
  });

  testWidgets('PostDetailPage displays post and comments', (tester) async {
    const comment = Comment(
      postId: 1,
      id: 1,
      name: 'Test commenter',
      email: 'test@example.com',
      body: 'Test comment body',
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          commentsProvider.overrideWith2(
            (_) => _FakeCommentsNotifier(const [comment]),
          ),
        ],
        child: const MaterialApp(home: PostDetailPage(post: post)),
      ),
    );
    await tester.pump();

    expect(find.text('Test title'), findsOneWidget);
    expect(find.text('Test body'), findsOneWidget);
    expect(find.text('Test commenter'), findsOneWidget);
    expect(find.text('test@example.com\nTest comment body'), findsOneWidget);
  });

  testWidgets('pagination post opens the detail page when tapped', (
    tester,
  ) async {
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (context, state) => const PagedPostPage(),
        ),
        GoRoute(
          path: '/post/:id',
          builder: (context, state) => PostDetailPage(
            post: state.extra! as Post,
          ),
        ),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          postRepositoryProvider.overrideWithValue(
            _FakePostRepository([
              post,
            ]),
          ),
          commentRepositoryProvider.overrideWithValue(
            _FakeCommentRepository(),
          ),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byType(PostTile));
    await tester.pumpAndSettle();

    expect(find.byType(PostDetailPage), findsOneWidget);
    expect(find.text('Test title'), findsOneWidget);
  });
}

class _FakeCommentsNotifier extends CommentsNotifier {
  _FakeCommentsNotifier(this.items) : super(1);

  final List<Comment> items;

  @override
  Future<List<Comment>> build() async => items;
}

class _FakePostRepository extends PostRepository {
  _FakePostRepository(this.items) : super(Dio());

  final List<Post> items;

  @override
  Future<List<Post>> fetchPostsPage({required int page, int limit = 10}) async {
    return items;
  }
}

class _FakeCommentRepository extends CommentRepository {
  _FakeCommentRepository() : super(Dio());

  @override
  Future<List<Comment>> fetchComments(int postId) async => const [];
}
