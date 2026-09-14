import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../providers/todo_provider.dart';
import '../widgets/todo_tile.dart';

class TodoPage extends ConsumerWidget {
  const TodoPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final todos = ref.watch(todoListProvider);
    final remaining = ref.watch(remainingTodoProvider);
    return Scaffold(
      backgroundColor: const Color(0xfff5f6fa),
      appBar: AppBar(
        backgroundColor: const Color(0xff283593),
        foregroundColor: Colors.white,
        title: const Text(
          'Daftar ToDo',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 100),
        children: [
          const Text(
            'Ruang kerja kamu',
            style: TextStyle(
              color: Color(0xff283593),
              fontSize: 14,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            remaining == 0
                ? 'Semua tugas selesai.'
                : '$remaining tugas perlu perhatian.',
            style: const TextStyle(fontSize: 25, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 20),
          _ProgressCard(total: todos.length, remaining: remaining),
          const SizedBox(height: 24),
          if (todos.isEmpty)
            const _EmptyState()
          else
            ...todos.asMap().entries.map(
              (entry) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: TodoTile(
                  todo: entry.value,
                  onToggle: () =>
                      ref.read(todoListProvider.notifier).toggle(entry.key),
                  onDelete: () =>
                      ref.read(todoListProvider.notifier).remove(entry.key),
                ),
              ),
            ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        tooltip: 'Tambah tugas',
        onPressed: () => _showAddDialog(context, ref),
        child: const Icon(Icons.add),
      ),
      bottomNavigationBar: _NavigationBar(currentIndex: 0),
    );
  }

  Future<void> _showAddDialog(BuildContext context, WidgetRef ref) async {
    var title = '';
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Tugas baru'),
        content: TextField(
          autofocus: true,
          onChanged: (value) => title = value,
          decoration: const InputDecoration(labelText: 'Nama tugas'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () {
              final trimmedTitle = title.trim();
              if (trimmedTitle.isNotEmpty) {
                ref.read(todoListProvider.notifier).add(trimmedTitle);
              }
              Navigator.pop(context);
            },
            child: const Text('Tambah'),
          ),
        ],
      ),
    );
  }
}

class _ProgressCard extends StatelessWidget {
  const _ProgressCard({required this.total, required this.remaining});

  final int total;
  final int remaining;

  @override
  Widget build(BuildContext context) {
    final completed = total - remaining;
    final progress = total == 0 ? 0.0 : completed / total;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xff3949ab), Color(0xff5c6bc0)],
        ),
        borderRadius: BorderRadius.circular(22),
        boxShadow: const [
          BoxShadow(
            color: Color(0x263949ab),
            blurRadius: 16,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Progress hari ini',
                style: TextStyle(color: Colors.white70),
              ),
              Text(
                '$completed/$total selesai',
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 9,
              backgroundColor: Colors.white24,
              valueColor: const AlwaysStoppedAnimation<Color>(
                Color(0xffffd166),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            total == 0
                ? 'Tambahkan tugas pertamamu.'
                : 'Sedikit demi sedikit, selesai.',
            style: const TextStyle(color: Colors.white),
          ),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xffe2e5ee)),
      ),
      child: const Column(
        children: [
          Icon(Icons.wb_sunny_outlined, size: 42, color: Color(0xffffb300)),
          SizedBox(height: 14),
          Text(
            'Belum ada tugas',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          SizedBox(height: 6),
          Text(
            'Tekan tombol + untuk mulai menyusun pekerjaanmu.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.black54),
          ),
        ],
      ),
    );
  }
}

class _NavigationBar extends StatelessWidget {
  const _NavigationBar({required this.currentIndex});

  final int currentIndex;

  @override
  Widget build(BuildContext context) {
    return NavigationBar(
      selectedIndex: currentIndex,
      onDestinationSelected: (index) => context.go(index == 0 ? '/' : '/stats'),
      destinations: const [
        NavigationDestination(icon: Icon(Icons.checklist), label: 'ToDo'),
        NavigationDestination(icon: Icon(Icons.bar_chart), label: 'Statistik'),
      ],
    );
  }
}
