import 'package:flutter/material.dart';

import '../data/formatters.dart';
import '../data/local/note.dart';

/// Baris catatan yang dipakai halaman daftar.
///
/// Badge "belum tersinkron" hanya muncul ketika `dirty == true`, sehingga
/// antrean sinkronisasi terlihat langsung dari daftar.
class NoteTile extends StatelessWidget {
  const NoteTile({required this.note, this.onTap, super.key});

  final Note note;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return ListTile(
      onTap: onTap,
      leading: CircleAvatar(
        backgroundColor: note.dirty ? colorScheme.errorContainer : null,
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
      subtitle: Text(formatDateTime(note.updatedAt)),
      trailing: note.dirty
          ? Chip(
              label: const Text('belum tersinkron'),
              labelStyle: TextStyle(color: colorScheme.onErrorContainer),
              backgroundColor: colorScheme.errorContainer,
              visualDensity: VisualDensity.compact,
              side: BorderSide.none,
            )
          : const Icon(Icons.chevron_right),
    );
  }
}
