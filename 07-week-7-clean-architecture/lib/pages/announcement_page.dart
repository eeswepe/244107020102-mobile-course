import 'package:flutter/material.dart';

/// Halaman tujuan deep link dari notifikasi (`/pengumuman/:id`).
class AnnouncementPage extends StatelessWidget {
  const AnnouncementPage({required this.id, super.key});

  final String id;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Pengumuman')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Jadwal kuliah berubah',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 8),
          Chip(
            avatar: const Icon(Icons.tag, size: 18),
            label: Text('ID pengumuman: $id'),
          ),
          const Divider(height: 32),
          const Text(
            'Kelas Mobile pindah ke Ruang A2 jam 13.00.\n\n'
            'Halaman ini dibuka dari deep link pada payload notifikasi, '
            'bukan dari navigasi manual.',
          ),
        ],
      ),
    );
  }
}
