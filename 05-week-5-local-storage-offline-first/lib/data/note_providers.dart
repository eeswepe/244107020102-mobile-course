import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'local/note.dart';
import 'repositories/note_repository.dart';

final noteRepositoryProvider = Provider<NoteRepository>(
  (ref) => NoteRepository(),
);

class NotesNotifier extends AsyncNotifier<List<Note>> {
  @override
  Future<List<Note>> build() {
    return ref.watch(noteRepositoryProvider).fetchNotes();
  }

  /// Setiap mutasi mengembalikan state terbaru dari database lokal sehingga
  /// daftar dan badge dirty selalu sinkron tanpa refresh manual.
  Future<void> addNote({required String title, String body = ''}) async {
    final repository = ref.read(noteRepositoryProvider);
    state = await AsyncValue.guard(() async {
      await repository.addNote(title: title, body: body);
      return repository.fetchNotes();
    });
  }

  Future<void> updateNote(Note note) async {
    final repository = ref.read(noteRepositoryProvider);
    state = await AsyncValue.guard(() async {
      await repository.updateNote(note);
      return repository.fetchNotes();
    });
  }

  Future<void> deleteNote(int id) async {
    final repository = ref.read(noteRepositoryProvider);
    state = await AsyncValue.guard(() async {
      await repository.deleteNote(id);
      return repository.fetchNotes();
    });
  }

  /// Mengirim antrean catatan kotor ke server (disimulasikan) dan
  /// mengembalikan jumlah catatan yang berhasil disinkronkan.
  Future<int> syncNotes() async {
    final repository = ref.read(noteRepositoryProvider);
    final dirtyCount = await repository.countDirty();
    if (dirtyCount == 0) return 0;

    state = await AsyncValue.guard(() async {
      await repository.syncNotes();
      return repository.fetchNotes();
    });
    return dirtyCount;
  }
}

final notesProvider = AsyncNotifierProvider<NotesNotifier, List<Note>>(
  NotesNotifier.new,
  retry: (retryCount, error) => null,
);

/// Jumlah catatan yang belum tersinkron, dihitung repository setiap kali
/// daftar catatan berubah.
final dirtyCountProvider = FutureProvider<int>((ref) async {
  await ref.watch(notesProvider.future);
  return ref.watch(noteRepositoryProvider).countDirty();
});
