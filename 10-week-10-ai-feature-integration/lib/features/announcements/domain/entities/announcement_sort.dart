/// Pilihan urutan daftar pengumuman.
///
/// Sebelum fitur pencarian ada, urutan daftar ditentukan oleh server. Sekarang
/// urutan adalah aturan tampilan yang bisa diuji, jadi ia dinyatakan di domain
/// sebagai enum murni — bukan string lepas di dalam widget.
enum AnnouncementSort {
  /// Tanggal terbit terbaru lebih dulu (bawaan).
  newest,

  /// Tanggal terbit terlama lebih dulu.
  oldest,

  /// Judul A–Z, tidak membedakan huruf besar/kecil.
  titleAsc,
}
