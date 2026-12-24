import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Penyimpanan API key AI di secure storage perangkat.
///
/// Key tidak pernah ditulis ke kode sumber, `SharedPreferences`, log, atau
/// URL request. Satu-satunya tempat key dibaca adalah repository AI.
class AiKeyStore {
  const AiKeyStore(this._storage);

  final FlutterSecureStorage _storage;

  static const _storageKey = 'ai_api_key';

  Future<String?> read() async {
    final value = await _storage.read(key: _storageKey);
    final trimmed = value?.trim();
    return trimmed == null || trimmed.isEmpty ? null : trimmed;
  }

  Future<void> write(String apiKey) =>
      _storage.write(key: _storageKey, value: apiKey);

  Future<void> clear() => _storage.delete(key: _storageKey);
}
