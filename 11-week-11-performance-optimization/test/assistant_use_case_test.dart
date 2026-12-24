import 'package:flutter_test/flutter_test.dart';

import 'package:campus_notify/core/failures.dart';
import 'package:campus_notify/features/assistant/domain/entities/chat_message.dart';
import 'package:campus_notify/features/assistant/domain/repositories/assistant_repository.dart';
import 'package:campus_notify/features/assistant/domain/usecases/ask_assistant.dart';

class FakeAssistantRepository implements AssistantRepository {
  FakeAssistantRepository({this.answer = 'Jawaban contoh.'});

  final String answer;
  int askCount = 0;
  String? lastSystemPrompt;
  String? lastQuestion;
  List<ChatMessage> lastHistory = const [];

  @override
  Stream<({String delta, Failure? failure})> ask({
    required String systemPrompt,
    required String question,
    List<ChatMessage> history = const [],
  }) async* {
    askCount++;
    lastSystemPrompt = systemPrompt;
    lastQuestion = question;
    lastHistory = history;
    yield (delta: answer, failure: null);
  }

  @override
  Future<bool> hasApiKey() async => true;

  @override
  Future<void> saveApiKey(String apiKey) async {}

  @override
  Future<void> clearApiKey() async {}
}

ChatMessage _message(String text, int minute) => ChatMessage(
  role: ChatRole.user,
  text: text,
  createdAt: DateTime(2026, 10, 26, 9, minute),
);

void main() {
  group('AskAssistant', () {
    test(
      'mengirim pertanyaan yang sudah dirapikan dan system prompt',
      () async {
        final repo = FakeAssistantRepository();
        final result = await AskAssistant(
          repo,
        ).call('  jadwal ujian?  ').toList();

        expect(result, hasLength(1));
        expect(result.single.delta, 'Jawaban contoh.');
        expect(repo.askCount, 1);
        expect(repo.lastQuestion, 'jadwal ujian?');
        expect(repo.lastSystemPrompt, contains('Bahasa Indonesia'));
        expect(repo.lastSystemPrompt, contains('data pribadi'));
      },
    );

    test('pertanyaan kosong tidak memanggil repository', () async {
      final repo = FakeAssistantRepository();
      final result = await AskAssistant(repo).call('   ').toList();

      expect(result.single.failure, isA<ValidationFailure>());
      expect(repo.askCount, 0);
    });

    test('pertanyaan terlalu panjang ditolak sebelum jaringan', () async {
      final repo = FakeAssistantRepository();
      final tooLong = 'a' * (assistantMaxQuestionLength + 1);

      final result = await AskAssistant(repo).call(tooLong).toList();

      expect(result.single.failure, isA<ValidationFailure>());
      expect(repo.askCount, 0);
    });

    test('hanya membawa pesan terakhir sebagai konteks', () async {
      final repo = FakeAssistantRepository();
      final history = [for (var i = 0; i < 8; i++) _message('pesan $i', i)];

      await AskAssistant(repo).call('lanjut', history: history).toList();

      expect(repo.lastHistory, hasLength(assistantMaxHistory));
      expect(repo.lastHistory.first.text, 'pesan 2');
      expect(repo.lastHistory.last.text, 'pesan 7');
    });
  });
}
