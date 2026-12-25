import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../domain/entities/auth_session.dart';

class TokenStore {
  TokenStore({FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;
  static const _sessionKey = 'campus_session_v2';

  Future<void> _pending = Future<void>.value();
  int _generation = 0;
  int get generation => _generation;

  Future<T> _serialize<T>(Future<T> Function() action) {
    final result = _pending.then((_) => action());
    _pending = result.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return result;
  }

  Future<void> _deleteLegacy() async {
    // Sesi demo sebelum v2 bisa memuat alamat email. Minta login ulang.
    await _storage.delete(key: 'access_token');
    await _storage.delete(key: 'refresh_token');
  }

  Future<AuthSession?> readSession() => _serialize(() async {
    final value = await _storage.read(key: _sessionKey);
    if (value == null) {
      await _deleteLegacy();
      return null;
    }
    final decoded = jsonDecode(value);
    if (decoded case [final String access, final String refresh]
        when access.isNotEmpty && refresh.isNotEmpty) {
      return AuthSession(access: access, refresh: refresh);
    }
    return null;
  });

  Future<String?> readAccess() async => (await readSession())?.access;
  Future<String?> readRefresh() async => (await readSession())?.refresh;

  Future<void> _write(String access, String refresh) =>
      _storage.write(key: _sessionKey, value: jsonEncode([access, refresh]));

  Future<void> save({required String access, required String refresh}) =>
      _serialize(() async {
        _generation++;
        await _deleteLegacy();
        await _write(access, refresh);
      });

  Future<bool> replaceAccess({
    required int expectedGeneration,
    required String access,
    required String refresh,
  }) => _serialize(() async {
    if (_generation != expectedGeneration) return false;
    await _write(access, refresh);
    return true;
  });

  Future<void> _clear() async {
    _generation++;
    await _storage.delete(key: _sessionKey);
    await _deleteLegacy();
  }

  Future<void> clear() => _serialize(_clear);

  Future<bool> clearIfCurrent(int expectedGeneration) => _serialize(() async {
    if (_generation != expectedGeneration) return false;
    await _clear();
    return true;
  });
}
