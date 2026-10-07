import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'prefs.dart';

final prefsRepositoryProvider = Provider<PrefsRepository>(
  (ref) => PrefsRepository(),
);

class DarkModeNotifier extends AsyncNotifier<bool> {
  @override
  Future<bool> build() => ref.watch(prefsRepositoryProvider).getDarkMode();

  Future<void> toggle() async {
    final next = !(state.value ?? false);
    state = await AsyncValue.guard(() async {
      await ref.read(prefsRepositoryProvider).setDarkMode(next);
      return next;
    });
  }
}

final darkModeProvider = AsyncNotifierProvider<DarkModeNotifier, bool>(
  DarkModeNotifier.new,
  retry: (retryCount, error) => null,
);

class LastOpenedNotifier extends AsyncNotifier<DateTime?> {
  @override
  Future<DateTime?> build() async {
    final raw = await ref.watch(prefsRepositoryProvider).getLastOpened();
    return raw == null ? null : DateTime.tryParse(raw);
  }

  /// Menandai waktu buka sekarang lalu memperbarui state agar UI ikut berubah.
  Future<void> markNow() async {
    final repository = ref.read(prefsRepositoryProvider);
    state = await AsyncValue.guard(() async {
      await repository.markOpenedNow();
      final raw = await repository.getLastOpened();
      return raw == null ? null : DateTime.tryParse(raw);
    });
  }
}

final lastOpenedProvider = AsyncNotifierProvider<LastOpenedNotifier, DateTime?>(
  LastOpenedNotifier.new,
  retry: (retryCount, error) => null,
);
