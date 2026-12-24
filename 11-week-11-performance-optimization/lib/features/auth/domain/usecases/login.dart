import '../../../../core/failures.dart';
import '../entities/session.dart';
import '../repositories/auth_repository.dart';
import '../repositories/session_repository.dart';

/// Operasi bisnis: masuk, lalu simpan sesinya.
///
/// Use case ini **bukan** pass-through: ia menggabungkan dua repository
/// ([AuthRepository] dan [SessionRepository]) dan memutuskan bahwa login baru
/// dianggap berhasil hanya bila sesinya benar-benar tersimpan. Repository
/// tunggal tidak bisa menyatakan aturan itu.
class Login {
  const Login(this._auth, this._sessions);

  final AuthRepository _auth;
  final SessionRepository _sessions;

  Future<({Session? session, Failure? failure})> call({
    required String email,
    required String password,
  }) async {
    final result = await _auth.login(email: email, password: password);
    final session = result.session;
    if (session == null) {
      return (session: null, failure: result.failure);
    }

    try {
      await _sessions.save(session);
    } on Object catch (error) {
      // Kredensial benar tetapi sesi gagal disimpan: jangan bilang berhasil.
      return (
        session: null,
        failure: LocalFailure('Gagal menyimpan sesi: $error'),
      );
    }

    return (session: session, failure: null);
  }
}
