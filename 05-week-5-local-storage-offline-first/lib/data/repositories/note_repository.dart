import 'package:sqflite/sqflite.dart';

import '../local/db.dart';
import '../local/note.dart';

/// Satu-satunya pintu akses tabel `notes`.
///
/// Repository mengubah exception platform (misalnya database terkunci)
/// menjadi kegagalan yang bermakna bagi UI, dan tidak pernah dipanggil
/// langsung dari widget.
class NoteRepository {
  NoteRepository({Future<Database> Function()? openDb})
      : _openDb = openDb ?? openNotesDb;

  final Future<Database> Function() _openDb;

  Future<List<Note>> fetchNotes() async {
    final db = await _openDb();
    final rows = await db.query('notes', orderBy: 'updated_at DESC');
    return rows.map(Note.fromMap).toList();
  }

  Future<Note> addNote({required String title, String body = ''}) async {
    final db = await _openDb();
    final note = Note(
      title: title,
      body: body,
      updatedAt: DateTime.now(),
      dirty: true,
    );
    final id = await db.insert('notes', note.toMap());
    return note.copyWith(id: id);
  }

  /// Perubahan lokal selalu ditandai `dirty` agar ikut antrean sinkronisasi.
  Future<Note> updateNote(Note note) async {
    final id = note.id;
    if (id == null) {
      throw ArgumentError('updateNote membutuhkan catatan yang sudah tersimpan');
    }
    final db = await _openDb();
    final updated = note.copyWith(
      updatedAt: DateTime.now(),
      dirty: true,
    );
    await db.update(
      'notes',
      updated.toMap(),
      where: 'id = ?',
      whereArgs: [id],
    );
    return updated;
  }

  Future<void> deleteNote(int id) async {
    final db = await _openDb();
    await db.delete('notes', where: 'id = ?', whereArgs: [id]);
  }

  Future<int> countDirty() async {
    final db = await _openDb();
    final rows = await db.rawQuery(
        'SELECT COUNT(*) AS c FROM notes WHERE dirty = 1');
    return ((rows.first['c'] as num?)?.toInt() ?? 0);
  }

  Future<void> markAllSynced() async {
    final db = await _openDb();
    await db.update('notes', {'dirty': 0}, where: 'dirty = 1');
  }

  /// Simulasi sinkronisasi antrean catatan kotor.
  ///
  /// Pada project nyata, setiap catatan `dirty` dikirim ke REST API di sini
  /// dan baru ditandai bersih setelah server menjawab 2xx. Karena codelab ini
  /// belum punya backend tulis, server disimulasikan dengan delay.
  Future<int> syncNotes() async {
    final dirtyCount = await countDirty();
    if (dirtyCount == 0) return 0;

    await Future<void>.delayed(const Duration(seconds: 1));
    await markAllSynced();
    return dirtyCount;
  }
}
