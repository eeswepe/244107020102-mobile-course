import 'package:dio/dio.dart';

import '../models/post.dart';

/// CRUD post ke REST API; urusan cache dan sinkronisasi ada di `sync.dart`.
class PostRepository {
  PostRepository(this._dio);

  final Dio _dio;

  Future<List<Post>> fetchPosts() async {
    final response = await _dio.get<List<dynamic>>('/posts');
    return (response.data ?? const <dynamic>[])
        .whereType<Map<String, dynamic>>()
        .map(Post.fromJson)
        .toList();
  }
}
