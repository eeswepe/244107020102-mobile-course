import '../../../../core/validators.dart';

/// Mock auth provider dengan JWT simulasi.
///
/// Sengaja dibuat tanpa backend agar codelab berjalan offline. Titik ganti ke
/// Firebase Auth ada di [login]: pola repository dan token refresh-nya
/// identik, sehingga migrasi hanya mengganti sumber token.
///
/// Kelas ini hidup di `data` karena ia adalah **implementasi** penyedia
/// identitas, bukan kontrak yang dibutuhkan domain.
class MockAuthApi {
  bool _refreshAlive = true;

  void killRefreshToken() => _refreshAlive = false;

  void restoreRefreshToken() => _refreshAlive = true;

  Future<({String access, String refresh})> login({
    required String email,
    required String password,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 500));

    if (!isValidEmail(email) || !isValidPassword(password)) {
      throw const MockAuthException('Email atau kata sandi tidak valid.');
    }

    // GANTI titik ini dengan FirebaseAuth.instance.signInWithEmailAndPassword
    // atau GoogleSignIn saat backend Firebase sudah siap.
    //
    // Simulasi JWT: header.payload.signature. Jangan parse manual di produksi,
    // verifikasi identitas tetap dilakukan di server.
    _refreshAlive = true;
    return (
      access: 'mock-access-for-$email',
      refresh: 'mock-refresh-for-$email',
    );
  }

  /// Mengembalikan access token baru, atau `null` bila refresh tidak berlaku.
  ///
  /// Sengaja mengembalikan `null` alih-alih melempar exception: "refresh
  /// sudah tidak berlaku" adalah hasil normal, bukan kondisi luar biasa.
  Future<String?> refresh(String refreshToken) async {
    await Future<void>.delayed(const Duration(milliseconds: 300));

    if (refreshToken.isEmpty || !_refreshAlive) return null;
    return 'mock-access-renewed-${DateTime.now().millisecondsSinceEpoch}';
  }
}

class MockAuthException implements Exception {
  const MockAuthException(this.message);

  final String message;

  @override
  String toString() => message;
}
