import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Satu-satunya pintu keluar-masuk token.
///
/// Token disimpan di secure storage (Keystore/Keychain), **bukan** di
/// SharedPreferences: refresh token berumur panjang, sehingga kalau bocor
/// penyerang bisa terus menukar access token baru tanpa kata sandi.
class TokenStore {
  TokenStore({FlutterSecureStorage? storage})
      : _storage = storage ?? const FlutterSecureStorage();

  static const _accessKey = 'access_token';
  static const _refreshKey = 'refresh_token';

  final FlutterSecureStorage _storage;

  Future<void> save({required String access, required String refresh}) async {
    await _storage.write(key: _accessKey, value: access);
    await _storage.write(key: _refreshKey, value: refresh);
  }

  Future<String?> readAccess() => _storage.read(key: _accessKey);
  Future<String?> readRefresh() => _storage.read(key: _refreshKey);

  Future<void> clear() => _storage.deleteAll();

  /// Cuplikan token untuk log/dokumentasi.
  ///
  /// Token utuh tidak pernah dicetak ke log agar tidak ikut terbawa ke
  /// logcat, crash report, atau screenshot.
  static String mask(String? token) {
    if (token == null || token.isEmpty) return '(kosong)';
    if (token.length <= 8) return '****';
    return '${token.substring(0, 4)}…${token.substring(token.length - 4)}'
        ' (${token.length} karakter)';
  }
}
