import 'package:dio/dio.dart';

import '../models/post.dart';

class PostRepository {
  PostRepository(this._dio);

  final Dio _dio;

  Future<List<Post>> fetchPosts() async {
    final response = await _dio.get<List<dynamic>>('/posts');
    return _parsePosts(response.data);
  }

  Future<List<Post>> fetchPostsPage({required int page, int limit = 10}) async {
    final response = await _dio.get<List<dynamic>>(
      '/posts',
      queryParameters: {'_page': page, '_limit': limit},
    );
    return _parsePosts(response.data);
  }

  List<Post> _parsePosts(List<dynamic>? data) {
    return (data ?? const <dynamic>[])
        .whereType<Map<String, dynamic>>()
        .map(Post.fromJson)
        .toList();
  }
}
