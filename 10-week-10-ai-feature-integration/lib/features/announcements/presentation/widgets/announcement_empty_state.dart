import 'package:flutter/material.dart';

/// Tampilan saat hasil pencarian pengumuman kosong.
///
/// Dua kondisi berbeda dibedakan agar pesan tidak menyesatkan:
/// - pengguna sedang mencari tetapi tidak ada judul yang cocok;
/// - daftar dari server memang belum berisi pengumuman.
///
/// Pada kondisi pertama tombol "Hapus pencarian" tersedia supaya pengguna
/// tidak perlu menghapus teks satu per satu.
class AnnouncementEmptyState extends StatelessWidget {
  const AnnouncementEmptyState({
    required this.hasQuery,
    required this.query,
    this.onClear,
    super.key,
  });

  final bool hasQuery;

  /// Query yang sudah dirapikan (trim), dipakai untuk pesan.
  final String query;

  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              hasQuery ? Icons.search_off : Icons.inbox_outlined,
              size: 48,
              color: theme.colorScheme.outline,
            ),
            const SizedBox(height: 12),
            Text(
              hasQuery
                  ? 'Tidak ada pengumuman yang cocok dengan "$query".'
                  : 'Belum ada pengumuman.',
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 4),
            Text(
              hasQuery
                  ? 'Coba kata kunci lain atau periksa ejaan.'
                  : 'Pengumuman dari kampus akan tampil di sini.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall,
            ),
            if (hasQuery && onClear != null) ...[
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: onClear,
                icon: const Icon(Icons.clear),
                label: const Text('Hapus pencarian'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
