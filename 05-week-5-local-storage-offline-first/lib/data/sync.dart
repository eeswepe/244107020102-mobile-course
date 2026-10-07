import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import 'local/db.dart';
import 'models/post.dart';
import 'repositories/note_repository.dart';
import 'repositories/post_repository.dart';

/// Penyimpanan cache payload post di tabel `cached_posts`.
///
/// Dipisahkan dari [PostRepository] agar repository tetap fokus pada CRUD
/// jaringan, sedangkan urusan cache dan sinkronisasi berada di [SyncService].
class PostCacheStore {
  PostCacheStore({Future<Database> Function()? openDb})
      : _openDb = openDb ?? openNotesDb;

  static const _table = 'cached_posts';

  final Future<Database> Function() _openDb;

  Future<List<Post>> readPosts() async {
    final db = await _openDb();
    final rows = await db.query(_table, orderBy: 'id ASC');
    return rows.map(_decodeRow).whereType<Post>().toList();
  }

  Future<DateTime?> readCachedAt() async {
    final db = await _openDb();
    final rows =
        await db.rawQuery('SELECT MAX(cached_at) AS cached_at FROM $_table');
    final raw = rows.first['cached_at'] as String?;
    return raw == null ? null : DateTime.tryParse(raw);
  }

  /// Menyimpan hasil jaringan; entri yang tidak lagi dikirim server dibuang
  /// agar cache tidak menyimpan data basi.
  Future<void> savePosts(List<Post> posts) async {
    if (posts.isEmpty) return;

    final db = await _openDb();
    final cachedAt = DateTime.now().toIso8601String();
    final batch = db.batch();
    for (final post in posts) {
      batch.insert(
        _table,
        {
          'id': post.id,
          'payload': jsonEncode(post.toJson()),
          'cached_at': cachedAt,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    batch.delete(
      _table,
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

/// Orkestrasi offline-first: cache-first read untuk data bacaan dan antrean
/// sinkronisasi untuk data tulisan.
class SyncService {
  SyncService({
    required PostRepository posts,
    required PostCacheStore cache,
    required NoteRepository notes,
  })  : _posts = posts,
        _cache = cache,
        _notes = notes;

  final PostRepository _posts;
  final PostCacheStore _cache;
  final NoteRepository _notes;

  /// 1. Segera kembalikan cache agar UI tidak blank saat offline.
  /// 2. Pemanggil menjalankan [refreshPosts] di background untuk memperbarui.
  Future<List<Post>> loadPostsCacheFirst() => _cache.readPosts();

  Future<DateTime?> readCachedAt() => _cache.readCachedAt();

  Future<List<Post>> refreshPosts() async {
    final posts = await _posts.fetchPosts();
    await _cache.savePosts(posts);
    return posts;
  }

  /// Mengirim antrean catatan kotor ke server.
  ///
  /// Pada project nyata, setiap catatan `dirty` dikirim ke REST API di sini
  /// dan baru ditandai bersih setelah server menjawab 2xx. Karena codelab ini
  /// belum punya backend tulis, server disimulasikan dengan delay.
  Future<int> syncNotes() async {
    final dirtyCount = await _notes.countDirty();
    if (dirtyCount == 0) return 0;

    await Future<void>.delayed(const Duration(seconds: 1));
    await _notes.markAllSynced();
    return dirtyCount;
  }
}
