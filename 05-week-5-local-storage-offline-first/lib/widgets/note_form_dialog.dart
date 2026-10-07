import 'package:flutter/material.dart';

import '../data/local/note.dart';

/// Isi form catatan yang dikembalikan dialog ketika pengguna menekan Simpan.
class NoteDraft {
  const NoteDraft({required this.title, required this.body});

  final String title;
  final String body;
}

/// Dialog tambah/ubah catatan.
///
/// Controller teks dimiliki oleh State widget ini sehingga baru di-dispose
/// setelah route dialog benar-benar dilepas; jika controller di-dispose di
/// pemanggil, TextField yang masih ter-fokus akan memakainya setelah dispose.
class NoteFormDialog extends StatefulWidget {
  const NoteFormDialog({this.note, super.key});

  final Note? note;

  static Future<NoteDraft?> show(BuildContext context, {Note? note}) {
    return showDialog<NoteDraft>(
      context: context,
      builder: (_) => NoteFormDialog(note: note),
    );
  }

  @override
  State<NoteFormDialog> createState() => _NoteFormDialogState();
}

class _NoteFormDialogState extends State<NoteFormDialog> {
  late final TextEditingController _titleController;
  late final TextEditingController _bodyController;

  bool get _isEditing => widget.note != null;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.note?.title ?? '');
    _bodyController = TextEditingController(text: widget.note?.body ?? '');
  }

  @override
  void dispose() {
    _titleController.dispose();
    _bodyController.dispose();
    super.dispose();
  }

  void _submit() {
    final title = _titleController.text.trim();
    if (title.isEmpty) return;
    Navigator.of(context).pop(
      NoteDraft(title: title, body: _bodyController.text.trim()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(_isEditing ? 'Ubah catatan' : 'Catatan baru'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _titleController,
              autofocus: true,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(labelText: 'Judul'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _bodyController,
              minLines: 2,
              maxLines: 4,
              decoration: const InputDecoration(labelText: 'Isi'),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        FilledButton(onPressed: _submit, child: const Text('Simpan')),
      ],
    );
  }
}
