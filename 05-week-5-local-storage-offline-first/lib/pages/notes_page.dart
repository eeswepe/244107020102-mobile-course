import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/formatters.dart';
import '../data/local/note.dart';
import '../data/network_errors.dart';
import '../data/note_providers.dart';
import '../widgets/note_form_dialog.dart';

/// Halaman catatan yang membaca dan menulis langsung ke SQLite lewat provider.
///
/// Karena data tersimpan di perangkat, halaman ini tetap berfungsi penuh
/// dalam mode pesawat. Badge pada AppBar menampilkan jumlah catatan yang
/// belum tersinkron (`dirty`).
class NotesPage extends ConsumerWidget {
  const NotesPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notes = ref.watch(notesProvider);
    final dirtyCount = ref.watch(dirtyCountProvider).value ?? 0;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Catatan Offline'),
        actions: [
          Center(
            child: Badge(
              isLabelVisible: dirtyCount > 0,
              label: Text('$dirtyCount'),
              child: const Icon(Icons.cloud_upload_outlined),
            ),
          ),
          IconButton(
            tooltip: 'Sinkronkan catatan belum tersinkron',
            icon: const Icon(Icons.sync),
            onPressed: () => _sync(context, ref),
          ),
          IconButton(
            tooltip: 'Pengaturan',
            icon: const Icon(Icons.settings),
            onPressed: () => context.go('/'),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showNoteDialog(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('Catatan'),
      ),
      body: notes.when(
        data: (items) {
          if (items.isEmpty) {
            return const _EmptyNotes();
          }

          return ListView.separated(
            padding: const EdgeInsets.symmetric(vertical: 8),
            itemCount: items.length,
            separatorBuilder: (_, _) => const Divider(height: 1),
            itemBuilder: (context, index) {
              final note = items[index];
              return ListTile(
                leading: CircleAvatar(
                  backgroundColor: note.dirty
                      ? Theme.of(context).colorScheme.errorContainer
                      : null,
                  child: Icon(
                    note.dirty ? Icons.cloud_off : Icons.check,
                    size: 18,
                  ),
                ),
                title: Text(
                  note.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(
                  note.dirty
                      ? 'Belum tersinkron • ${formatDateTime(note.updatedAt)}'
                      : formatDateTime(note.updatedAt),
                ),
                onTap: () => _showNoteDialog(context, ref, note: note),
                trailing: IconButton(
                  tooltip: 'Hapus',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () => _delete(context, ref, note),
                ),
              );
            },
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => _NotesError(
          message: friendlyErrorMessage(error),
          onRetry: () => ref.invalidate(notesProvider),
        ),
      ),
    );
  }

  /// Menjalankan antrean sinkronisasi catatan kotor, lalu melaporkan
  /// hasilnya ke pengguna.
  Future<void> _sync(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    final synced = await ref.read(notesProvider.notifier).syncNotes();

    messenger.showSnackBar(
      SnackBar(
        content: Text(
          synced == 0
              ? 'Tidak ada catatan yang perlu disinkronkan.'
              : '$synced catatan berhasil disinkronkan.',
        ),
      ),
    );
  }

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    Note note,
  ) async {
    final id = note.id;
    if (id == null) return;

    await ref.read(notesProvider.notifier).deleteNote(id);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('"${note.title}" dihapus.')),
    );
  }

  /// Dialog yang dipakai untuk menambah dan mengubah catatan.
  Future<void> _showNoteDialog(
    BuildContext context,
    WidgetRef ref, {
    Note? note,
  }) async {
    final draft = await NoteFormDialog.show(context, note: note);
    if (draft == null) return;

    final notifier = ref.read(notesProvider.notifier);
    if (note == null) {
      await notifier.addNote(title: draft.title, body: draft.body);
    } else {
      await notifier.updateNote(
        note.copyWith(title: draft.title, body: draft.body),
      );
    }
  }
}

class _EmptyNotes extends StatelessWidget {
  const _EmptyNotes();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(24),
        child: Text(
          'Belum ada catatan.\nTekan tombol + untuk menambah catatan pertama.',
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}

class _NotesError extends StatelessWidget {
  const _NotesError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, size: 40),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            FilledButton(onPressed: onRetry, child: const Text('Coba lagi')),
          ],
        ),
      ),
    );
  }
}
