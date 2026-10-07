import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:sqflite/sqflite.dart';

import '../local/db.dart';
import '../models/post.dart';

/// Satu-satunya pintu data post: jaringan (Dio) sekaligus cache lokal.
///
/// Alur cache-first: baca `cached_posts` seketika agar UI tidak kosong saat
/// offline, lalu refresh dari jaringan di background dan simpan hasilnya.
class PostRepository {
  PostRepository({required Dio dio, Future<Database> Function()? openDb})
      : _dio = dio,
        _openDb = openDb ?? openNotesDb;

  static const _cacheTable = 'cached_posts';

  final Dio _dio;
  final Future<Database> Function() _openDb;

  Future<List<Post>> readCachedPosts() async {
    final db = await _openDb();
    final rows = await db.query(_cacheTable, orderBy: 'id ASC');
    return rows.map(_decodeRow).whereType<Post>().toList();
  }

  Future<DateTime?> readCachedAt() async {
    final db = await _openDb();
    final rows = await db.rawQuery(
        'SELECT MAX(cached_at) AS cached_at FROM $_cacheTable');
    final raw = rows.first['cached_at'] as String?;
    return raw == null ? null : DateTime.tryParse(raw);
  }

  Future<List<Post>> fetchPosts() async {
    final response = await _dio.get<List<dynamic>>('/posts');
    return (response.data ?? const <dynamic>[])
        .whereType<Map<String, dynamic>>()
        .map(Post.fromJson)
        .toList();
  }

  /// Menyimpan hasil jaringan ke cache; entri lama yang tidak lagi dikirim
  /// server ikut dibersihkan agar cache tidak menumpuk data basi.
  Future<void> savePosts(List<Post> posts) async {
    if (posts.isEmpty) return;

    final db = await _openDb();
    final cachedAt = DateTime.now().toIso8601String();
    final batch = db.batch();
    for (final post in posts) {
      batch.insert(
        _cacheTable,
        {
          'id': post.id,
          'payload': jsonEncode(post.toJson()),
          'cached_at': cachedAt,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    batch.delete(
      _cacheTable,
      where: 'id NOT IN (${List.filled(posts.length, '?').join(', ')})',
      whereArgs: posts.map((post) => post.id).toList(),
    );
    await batch.commit(noResult: true);
  }

  Post? _decodeRow(Map<String, Object?> row) {
    final payload = row['payload'] as String?;
    if (payload == null) return null;
    final decoded = jsonDecode(payload);
    if (decoded is! Map<String, dynamic>) return null;
    return Post.fromJson(decoded);
  }
}
