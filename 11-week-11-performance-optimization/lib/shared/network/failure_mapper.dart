import 'package:dio/dio.dart';

import '../../core/failures.dart';

/// Memetakan error lapisan data menjadi [Failure] yang aman ditampilkan.
///
/// Sebelum refactor fungsi ini bernama `friendlyApiError` dan tinggal di
/// `lib/data/api_errors.dart`, tetapi **diimpor langsung oleh `lib/pages`** —
/// presentation menembus batas ke data. Sekarang presentation hanya menerima
/// [Failure] dari domain, dan pemetaan Dio tetap tersembunyi di lapisan ini.
Failure mapToFailure(Object error) {
  // Failure yang sudah dipetakan diteruskan apa adanya.
  if (error is Failure) return error;

  if (error is DioException) {
    switch (error.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.transformTimeout:
        return const NetworkFailure(
          'Koneksi lambat atau timeout. Periksa internet lalu coba lagi.',
        );
      case DioExceptionType.connectionError:
        return const NetworkFailure(
          'Tidak dapat terhubung ke server kampus. Periksa internet Anda.',
        );
      case DioExceptionType.badResponse:
        final status = error.response?.statusCode;
        if (status == 401) {
          return const AuthFailure(
            'Sesi Anda berakhir. Silakan masuk kembali.',
          );
        }
        if (status == 403) return const AuthFailure('Akses ditolak (403).');
        if (status == 404) {
          return const NotFoundFailure('Data tidak ditemukan (404).');
        }
        if (status != null && status >= 500) {
          return NetworkFailure(
            'Server kampus bermasalah ($status). '
            'Coba lagi nanti.',
          );
        }
        return UnknownFailure(
          'Permintaan ditolak (${status ?? 'tanpa status'}).',
        );
      case DioExceptionType.cancel:
        return const NetworkFailure('Permintaan dibatalkan.');
      case DioExceptionType.badCertificate:
        return const NetworkFailure('Sertifikat server tidak valid.');
      case DioExceptionType.unknown:
        return const NetworkFailure('Terjadi gangguan jaringan. Coba lagi.');
    }
  }

  return const UnknownFailure();
}
