import '../repositories/session_repository.dart';

/// Operasi bisnis: pulihkan status login saat aplikasi dibuka.
///
/// Aturannya: pengguna dianggap masuk **hanya bila sesi lengkap tersimpan**.
/// Aturan ini harus berlaku untuk implementasi penyimpanan apa pun, jadi ia
/// tinggal di use case, bukan di widget maupun di repository konkret.
class RestoreSession {
  const RestoreSession(this._sessions);

  final SessionRepository _sessions;

  Future<bool> call() async => (await _sessions.read()) != null;
}
