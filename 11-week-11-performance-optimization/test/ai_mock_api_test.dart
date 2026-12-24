import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:campus_notify/shared/network/mock_campus_api.dart';

Dio _dio() {
  final dio = Dio(BaseOptions(baseUrl: 'https://example-campus-api.test'));
  dio.httpClientAdapter = MockCampusApi();
  return dio;
}

void main() {
  group('Mock AI endpoint', () {
    test('mengembalikan jawaban untuk pertanyaan jadwal', () async {
      final response = await _dio().post<Map<String, dynamic>>(
        '/ai/chat',
        data: {
          'system_prompt': 'asisten kampus',
          'question': 'Kapan jadwal ujian?',
          'history': <Object>[],
        },
        options: Options(headers: {'X-Api-Key': 'demo-key'}),
      );

      expect(response.statusCode, 200);
      expect(response.data?['answer'], contains('Jadwal'));
    });

    test('menolak request tanpa API key', () async {
      await expectLater(
        _dio().post<Map<String, dynamic>>(
          '/ai/chat',
          data: {'question': 'Halo'},
        ),
        throwsA(
          isA<DioException>().having(
            (error) => error.response?.statusCode,
            'status',
            401,
          ),
        ),
      );
    });

    test('jawaban berbeda sesuai kata kunci pertanyaan', () async {
      Future<String> ask(String question) async {
        final response = await _dio().post<Map<String, dynamic>>(
          '/ai/chat',
          data: {'question': question},
          options: Options(headers: {'X-Api-Key': 'demo-key'}),
        );
        return response.data?['answer'] as String;
      }

      expect(await ask('Beasiswa apa?'), contains('Beasiswa'));
      expect(await ask('Cara bayar UKT?'), contains('UKT'));
      expect(await ask('Halo'), contains('Halo'));
    });
  });
}
