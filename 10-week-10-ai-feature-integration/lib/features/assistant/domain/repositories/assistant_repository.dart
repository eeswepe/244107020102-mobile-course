import '../../../../core/failures.dart';
import '../entities/chat_message.dart';

/// Kontrak asisten AI yang dibutuhkan domain.
///
/// Repository mengurus transport (HTTP, API key, pemetaan error). Domain hanya
/// melihat potongan jawaban dan [Failure] yang aman ditampilkan.
///
/// Jawaban dikirim sebagai stream agar UI bisa menampilkan teks bertahap,
/// meskipun penyedia AI mengembalikan satu response utuh (mode demo memecah
/// jawaban per kata; mode produksi dapat memakai SSE).
abstract class AssistantRepository {
  Stream<({String delta, Failure? failure})> ask({
    required String systemPrompt,
    required String question,
    List<ChatMessage> history = const [],
  });

  Future<bool> hasApiKey();

  Future<void> saveApiKey(String apiKey);

  Future<void> clearApiKey();
}
