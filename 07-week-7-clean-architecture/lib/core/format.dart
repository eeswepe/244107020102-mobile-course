import 'routes.dart';

/// Fungsi pemformatan murni.
///
/// Semua fungsi di sini bebas efek samping dan bebas `BuildContext`, sehingga
/// bisa diuji tanpa widget test. Sebelum refactor, logika ini tersebar di
/// dalam `build()` widget dan tidak bisa diuji terpisah.

/// Memotong token agar aman ditampilkan atau dicatat di log.
///
/// Sebelum refactor ada **dua** implementasi berbeda: `TokenStore.mask`
/// memakai 4 karakter awal, `PushService.maskToken` memakai 6. Sekarang
/// keduanya memakai fungsi ini.
String maskToken(String? token, {int prefix = 4}) {
  if (token == null || token.isEmpty) return '(kosong)';
  if (token.length <= 8) return '****';
  final head = token.substring(0, prefix);
  final tail = token.substring(token.length - 4);
  return '$head…$tail (${token.length} karakter)';
}

const _namaBulan = <String>[
  'Januari',
  'Februari',
  'Maret',
  'April',
  'Mei',
  'Juni',
  'Juli',
  'Agustus',
  'September',
  'Oktober',
  'November',
  'Desember',
];

/// Format tanggal Indonesia tanpa menambah dependensi `intl`.
///
/// `intl` akan menarik data locale ke bundle dan menambah waktu build; untuk
/// satu format tanggal tetap, tabel nama bulan sudah cukup.
String formatTanggal(DateTime waktu) {
  final lokal = waktu.toLocal();
  return '${lokal.day} ${_namaBulan[lokal.month - 1]} ${lokal.year}';
}

/// Mengubah `data` payload FCM menjadi rute aplikasi yang valid.
///
/// Fungsi murni tanpa dependensi Firebase agar bisa diunit-test, dan tetap
/// aman terhadap payload kosong, tanpa slash di depan, maupun rute asing.
///
/// Payload FCM berasal dari luar aplikasi, jadi dianggap **tidak tepercaya**:
/// hanya rute yang dikenal yang diizinkan, sisanya jatuh ke halaman utama.
String routeFromMessage(Map<String, dynamic> data) {
  final raw = data['route'];
  if (raw is! String || raw.trim().isEmpty) return AppRoutes.home;

  final trimmed = raw.trim();
  final normalized = trimmed.startsWith('/') ? trimmed : '/$trimmed';

  const allowedPrefixes = [AppRoutes.home, '/pengumuman', AppRoutes.login];
  final allowed = allowedPrefixes.any(
    (prefix) => normalized == prefix || normalized.startsWith('$prefix/'),
  );
  return allowed ? normalized : AppRoutes.home;
}
