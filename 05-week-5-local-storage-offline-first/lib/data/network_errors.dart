import 'package:dio/dio.dart';
import 'package:sqflite/sqflite.dart' show DatabaseException;

/// Error buatan untuk mode offline yang dipicu toggle `forceOffline`.
class OfflineSimulationError implements Exception {
  const OfflineSimulationError();

  @override
  String toString() => 'Mode offline simulasi aktif.';
}

String friendlyErrorMessage(Object error) {
  if (error is OfflineSimulationError) {
    return 'Mode offline simulasi aktif: refresh jaringan dilewati, '
        'data yang tampil berasal dari cache lokal.';
  }

  if (error is DioException) {
    switch (error.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        return 'Koneksi lambat atau timeout. Periksa internet Anda lalu coba lagi.';
      case DioExceptionType.connectionError:
        return 'Tidak dapat terhubung ke server. Periksa internet Anda.';
      case DioExceptionType.badResponse:
        final statusCode = error.response?.statusCode;
        if (statusCode == 404) return 'Data tidak ditemukan (404).';
        if (statusCode == 401 || statusCode == 403) {
          return 'Akses ditolak ($statusCode).';
        }
        return 'Server bermasalah ($statusCode). Coba lagi nanti.';
      default:
        return 'Terjadi kesalahan jaringan. Coba lagi.';
    }
  }

  if (error is DatabaseException) {
    return 'Penyimpanan lokal bermasalah. Jalankan ulang aplikasi.';
  }

  return 'Terjadi kesalahan tak terduga: $error';
}
