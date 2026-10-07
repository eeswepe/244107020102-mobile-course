import 'package:dio/dio.dart';

import 'auth_repository.dart';

/// Pemetaan error jaringan menjadi pesan yang aman ditampilkan ke pengguna.
///
/// UI tidak pernah menerima exception mentah: repository dan provider
/// memanggil [friendlyApiError] lebih dulu. Pesan sengaja tidak memuat token,
/// URL lengkap, maupun isi response agar tidak bocor ke log atau screenshot.
String friendlyApiError(Object error) {
  if (error is DioException) {
    switch (error.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.transformTimeout:
        return 'Koneksi lambat atau timeout. Periksa internet lalu coba lagi.';
      case DioExceptionType.connectionError:
        return 'Tidak dapat terhubung ke server kampus. Periksa internet Anda.';
      case DioExceptionType.badResponse:
        final status = error.response?.statusCode;
        if (status == 401) return 'Sesi Anda berakhir. Silakan masuk kembali.';
        if (status == 403) return 'Akses ditolak (403).';
        if (status == 404) return 'Data tidak ditemukan (404).';
        if (status != null && status >= 500) {
          return 'Server kampus bermasalah ($status). Coba lagi nanti.';
        }
        return 'Permintaan ditolak (${status ?? 'tanpa status'}).';
      case DioExceptionType.cancel:
        return 'Permintaan dibatalkan.';
      case DioExceptionType.badCertificate:
        return 'Sertifikat server tidak valid.';
      case DioExceptionType.unknown:
        return 'Terjadi gangguan jaringan. Coba lagi.';
    }
  }

  if (error is AuthException) return error.message;

  return 'Terjadi kesalahan tak terduga.';
}
