/// Pasangan token hasil login.
///
/// Entity murni: tanpa `toMap`/`fromMap`/`toJson`. Mapping ke bentuk
/// penyimpanan ada di `data/models/session_model.dart`, sehingga entity ini
/// bisa dipakai tanpa menyentuh secure storage maupun format serialisasi.
class Session {
  const Session({required this.access, required this.refresh});

  /// Berumur pendek, dikirim sebagai `Authorization: Bearer`.
  final String access;

  /// Berumur panjang, hanya dipakai untuk menukar access token baru.
  final String refresh;
}
