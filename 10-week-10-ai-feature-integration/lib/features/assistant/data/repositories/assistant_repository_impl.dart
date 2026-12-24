import 'package:dio/dio.dart';

import '../../../../core/failures.dart';
import '../../../../shared/network/failure_mapper.dart';
import '../../domain/entities/chat_message.dart';
import '../../domain/repositories/assistant_repository.dart';
import 'ai_key_store.dart';

/// Implementasi [AssistantRepository] di atas endpoint `/ai/chat`.
///
/// Pada mode demo endpoint dilayani [MockCampusApi] di dalam proses. Di
/// produksi, [dio] tinggal diarahkan ke penyedia LLM dan API key dibaca dari
/// secure storage — kontrak domain tidak berubah.
class AssistantRepositoryImpl implements AssistantRepository {
  const AssistantRepositoryImpl(this._dio, this._keys);

  final Dio _dio;
  final AiKeyStore _keys;

  @override
  Stream<({String delta, Failure? failure})> ask({
    required String systemPrompt,
    required String question,
    List<ChatMessage> history = const [],
  }) async* {
    final apiKey = await _keys.read();
    if (apiKey == null) {
      yield (
        delta: '',
        failure: const AuthFailure(
          'API key AI belum diatur. Buka pengaturan asisten untuk '
          'menyimpannya di secure storage.',
        ),
      );
      return;
    }

    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/ai/chat',
        data: {
          'system_prompt': systemPrompt,
          'question': question,
          'history': [
            for (final message in history)
              {'role': message.role.name, 'text': message.text},
          ],
        },
        options: Options(headers: {'X-Api-Key': apiKey}),
      );

      final answer = response.data?['answer'];
      if (answer is! String || answer.trim().isEmpty) {
        yield (
          delta: '',
          failure: const UnknownFailure('Asisten tidak mengembalikan jawaban.'),
        );
        return;
      }

      // Mode demo: pecah jawaban per kata agar UI bisa menampilkan efek
      // streaming. Penyedia nyata dapat mengirim SSE/stream di lapisan ini
      // tanpa mengubah use case maupun widget.
      final words = answer.trim().split(' ');
      for (var i = 0; i < words.length; i++) {
        yield (delta: i == 0 ? words[i] : ' ${words[i]}', failure: null);
        await Future<void>.delayed(const Duration(milliseconds: 30));
      }
    } on DioException catch (error) {
      // 401 dari endpoint AI berarti API key salah, bukan sesi kampus habis.
      if (error.response?.statusCode == 401) {
        yield (
          delta: '',
          failure: const AuthFailure(
            'API key AI ditolak. Periksa key lalu simpan ulang.',
          ),
        );
        return;
      }
      yield (delta: '', failure: mapToFailure(error));
    } on Object catch (error) {
      yield (delta: '', failure: mapToFailure(error));
    }
  }

  @override
  Future<bool> hasApiKey() async => await _keys.read() != null;

  @override
  Future<void> saveApiKey(String apiKey) async {
    final trimmed = apiKey.trim();
    if (trimmed.isEmpty) {
      throw const ValidationFailure('API key tidak boleh kosong.');
    }
    await _keys.write(trimmed);
  }

  @override
  Future<void> clearApiKey() => _keys.clear();
}
