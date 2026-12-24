# Laporan Performa — Sebelum vs Sesudah

## 1. Baseline metrics

Diambil dengan `flutter run --profile` di AVD Medium Phone (API 35,
`sdk_gphone64_x86_64`, software rendering SwiftShader). Data frame dibersihkan
sebelum skenario, lalu frame jank dipilih di DevTools Performance.

| Metrik | Baseline |
| --- | --- |
| Frame yang diperiksa | 570 |
| UI frame (total) | 2,9 ms |
| Build | 0,2 ms |
| Paint | 1,4 ms |
| Raster | 92,8 ms |
| Status frame | Raster Jank Detected |
| PSS profile (awal) | 120.513 KB |

Screenshot: `screenshots/before-profile.png`.

Penyebab utama jank pada baseline **bukan hanya kode aplikasi**: raster thread
emulator memakai SwiftShader, sehingga satu frame raster bisa 90 ms meski UI
thread di bawah 3 ms. Karena itu optimasi diarahkan ke kerja UI thread
(rebuild/layout/paint) dan jumlah pekerjaan yang diulang, bukan mengejar FPS
raster emulator.

## 2. Skenario pengukuran

Sama untuk before dan after:

1. Beranda → kartu **Tanya asisten kampus**.
2. Kirim dua pertanyaan lewat contoh pertanyaan (jawaban streaming).
3. Kembali ke beranda → **Daftar pengumuman**.
4. Scroll cepat dua kali.
5. Ketik `jadwal` pada kolom pencarian.
6. Pilih frame merah di chart dan baca detail Frame Analysis.

## 3. Optimasi yang diterapkan

| # | Optimasi | Alasan | Bukti implementasi |
| --- | --- | --- | --- |
| 1 | `select` per bagian chat | Satu `delta` hanya boleh mengubah daftar pesan, bukan seluruh halaman | 5 `select`, 0 `ref.watch(assistantChatProvider)` di halaman |
| 2 | Debounce pencarian 250 ms | Mengurangi filter/sort/rebuild per karakter | `Timer` di `_setKeyword`, dibatalkan saat dispose/clear |
| 3 | Cache daftar TTL 30 s | Daftar jarang berubah; hindari request berulang | `AnnouncementCache` + fallback stale + detail dari cache |
| 4 | `RepaintBoundary` | Isolasi raster bubble/kartu | 3 titik: bubble chat, kartu pengumuman |
| 5 | `const` widget + `maxWidth` sekali | Rebuild statis dan perhitungan per item berkurang | 3 entry beranda `const`; `maxWidth` di `_MessageList` |
| 6 | `addAutomaticKeepAlives: false` | Kartu pengumuman tidak perlu dipertahankan | `ListView.separated` daftar pengumuman |

## 4. Hasil setelah optimasi

Diukur dengan skenario yang sama pada build baru.

| Metrik | Baseline | Setelah | Perubahan |
| --- | --- | --- | --- |
| Frame diperiksa | 570 | 342 | — |
| UI frame (total) | 2,9 ms | 1,4 ms | −52% |
| Build | 0,2 ms | 0,1 ms | −50% |
| Paint | 1,4 ms | 0,1 ms | −93% |
| Raster | 92,8 ms | 65,8 ms | −29%, masih jank |
| Dart heap (setelah GC) | — | 13,2 MB | stabil |

Screenshot: `screenshots/after-profile.png`.

Catatan kejujuran pengukuran:

- Chart setelah optimasi menampilkan 16 FPS (average). Screenshot baseline
  tidak menampilkan label FPS, jadi perbandingan utama memakai UI/Build/Paint
  dan raster pada frame jank terpilih, bukan FPS rata-rata. **Raster tetap di
  atas 16 ms**; pada emulator software rendering ini tidak bisa dijadikan
  patokan perangkat nyata. Yang bisa diklaim adalah penurunan kerja UI thread
  dan jumlah pekerjaan berulang, bukan "aplikasi 60 FPS".
- Frame yang dibandingkan bukan frame identik (570 vs 342); keduanya dipilih
  karena berlabel jank pada skenario yang sama. Perbandingan UI phase tetap
  bermakna karena phase tersebut tidak bergantung pada raster emulator.
- Untuk benchmark yang adil, kedua build harus dijalankan di perangkat fisik
  yang sama dengan renderer hardware.

## 5. Memory profiling

Langkah:

1. Buka tab Memory DevTools, tekan **GC**.
2. Catat heap Dart dan ukuran kelas terbesar.
3. Navigasi daftar → detail → kembali sebanyak 5×.
4. Ulangi 5× lagi, lalu bandingkan.

Hasil:

| Titik ukur | TOTAL PSS | Catatan |
| --- | --- | --- |
| Setelah restart + GC | 135.897 KB | kondisi awal |
| Setelah 5× navigasi + GC | 140.369 KB | +4,5 MB |
| Setelah 10× navigasi | 150.133 KB | +9,8 MB dari titik awal |

Heap Dart setelah GC: **13,2 MB**, kelas terbesar hanya puluhan objek
(`ProviderProviderSubscription` 42 instance, 2,6 KB). Tidak ada penumpukan
objek aplikasi yang tumbuh linear dengan jumlah navigasi.

PSS native ikut naik karena cache renderer/Impeller dan buffer emulator, bukan
karena heap Dart. Kesimpulan yang aman: **tidak ditemukan kebocoran pada
controller/listener aplikasi** — semua `TextEditingController`,
`ScrollController`, dan subscription chat di-dispose; timer debounce juga
dibatalkan. PSS bukan bukti kebocoran tanpa heap snapshot diff di
perangkat fisik.

Screenshot: `screenshots/after-memory.png`.

## 6. Verifikasi otomatis

```
flutter analyze                             →  No issues found!
dart format --set-exit-if-changed lib test  →  0 changed
flutter test                                →  All tests passed! (60 test)
```

Test baru yang mengunci optimasi:

- `test/announcement_cache_test.dart` — cache TTL, detail dari cache, fallback
  stale, kegagalan tanpa cache.
- Seluruh test Minggu 10 tetap hijau (search, chat, auth, notifikasi, use case).

## 7. Trade-off dan batasan

| Keputusan | Biaya | Kenapa tetap diambil |
| --- | --- | --- |
| Debounce 250 ms | Hasil pencarian telat 250 ms | Daftar kecil; menghemat rebuild/filter per karakter |
| Cache TTL 30 s | Data bisa tertinggal maksimal 30 detik | Pengumuman bukan data real-time; fallback tetap aman |
| Pecah halaman chat menjadi 5 widget | Lebih banyak kode/widget | Isolasi rebuild terbukti; mudah dirawat karena tiap widget punya satu tanggung jawab |
| Tidak pagination | Daftar tetap memuat semua item | 6 item; pagination akan merusak semantik pencarian tanpa manfaat |
| Tidak optimasi gambar | — | Tidak ada gambar jaringan di aplikasi |

Optimasi prematur yang sengaja dihindari: mengganti seluruh list menjadi
`SliverList`, menambah `isolate` untuk filter 6 item, atau memakai
`AutomaticKeepAliveClientMixin` yang justru menahan memori.
