import 'package:campus_notify/features/auth/data/sources/token_store.dart';

import 'package:campus_notify/features/auth/domain/entities/auth_session.dart';

import 'fake_secure_storage.dart';

class FakeTokenStore extends TokenStore {
  FakeTokenStore() : super(storage: FakeSecureStorage());

  @override
  Future<AuthSession?> readSession() async {
    final a = access;
    final r = refresh;
    return a == null || r == null || a.isEmpty || r.isEmpty
        ? null
        : AuthSession(access: a, refresh: r);
  }

  @override
  Future<bool> replaceAccess({
    required int expectedGeneration,
    required String access,
    required String refresh,
  }) async {
    if (generation != expectedGeneration) return false;
    this.access = access;
    return true;
  }

  @override
  Future<bool> clearIfCurrent(int expectedGeneration) async {
    if (generation != expectedGeneration) return false;
    await clear();
    return true;
  }

  String? access;
  String? refresh;
  @override
  Future<String?> readAccess() async => access;
  @override
  Future<String?> readRefresh() async => refresh;
  @override
  Future<void> save({required String access, required String refresh}) async {
    this.access = access;
    this.refresh = refresh;
    await super.save(access: access, refresh: refresh);
  }

  @override
  Future<void> clear() async {
    access = null;
    refresh = null;
    await super.clear();
  }
}
