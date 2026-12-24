import '../../../../core/failures.dart';
import '../entities/chat_message.dart';
import '../repositories/assistant_repository.dart';

/// System prompt yang dikirim ke penyedia AI.
///
/// Aturannya sengaja pendek dan eksplisit: bahasa Indonesia, maksimal tiga
/// kalimat, tidak meminta data pribadi, dan mengarahkan hal resmi ke kanal
/// kampus. Prompt ini hidup di domain karena merupakan aturan produk, bukan
/// detail transport.
const assistantSystemPrompt =
    'Kamu asisten kampus Campus Notify. '
    'Jawab dalam Bahasa Indonesia dengan maksimal 3 kalimat. '
    'Jangan meminta NIM, password, token, atau data pribadi pengguna. '
    'Untuk keputusan resmi (nilai, UKT, sanksi), arahkan pengguna ke bagian '
    'akademik atau keuangan kampus.';

/// Batas panjang pertanyaan agar biaya per request tetap terkendali.
const assistantMaxQuestionLength = 500;

/// Jumlah pesan lama yang ikut dikirim sebagai konteks.
///
/// Percakapan panjang tidak dikirim seluruhnya: biaya dan risiko bocornya
/// data meningkat seiring panjang riwayat.
const assistantMaxHistory = 6;

/// Use case: validasi pertanyaan sebelum menyentuh jaringan.
///
/// Satu aturan bisnis yang tidak dimiliki repository:
/// - pertanyaan kosong atau hanya spasi tidak menghasilkan request;
/// - pertanyaan melebihi [assistantMaxQuestionLength] ditolak lebih awal;
/// - hanya [assistantMaxHistory] pesan terakhir yang dikirim sebagai konteks.
class AskAssistant {
  const AskAssistant(this._repository);

  final AssistantRepository _repository;

  Stream<({String delta, Failure? failure})> call(
    String question, {
    List<ChatMessage> history = const [],
  }) {
    final trimmed = question.trim();
    if (trimmed.isEmpty) {
      return Stream.value((
        delta: '',
        failure: const ValidationFailure('Pertanyaan tidak boleh kosong.'),
      ));
    }
    if (trimmed.length > assistantMaxQuestionLength) {
      return Stream.value((
        delta: '',
        failure: const ValidationFailure(
          'Pertanyaan terlalu panjang. Maksimal '
          '$assistantMaxQuestionLength karakter.',
        ),
      ));
    }

    final recent = history.length <= assistantMaxHistory
        ? history
        : history.sublist(history.length - assistantMaxHistory);

    return _repository.ask(
      systemPrompt: assistantSystemPrompt,
      question: trimmed,
      history: recent,
    );
  }
}
