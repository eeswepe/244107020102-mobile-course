import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:campus_notify/core/failures.dart';
import 'package:campus_notify/di/providers.dart';
import 'package:campus_notify/features/assistant/domain/entities/chat_message.dart';
import 'package:campus_notify/features/assistant/domain/repositories/assistant_repository.dart';
import 'package:campus_notify/features/assistant/presentation/pages/assistant_page.dart';

class FakeAssistantRepository implements AssistantRepository {
  FakeAssistantRepository({
    this.answer = 'Jadwal ujian tersedia di menu Pengumuman.',
    this.failure,
    this.hasKey = true,
  });

  final String answer;
  Failure? failure;
  bool hasKey;
  String? savedKey;

  @override
  Stream<({String delta, Failure? failure})> ask({
    required String systemPrompt,
    required String question,
    List<ChatMessage> history = const [],
  }) async* {
    if (failure != null) {
      yield (delta: '', failure: failure);
      return;
    }
    for (final word in answer.split(' ')) {
      yield (delta: '$word ', failure: null);
    }
  }

  @override
  Future<bool> hasApiKey() async => hasKey;

  @override
  Future<void> saveApiKey(String apiKey) async {
    savedKey = apiKey;
    hasKey = true;
  }

  @override
  Future<void> clearApiKey() async {
    hasKey = false;
  }
}

Widget _app(FakeAssistantRepository repository) {
  return ProviderScope(
    overrides: [assistantRepositoryProvider.overrideWith((ref) => repository)],
    child: const MaterialApp(home: AssistantPage()),
  );
}

void main() {
  testWidgets('empty state menampilkan saran, privasi, dan status key', (
    tester,
  ) async {
    await tester.pumpWidget(_app(FakeAssistantRepository()));
    await tester.pumpAndSettle();

    expect(find.text('Tanya Asisten Kampus'), findsOneWidget);
    expect(find.text('Contoh pertanyaan'), findsOneWidget);
    expect(find.text('Kapan jadwal ujian semester ganjil?'), findsOneWidget);
    expect(find.textContaining('Jangan kirim NIM'), findsOneWidget);
  });

  testWidgets('mengirim pertanyaan menampilkan bubble user dan jawaban', (
    tester,
  ) async {
    await tester.pumpWidget(_app(FakeAssistantRepository()));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).first, 'Kapan ujian?');
    await tester.tap(find.byTooltip('Kirim'));
    await tester.pumpAndSettle();

    expect(find.text('Kapan ujian?'), findsOneWidget);
    expect(
      find.text('Jadwal ujian tersedia di menu Pengumuman. '),
      findsOneWidget,
    );
  });

  testWidgets('mengetuk saran langsung mengirim pertanyaan', (tester) async {
    await tester.pumpWidget(_app(FakeAssistantRepository()));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Beasiswa apa yang sedang dibuka?'));
    await tester.pumpAndSettle();

    expect(find.text('Beasiswa apa yang sedang dibuka?'), findsOneWidget);
    expect(find.textContaining('Jadwal ujian tersedia'), findsOneWidget);
  });

  testWidgets('API key belum diatur menampilkan hint dan tombol Atur', (
    tester,
  ) async {
    await tester.pumpWidget(_app(FakeAssistantRepository(hasKey: false)));
    await tester.pumpAndSettle();

    expect(find.text('API key AI belum diatur'), findsOneWidget);
    expect(find.widgetWithText(TextButton, 'Atur'), findsOneWidget);
  });

  testWidgets('kegagalan AI menampilkan fallback dan tombol coba lagi', (
    tester,
  ) async {
    final repo = FakeAssistantRepository(
      failure: const NetworkFailure('Layanan AI sedang sibuk.'),
    );
    await tester.pumpWidget(_app(repo));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).first, 'Halo');
    await tester.tap(find.byTooltip('Kirim'));
    await tester.pumpAndSettle();

    expect(find.text('Layanan AI sedang sibuk.'), findsOneWidget);
    expect(find.text('Coba lagi'), findsOneWidget);
    expect(find.text('Atur API key'), findsNothing);
  });

  testWidgets('kegagalan API key menawarkan pengaturan key', (tester) async {
    final repo = FakeAssistantRepository(
      failure: const AuthFailure('API key AI belum diatur.'),
    );
    await tester.pumpWidget(_app(repo));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).first, 'Halo');
    await tester.tap(find.byTooltip('Kirim'));
    await tester.pumpAndSettle();

    expect(find.text('Atur API key'), findsOneWidget);
  });

  testWidgets('dialog API key menyimpan key lewat repository', (tester) async {
    final repo = FakeAssistantRepository(hasKey: false);
    await tester.pumpWidget(_app(repo));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Atur API key'));
    await tester.pumpAndSettle();

    final dialogField = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.byType(TextField),
    );
    await tester.enterText(dialogField, 'demo-key-123');
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();

    expect(repo.savedKey, 'demo-key-123');
    expect(find.text('API key AI belum diatur'), findsNothing);
  });
}
