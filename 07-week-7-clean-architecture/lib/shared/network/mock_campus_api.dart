import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../../core/format.dart';

/// Server kampus tiruan di dalam aplikasi.
///
/// Dipakai agar alur 401 -> refresh -> retry bisa dibuktikan di perangkat
/// tanpa backend sungguhan. Adapter ini hanya hidup selama pengembangan; pada
/// aplikasi nyata ia diganti koneksi HTTPS ke API kampus.
///
/// [unauthorizedCount] sengaja disimpan di sini: hitungan itu milik "server",
/// dan lapisan data yang membacanya untuk diteruskan sebagai diagnostik.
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

    // Endpoint pengumuman. Hanya id '3' yang ada, supaya jalur 404 ->
    // NotFoundFailure benar-benar bisa diuji, bukan hanya 200.
    if (options.path.contains('/announcements/')) {
      final id = options.path.split('/').last;
      if (id != '3') {
        return _json(404, {'error': 'not_found', 'id': id});
      }
      return _json(200, {
        'id': '3',
        'title': 'Jadwal kuliah berubah',
        'body': 'Kelas Mobile pindah ke Ruang A2 jam 13.00.\n\n'
            'Halaman ini dibuka dari deep link pada payload notifikasi, '
            'bukan dari navigasi manual.',
        'published_at': '2026-09-27T08:00:00.000',
      });
    }

    return _json(200, {'ok': true});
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
