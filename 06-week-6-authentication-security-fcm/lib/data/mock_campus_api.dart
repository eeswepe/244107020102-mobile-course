import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';

/// Server kampus tiruan di dalam aplikasi.
///
/// Dipakai agar alur 401 -> refresh -> retry bisa dibuktikan di perangkat
/// tanpa backend sungguhan. Adapter ini hanya hidup selama pengembangan; pada
/// aplikasi nyata ia diganti koneksi HTTPS ke API kampus.
class MockCampusApi implements HttpClientAdapter {
  MockCampusApi();

  /// Access token yang dianggap sudah kedaluwarsa oleh "server".
  final Set<String> _expiredAccessTokens = <String>{};

  /// Jumlah request yang dijawab 401, dipakai sebagai bukti di layar bahwa
  /// interceptor benar-benar menabrak jalur refresh.
  int unauthorizedCount = 0;

  /// Permintaan terakhir yang diterima server, untuk ditampilkan di UI.
  String? lastRequestPath;

  void expireAccessToken(String? token) {
    if (token != null && token.isNotEmpty) {
      _expiredAccessTokens.add(token);
    }
  }

  void reset() {
    _expiredAccessTokens.clear();
    unauthorizedCount = 0;
    lastRequestPath = null;
  }

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    lastRequestPath = options.path;

    final authorization = options.headers['Authorization'] as String?;
    final access = authorization?.replaceFirst('Bearer ', '');

    if (access == null || _expiredAccessTokens.contains(access)) {
      unauthorizedCount++;
      return _json(
        401,
        {
          'error': 'unauthorized',
          'message': 'Access token kedaluwarsa.',
        },
      );
    }

    if (options.path.endsWith('/devices') && options.method == 'POST') {
      final body = await _readBody(requestStream);
      return _json(201, {
        'registered': true,
        'fcm_token_masked': body['fcm_token'] == null
            ? null
            : maskToken(body['fcm_token']! as String),
      });
    }

    if (options.path.endsWith('/profile')) {
      return _json(200, {
        'name': 'Mahasiswa JTI',
        'email': 'mahasiswa@polinema.ac.id',
        'nim': '244107020102',
      });
    }

    return _json(200, {'ok': true});
  }

  /// Token FCM selalu dipotong sebelum dikirim balik/ditampilkan.
  static String maskToken(String token) {
    if (token.length <= 8) return '****';
    return '${token.substring(0, 4)}…${token.substring(token.length - 4)}';
  }

  Future<Map<String, dynamic>> _readBody(Stream<Uint8List>? stream) async {
    if (stream == null) return const {};
    final bytes = <int>[];
    await for (final chunk in stream) {
      bytes.addAll(chunk);
    }
    if (bytes.isEmpty) return const {};
    final decoded = jsonDecode(utf8.decode(bytes));
    return decoded is Map<String, dynamic> ? decoded : const {};
  }

  ResponseBody _json(int statusCode, Map<String, Object?> body) {
    return ResponseBody.fromString(
      jsonEncode(body),
      statusCode,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}
