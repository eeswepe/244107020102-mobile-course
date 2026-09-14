import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'todo_provider.dart';

class StatsNotifier extends AsyncNotifier<List<String>> {
  @override
  Future<List<String>> build() async {
    final todos = ref.watch(todoListProvider);
    await Future<void>.delayed(const Duration(seconds: 2));
    final completed = todos.where((todo) => todo.done).length;
    final remaining = todos.length - completed;
    return [
      '${todos.length} tugas dibuat',
      '$completed tugas selesai',
      '$remaining tugas tersisa',
    ];
  }

  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(build);
  }
}

final statsProvider = AsyncNotifierProvider<StatsNotifier, List<String>>(
  StatsNotifier.new,
);
