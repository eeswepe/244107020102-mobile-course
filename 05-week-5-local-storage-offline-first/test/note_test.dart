import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:week5_offline_notes/data/local/note.dart';
import 'package:week5_offline_notes/data/note_providers.dart';
import 'package:week5_offline_notes/data/providers.dart';
import 'package:week5_offline_notes/data/repositories/note_repository.dart';
import 'package:week5_offline_notes/data/repositories/post_repository.dart';
import 'package:week5_offline_notes/data/sync.dart';

/// Repository palsu agar test tidak menyentuh SQLite sungguhan.
class FakeNoteRepository extends NoteRepository {
  FakeNoteRepository({this.items = const [], this.throwError = false})
      : super(openDb: () => throw UnimplementedError());

  final List<Note> items;
  final bool throwError;

  List<Note> _current = const [];
  bool _loaded = false;

  List<Note> get _notes {
    if (!_loaded) {
      _current = List.of(items);
      _loaded = true;
    }
    return _current;
  }

  @override
  Future<List<Note>> fetchNotes() async {
    if (throwError) throw Exception('db locked (simulasi)');
    return _notes;
  }

  @override
  Future<Note?> fetchNote(int id) async {
    if (throwError) throw Exception('db locked (simulasi)');
    for (final note in _notes) {
      if (note.id == id) return note;
    }
    return null;
  }

  @override
  Future<int> countDirty() =>
      Future.value(_notes.where((note) => note.dirty).length);

  @override
  Future<void> markAllSynced() async {
    _current = _notes.map((note) => note.copyWith(dirty: false)).toList();
  }
}

void main() {
  test('fromMap aman terhadap field yang hilang', () {
    final note = Note.fromMap({'title': 'Belanja'});

    expect(note.title, 'Belanja');
    expect(note.body, '');
    expect(note.id, isNull);
    expect(note.dirty, isFalse);
    expect(note.updatedAt, DateTime.fromMillisecondsSinceEpoch(0));
  });

  test('flag dirty bertahan pada serialisasi', () {
    final note = Note(
      title: 'a',
      updatedAt: DateTime(2026, 9, 18),
      dirty: true,
    );

    final restored = Note.fromMap(note.toMap());

    expect(restored.dirty, isTrue);
    expect(restored.updatedAt, DateTime(2026, 9, 18));
  });

  test('provider sukses dengan repository palsu', () async {
    final container = ProviderContainer(
      overrides: [
        noteRepositoryProvider.overrideWithValue(
          FakeNoteRepository(items: [
            Note(title: 'Tes', updatedAt: DateTime.now(), dirty: true),
          ]),
        ),
      ],
    );
    addTearDown(container.dispose);

    final notes = await container.read(notesProvider.future);

    expect(notes.length, 1);
    expect(notes.first.title, 'Tes');
    expect(await container.read(dirtyCountProvider.future), 1);
  });

  test('provider error dengan repository palsu', () async {
    final container = ProviderContainer(
      overrides: [
        noteRepositoryProvider.overrideWithValue(
          FakeNoteRepository(throwError: true),
        ),
      ],
    );
    addTearDown(container.dispose);

    await expectLater(
      container.read(notesProvider.future),
      throwsA(isA<Exception>()),
    );
  });

  test('detail catatan dibaca dari repository, bukan dari state daftar',
      () async {
    final container = ProviderContainer(
      overrides: [
        noteRepositoryProvider.overrideWithValue(
          FakeNoteRepository(items: [
            Note(id: 1, title: 'Pertama', updatedAt: DateTime.now()),
            Note(id: 2, title: 'Kedua', updatedAt: DateTime.now()),
          ]),
        ),
      ],
    );
    addTearDown(container.dispose);

    final note = await container.read(noteDetailProvider(2).future);

    expect(note?.title, 'Kedua');
    expect(await container.read(noteDetailProvider(9).future), isNull);
  });

  test('syncNotes menandai catatan kotor sebagai tersinkron', () async {
    final repository = FakeNoteRepository(items: [
      Note(id: 1, title: 'a', updatedAt: DateTime.now(), dirty: true),
      Note(id: 2, title: 'b', updatedAt: DateTime.now(), dirty: true),
      Note(id: 3, title: 'c', updatedAt: DateTime.now()),
    ]);
    final sync = SyncService(
      posts: PostRepository(Dio()),
      cache: PostCacheStore(openDb: () => throw UnimplementedError()),
      notes: repository,
    );

    expect(await sync.syncNotes(), 2);
    expect(await repository.countDirty(), 0);
    expect(await sync.syncNotes(), 0);
  });
}
