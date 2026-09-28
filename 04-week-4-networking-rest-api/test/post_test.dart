import 'package:flutter_test/flutter_test.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:week4_networking_rest_api/data/network_errors.dart';
import 'package:week4_networking_rest_api/data/models/post.dart';
import 'package:week4_networking_rest_api/data/providers.dart';
import 'package:week4_networking_rest_api/data/repositories/post_repository.dart';

class FakePostRepository extends PostRepository {
  FakePostRepository({this.items, this.throwError = false}) : super(Dio());

  final List<Post>? items;
  final bool throwError;

  @override
  Future<List<Post>> fetchPosts() async {
    if (throwError) {
      throw DioException(
        requestOptions: RequestOptions(path: '/posts'),
        type: DioExceptionType.connectionError,
      );
    }
    return items ?? const [];
  }
}

void main() {
  test('fromJson uses safe defaults for missing fields', () {
    final post = Post.fromJson({'id': 7});

    expect(post.id, 7);
    expect(post.userId, 0);
    expect(post.title, '');
    expect(post.body, '');
  });

  test('toJson returns the complete post map', () {
    const post = Post(userId: 1, id: 2, title: 'Title', body: 'Body');

    expect(post.toJson(), {
      'userId': 1,
      'id': 2,
      'title': 'Title',
      'body': 'Body',
    });
  });

  test('provider returns posts from a fake repository', () async {
    final container = ProviderContainer(
      overrides: [
        postRepositoryProvider.overrideWithValue(
          FakePostRepository(
            items: [
              const Post(userId: 1, id: 1, title: 'Test', body: 'Body'),
            ],
          ),
        ),
      ],
    );
    addTearDown(container.dispose);

    final posts = await container.read(postListProvider.future);

    expect(posts.single.title, 'Test');
  });

  test('provider exposes repository errors', () async {
    final container = ProviderContainer(
      overrides: [
        postRepositoryProvider.overrideWithValue(
          FakePostRepository(throwError: true),
        ),
      ],
    );
    addTearDown(container.dispose);

    expect(
      () => container.read(postListProvider.future),
      throwsA(isA<DioException>()),
    );
  });

  test('connection errors get a friendly message', () {
    final error = DioException(
      requestOptions: RequestOptions(path: '/posts'),
      type: DioExceptionType.connectionError,
    );

    expect(friendlyErrorMessage(error), contains('terhubung'));
  });
}
