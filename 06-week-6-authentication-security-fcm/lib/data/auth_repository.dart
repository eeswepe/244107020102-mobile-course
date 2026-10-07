/// Pasangan token hasil login.
///
/// - [access] berumur pendek dan dikirim sebagai `Authorization: Bearer`.
/// - [refresh] berumur panjang dan hanya dipakai untuk menukar access baru.
class AuthSession {
  const AuthSession({required this.access, required this.refresh});

  final String access;
  final String refresh;
}

/// Mock auth provider dengan JWT simulasi.
///
/// Sengaja dibuat tanpa backend agar codelab berjalan offline. Titik ganti ke
/// Firebase Auth ada di [login]: pola repository dan token refresh-nya identik,
/// sehingga migrasi hanya mengganti sumber token.
class AuthRepository {
  bool _refreshAlive = true;

  /// Mensimulasikan refresh token yang ikut kedaluwarsa/dicabut server.
  /// Setelah ini, [refresh] selalu gagal sehingga sesi harus dibersihkan.
  void killRefreshToken() => _refreshAlive = false;

  void restoreRefreshToken() => _refreshAlive = true;

  bool get isRefreshAlive => _refreshAlive;

  Future<AuthSession> login({
    required String email,
    required String password,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 500));

    if (!email.contains('@') || password.length < 6) {
      throw const AuthException('Email atau kata sandi tidak valid.');
    }

    // GANTI titik ini dengan FirebaseAuth.instance.signInWithEmailAndPassword
    // atau GoogleSignIn saat backend Firebase sudah siap.
    //
    // Simulasi JWT: header.payload.signature. Jangan parse manual di produksi,
    // verifikasi identitas tetap dilakukan di server.
    _refreshAlive = true;
    return AuthSession(
      access: 'mock-access-for-$email',
      refresh: 'mock-refresh-for-$email',
    );
  }

  Future<String> refresh(String refreshToken) async {
    await Future<void>.delayed(const Duration(milliseconds: 300));

    if (refreshToken.isEmpty) {
      throw const AuthException('Refresh token hilang.');
    }
    if (!_refreshAlive) {
      throw const AuthException('Refresh token sudah kedaluwarsa.');
    }
    return 'mock-access-renewed-${DateTime.now().millisecondsSinceEpoch}';
  }
}

class AuthException implements Exception {
  const AuthException(this.message);

  final String message;

  @override
  String toString() => message;
}
