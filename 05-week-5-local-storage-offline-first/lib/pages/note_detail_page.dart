import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/formatters.dart';
import '../data/local/note.dart';
import '../data/network_errors.dart';
import '../data/note_providers.dart';
import '../widgets/note_form_dialog.dart';

/// Halaman detail catatan untuk route `/note/:id`.
///
/// Data dibaca ulang dari repository lokal lewat [noteDetailProvider],
/// sehingga halaman ini tetap benar walau dibuka langsung tanpa melewati
/// daftar catatan.
class NoteDetailPage extends ConsumerWidget {
  const NoteDetailPage({required this.noteId, super.key});

  final int noteId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final note = ref.watch(noteDetailProvider(noteId));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Detail Catatan'),
        actions: [
          note.maybeWhen(
            data: (value) => value == null
                ? const SizedBox.shrink()
                : IconButton(
                    tooltip: 'Ubah',
                    icon: const Icon(Icons.edit_outlined),
                    onPressed: () => _edit(context, ref, value),
                  ),
            orElse: () => const SizedBox.shrink(),
          ),
          note.maybeWhen(
            data: (value) => value == null
                ? const SizedBox.shrink()
                : IconButton(
                    tooltip: 'Hapus',
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () => _delete(context, ref, value),
                  ),
            orElse: () => const SizedBox.shrink(),
          ),
        ],
      ),
      body: note.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              friendlyErrorMessage(error),
              textAlign: TextAlign.center,
            ),
          ),
        ),
        data: (value) {
          if (value == null) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text('Catatan tidak ditemukan atau sudah dihapus.'),
              ),
            );
          }

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                value.title,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 8),
              Text('Diperbarui: ${formatDateTime(value.updatedAt)}'),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerLeft,
                child: Chip(
                  avatar: Icon(
                    value.dirty ? Icons.cloud_off : Icons.cloud_done,
                    size: 18,
                  ),
                  label: Text(
                    value.dirty ? 'Belum tersinkron' : 'Sudah tersinkron',
                  ),
                ),
              ),
              const Divider(height: 32),
              Text(
                value.body.isEmpty ? '(tanpa isi)' : value.body,
                style: Theme.of(context).textTheme.bodyLarge,
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _edit(
    BuildContext context,
    WidgetRef ref,
    Note note,
  ) async {
    final draft = await NoteFormDialog.show(context, note: note);
    if (draft == null) return;

    await ref.read(notesProvider.notifier).updateNote(
          note.copyWith(title: draft.title, body: draft.body),
        );
    ref.invalidate(noteDetailProvider(note.id!));
  }

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    Note note,
  ) async {
    final id = note.id;
    if (id == null) return;

    final navigator = Navigator.of(context);
    await ref.read(notesProvider.notifier).deleteNote(id);
    if (!context.mounted) return;
    navigator.pop();
  }
}
