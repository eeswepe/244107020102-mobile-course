import '../../../../core/failures.dart';
import '../../domain/entities/session.dart';
import '../../domain/repositories/auth_repository.dart';
import '../../domain/repositories/auth_simulation.dart';
import '../datasources/mock_auth_api.dart';

/// Implementasi [AuthRepository] di atas [MockAuthApi].
///
/// Sebelum refactor, kontrak dan implementasi menyatu dalam satu kelas
/// `AuthRepository`, sehingga use case tidak punya abstraksi untuk diuji.
///
/// Kelas ini juga mengimplementasikan [AuthSimulation] agar tombol demo
/// "matikan refresh token" tetap bekerja — kontrak terpisah supaya
/// implementasi produksi tidak dipaksa menyediakannya.
class AuthRepositoryImpl implements AuthRepository, AuthSimulation {
  AuthRepositoryImpl({MockAuthApi? api}) : _api = api ?? MockAuthApi();

  final MockAuthApi _api;

  @override
  Future<({Session? session, Failure? failure})> login({
    required String email,
    required String password,
  }) async {
    try {
      final tokens = await _api.login(email: email, password: password);
      return (
        session: Session(access: tokens.access, refresh: tokens.refresh),
        failure: null,
      );
    } on MockAuthException catch (e) {
      // Kredensial salah adalah kegagalan autentikasi, bukan gangguan teknis.
      return (session: null, failure: AuthFailure(e.message));
    } on Object catch (e) {
      return (session: null, failure: UnknownFailure('Login gagal: $e'));
    }
  }

  @override
  Future<({String? access, Failure? failure})> refresh(
    String refreshToken,
  ) async {
    try {
      final renewed = await _api.refresh(refreshToken);
      if (renewed == null) {
        return (
          access: null,
          failure: const AuthFailure('Refresh token sudah kedaluwarsa.'),
        );
      }
      return (access: renewed, failure: null);
    } on Object catch (e) {
      return (access: null, failure: UnknownFailure('Refresh gagal: $e'));
    }
  }

  @override
  void killRefreshToken() => _api.killRefreshToken();

  @override
  void restoreRefreshToken() => _api.restoreRefreshToken();
}
