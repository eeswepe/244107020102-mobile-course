import 'package:flutter_test/flutter_test.dart';

import 'package:week4_networking_rest_api/data/models/post.dart';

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
}
