/// Validasi kredensial, dipakai bersama oleh form dan mock server.
///
/// Sebelum refactor aturan ini ditulis langsung di dalam `build()` widget
/// (`login_page.dart:89` dan `:106`) dan **diduplikasi** di
/// `AuthRepository.login`. Sekarang keduanya memanggil fungsi murni di sini,
/// sehingga aturan hanya hidup di satu tempat dan bisa diuji tanpa widget.
library;

/// Panjang minimum kata sandi yang diterima.
const kMinPasswordLength = 6;

bool isValidEmail(String value) => value.contains('@');

bool isValidPassword(String value) => value.length >= kMinPasswordLength;

/// Pesan kesalahan untuk form, atau `null` bila valid.
String? emailError(String? value) =>
    isValidEmail(value ?? '') ? null : 'Email tidak valid';

String? passwordError(String? value) => isValidPassword(value ?? '')
    ? null
    : 'Minimal $kMinPasswordLength karakter';
