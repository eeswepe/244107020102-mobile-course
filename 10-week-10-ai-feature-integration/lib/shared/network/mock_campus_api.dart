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

  /// Data pengumuman tiruan. Judulnya sengaja bervariasi kapitalisasi dan
  /// tanggal supaya pencarian case-insensitive serta urutan bisa dibuktikan.
  static const _seedAnnouncements = <Map<String, Object>>[
    {
      'id': '1',
      'title': 'Libur nasional Hari Raya',
      'body':
          'Kegiatan akademik diliburkan pada hari tersebut. '
          'Kegiatan praktikum menyusul jadwal pengganti dari dosen pengampu.',
      'published_at': '2026-08-17T07:00:00.000',
    },
    {
      'id': '2',
      'title': 'Pendaftaran KRS Semester Ganjil',
      'body':
          'Pendaftaran KRS dibuka melalui portal akademik sampai akhir '
          'bulan. Pastikan seluruh mata kuliah prasyarat sudah ditempuh.',
      'published_at': '2026-08-25T09:00:00.000',
    },
    {
      'id': '3',
      'title': 'Jadwal kuliah berubah',
      'body':
          'Kelas Mobile pindah ke Ruang A2 jam 13.00.\n\n'
          'Halaman ini dibuka dari deep link pada payload notifikasi, '
          'bukan dari navigasi manual.',
      'published_at': '2026-09-27T08:00:00.000',
    },
    {
      'id': '4',
      'title': 'Beasiswa berprestasi dibuka',
      'body':
          'Mahasiswa semester 3 ke atas dengan IPK minimal 3.25 dapat '
          'mendaftar. Berkas diunggah ke bagian kemahasiswaan.',
      'published_at': '2026-10-18T10:00:00.000',
    },
    {
      'id': '5',
      'title': 'Jadwal ujian tengah semester',
      'body':
          'Ujian tengah semester dilaksanakan mulai pekan depan sesuai '
          'jadwal masing-masing kelas.',
      'published_at': '2026-10-05T08:30:00.000',
    },
    {
      'id': '6',
      'title': 'Praktikum jaringan pindah lab',
      'body':
          'Praktikum jaringan komputer dipindah ke Lab Jaringan lantai 3 '
          'karena Lab D sedang direnovasi.',
      'published_at': '2026-09-15T11:00:00.000',
    },
  ];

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

    // Endpoint AI memakai API key sendiri, bukan access token kampus. Karena
    // itu ia ditangani sebelum pengecekan Authorization.
    if (options.path == '/ai/chat' && options.method == 'POST') {
      final apiKey = _header(options, 'x-api-key');
      if (apiKey == null || apiKey.trim().isEmpty) {
        return _json(401, {
          'error': 'missing_api_key',
          'message': 'API key AI tidak dikirim.',
        });
      }
      final body = await _readBody(requestStream);
      final question = (body['question'] as String? ?? '').trim();
      await Future<void>.delayed(const Duration(milliseconds: 400));
      return _json(200, {
        'answer': _answerFor(question),
        'model': 'mock-campus-llm',
      });
    }

    final authorization = options.headers['Authorization'] as String?;
    final access = authorization?.replaceFirst('Bearer ', '');

    if (access == null || _expiredAccessTokens.contains(access)) {
      unauthorizedCount++;
      return _json(401, {
        'error': 'unauthorized',
        'message': 'Access token kedaluwarsa.',
      });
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

    // Daftar pengumuman untuk fitur pencarian. Endpoint ini sengaja
    // mengembalikan data mentah tanpa filter: aturan pencarian dan urutan
    // ada di domain, sehingga bisa diuji tanpa server.
    if (options.path == '/announcements') {
      return _json(200, _seedAnnouncements);
    }

    // Endpoint pengumuman. Hanya id '3' yang ada, supaya jalur 404 ->
    // NotFoundFailure benar-benar bisa diuji, bukan hanya 200.
    if (options.path.contains('/announcements/')) {
      final id = options.path.split('/').last;
      final match = _seedAnnouncements
          .where((item) => item['id'] == id)
          .firstOrNull;
      if (match == null) {
        return _json(404, {'error': 'not_found', 'id': id});
      }
      return _json(200, match);
    }

    return _json(200, {'ok': true});
  }

  /// Jawaban deterministik untuk mode demo, supaya screenshot dan test tidak
  /// bergantung pada layanan AI eksternal maupun kuota.
  String _answerFor(String question) {
    final q = question.toLowerCase();
    if (q.contains('jadwal')) {
      return 'Jadwal kuliah dan ujian ada di menu Pengumuman. Untuk perubahan '
          'terbaru, cek pengumuman "Jadwal kuliah berubah" dan "Jadwal ujian '
          'tengah semester".';
    }
    if (q.contains('beasiswa')) {
      return 'Beasiswa berprestasi dibuka untuk mahasiswa semester 3 ke atas '
          'dengan IPK minimal 3.25. Berkas diunggah ke bagian kemahasiswaan '
          'sebelum batas yang diumumkan.';
    }
    if (q.contains('ukt') || q.contains('pembayaran')) {
      return 'Pembayaran UKT dilakukan melalui portal akademik. Simpan bukti '
          'pembayaran dan hubungi bagian keuangan bila status belum berubah '
          'dalam 1x24 jam.';
    }
    if (q.contains('halo') || q.contains('hai')) {
      return 'Halo! Saya asisten kampus Campus Notify. Saya bisa membantu '
          'informasi jadwal, beasiswa, UKT, dan pengumuman kampus.';
    }
    return 'Saya belum punya informasi spesifik untuk itu. Coba tanyakan '
        'tentang jadwal, beasiswa, UKT, atau pengumuman kampus.';
  }

  /// Header Dio tidak selalu mempertahankan kapitalisasi, jadi pencarian
  /// dilakukan case-insensitive.
  String? _header(RequestOptions options, String name) {
    for (final entry in options.headers.entries) {
      if (entry.key.toLowerCase() == name && entry.value != null) {
        return entry.value.toString();
      }
    }
    return null;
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

  ResponseBody _json(int statusCode, Object? body) {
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
