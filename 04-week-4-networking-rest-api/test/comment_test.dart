import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:week4_networking_rest_api/data/comment_providers.dart';
import 'package:week4_networking_rest_api/data/models/comment.dart';
import 'package:week4_networking_rest_api/data/network_errors.dart';
import 'package:week4_networking_rest_api/data/repositories/comment_repository.dart';

class FakeCommentRepository extends CommentRepository {
  FakeCommentRepository({this.items, this.throwError = false}) : super(Dio());

  final List<Comment>? items;
  final bool throwError;

  @override
  Future<List<Comment>> fetchComments(int postId) async {
    if (throwError) {
      throw DioException(
        requestOptions: RequestOptions(path: '/comments'),
        type: DioExceptionType.connectionError,
      );
    }
    return items ?? const [];
  }
}

void main() {
  test('Comment.fromJson uses safe defaults for missing fields', () {
    final comment = Comment.fromJson({'id': 10});

    expect(comment.id, 10);
    expect(comment.postId, 0);
    expect(comment.name, '');
    expect(comment.email, '');
    expect(comment.body, '');
  });

  test('comments provider returns comments from a fake repository', () async {
    final container = ProviderContainer(
      overrides: [
        commentRepositoryProvider.overrideWithValue(
          FakeCommentRepository(
            items: [
              const Comment(
                postId: 1,
                id: 1,
                name: 'Test comment',
                email: 'test@example.com',
                body: 'Body',
              ),
            ],
          ),
        ),
      ],
    );
    addTearDown(container.dispose);

    final comments = await container.read(commentsProvider(1).future);

    expect(comments.single.postId, 1);
    expect(comments.single.name, 'Test comment');
  });

  test('comments provider exposes repository errors', () async {
    final container = ProviderContainer(
      overrides: [
        commentRepositoryProvider.overrideWithValue(
          FakeCommentRepository(throwError: true),
        ),
      ],
    );
    addTearDown(container.dispose);

    expect(
      () => container.read(commentsProvider(1).future),
      throwsA(isA<DioException>()),
    );
  });

  test('connection errors get a friendly message', () {
    final error = DioException(
      requestOptions: RequestOptions(path: '/comments'),
      type: DioExceptionType.connectionError,
    );

    expect(friendlyErrorMessage(error), contains('terhubung'));
  });
}
