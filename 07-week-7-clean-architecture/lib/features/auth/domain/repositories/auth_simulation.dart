/// Kontrol simulasi sisi server untuk keperluan demo dan pengujian manual.
///
/// Dipisah dari [AuthRepository] dengan sengaja. Bila `killRefreshToken`
/// ditaruh di kontrak produksi, setiap implementasi nyata (Firebase Auth,
/// backend kampus) terpaksa menyediakannya juga — pelanggaran **Liskov
/// Substitution** dan **Interface Segregation** yang persis diperingatkan
/// codelab: "pengganti harus bisa menggantikan aslinya tanpa merusak".
///
/// Codelab minggu 5 meminta simulasi offline yang **deterministik**, sehingga
/// tombol "matikan refresh token" tetap dibutuhkan sebagai bukti di
/// perangkat. Kontrak ini adalah batas yang jelas untuk keperluan itu.
abstract class AuthSimulation {
  /// Membuat [AuthRepository.refresh] selalu gagal, seolah server mencabut
  /// refresh token.
  void killRefreshToken();

  void restoreRefreshToken();
}
