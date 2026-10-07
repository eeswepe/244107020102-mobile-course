import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../domain/entities/session.dart';
import '../../domain/repositories/session_repository.dart';
import '../models/session_model.dart';

/// Implementasi [SessionRepository] di atas secure storage.
///
/// Token disimpan di Keystore/Keychain, **bukan** di SharedPreferences:
/// refresh token berumur panjang, sehingga kalau bocor penyerang bisa terus
/// menukar access token baru tanpa kata sandi.
class SecureSessionRepository implements SessionRepository {
  SecureSessionRepository({FlutterSecureStorage? storage})
      : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  @override
  Future<Session?> read() async {
    final access = await _storage.read(key: SessionModel.accessKey);
    final refresh = await _storage.read(key: SessionModel.refreshKey);
    return SessionModel.tryFromMap({
      SessionModel.accessKey: access,
      SessionModel.refreshKey: refresh,
    });
  }

  @override
  Future<void> save(Session session) async {
    await _storage.write(key: SessionModel.accessKey, value: session.access);
    await _storage.write(
      key: SessionModel.refreshKey,
      value: session.refresh,
    );
  }

  @override
  Future<void> clear() => _storage.deleteAll();
}
