import '../repositories/session_repository.dart';

/// Operasi bisnis: akhiri sesi.
///
/// [onCleared] dipakai composition root untuk mereset alat bantu pengembangan
/// (penghitung 401 pada server tiruan) tanpa domain perlu tahu bahwa alat itu
/// ada — domain tidak boleh mengimpor `shared/network`.
class Logout {
  const Logout(this._sessions, {this.onCleared});

  final SessionRepository _sessions;
  final void Function()? onCleared;

  Future<void> call() async {
    await _sessions.clear();
    onCleared?.call();
  }
}
