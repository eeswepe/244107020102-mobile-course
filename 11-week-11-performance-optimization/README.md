# Week 11 — Optimasi Performa

Mengoptimalkan `campus_notify` (project Minggu 10) tanpa mengubah perilaku
fitur. Fokusnya tiga area yang benar-benar terukur di project ini: rebuild
widget saat streaming chat, pencarian yang mengetik cepat, dan request daftar
pengumuman yang berulang.

## Tujuan

1. Mengukur baseline dengan Flutter DevTools mode `--profile`.
2. Mengidentifikasi rebuild, request berulang, dan area repaint yang boros.
3. Menerapkan minimal tiga teknik optimasi dari codelab.
4. Membuktikan hasilnya dengan screenshot sebelum/sesudah dan test.
5. Mencatat trade-off, termasuk hal yang sengaja **tidak** dioptimalkan.

## Optimasi yang diterapkan

| # | Teknik | Lokasi | Dampak |
| --- | --- | --- | --- |
| 1 | `select` per bagian + hapus `watch` seluruh state | `assistant_page.dart` | Streaming satu kata hanya rebuild daftar pesan; AppBar, hint key, banner error, composer tidak ikut |
| 2 | Debounce 250 ms pada input pencarian | `announcements_page.dart` | 8 ketikan menghasilkan satu kali filter/sort/rebuild daftar, bukan delapan |
| 3 | Cache memori TTL 30 s + fallback data lama | `announcement_cache.dart`, `announcement_repository_impl.dart` | Buka ulang daftar dalam TTL tidak memanggil server; detail memakai item dari cache |
| 4 | `RepaintBoundary` + `addAutomaticKeepAlives: false` | bubble chat, kartu pengumuman | Rasterisasi bubble/kartu diisolasi; kartu stateless tidak di-keep-alive |
| 5 | Widget statis `const` + `maxWidth` dihitung sekali | beranda, daftar pesan | Entry beranda tidak rebuild saat profil berubah; perhitungan lebar tidak diulang per bubble |

Tidak ada perubahan pada kontrak domain, route, atau perilaku fitur.

## Hasil verifikasi

```
flutter analyze                             →  No issues found!
dart format --set-exit-if-changed lib test  →  0 changed
flutter test                                →  All tests passed! (60 test)
```

| Berkas test | Isi |
| --- | --- |
| `announcement_cache_test.dart` (baru) | Request kedua dalam TTL tidak memanggil server; detail dari cache; fallback saat jaringan gagal; error tanpa cache |
| 9 berkas Minggu 10 | Tetap hijau: search, announcements page, query reset, assistant, AI mock, format, sesi, use case |

## Profiling

Perangkat: AVD Medium Phone, API 35, x86_64, **mode profile** (bukan debug).
Skenario sama untuk before/after: beranda → Asisten AI (dua pertanyaan) →
kembali → daftar pengumuman → scroll cepat → cari `jadwal`.

| Metrik | Baseline | Setelah optimasi |
| --- | --- | --- |
| Frame yang diperiksa | 570 | 342 |
| UI frame (total) | 2,9 ms | 1,4 ms |
| Build | 0,2 ms | 0,1 ms |
| Paint | 1,4 ms | 0,1 ms |
| Raster | 92,8 ms (jank) | 65,8 ms (jank) |
| Dart heap | — | 13,2 MB |
| PSS awal (profile) | 120,5 MB | 135,9 MB |

Catatan penting: emulator memakai **SwiftShader (software rendering)**, sehingga
raster thread tetap jauh di atas budget 16 ms dan masih jank. Optimasi
mengurangi kerja UI thread (rebuild/layout/paint), bukan membuat raster emulator
menjadi 60 FPS. Angka ini bukan benchmark absolut; lihat
[docs/performance-report.md](docs/performance-report.md) untuk rincian dan
batasannya.

Screenshot:

| File | Isi |
| --- | --- |
| `screenshots/before-profile.png` | Flame chart baseline, frame 570, Raster Jank 92,8 ms |
| `screenshots/after-profile.png` | Flame chart setelah optimasi, frame 342, 16 FPS (average), UI 1,4 ms |
| `screenshots/after-memory.png` | Heap Dart 13,2 MB setelah GC di DevTools Memory |
| `screenshots/after-announcements-search.png` | UI daftar + pencarian `jadwal` tetap berfungsi (2 hasil) |

## Struktur folder (yang berubah dari Minggu 10)

```
lib/
├── features/announcements/
│   ├── data/datasources/announcement_cache.dart      # BARU cache TTL
│   ├── data/repositories/announcement_repository_impl.dart  # cache + fallback
│   └── presentation/pages/announcements_page.dart    # debounce, RepaintBoundary
├── features/assistant/presentation/pages/assistant_page.dart # select per slot
└── features/profile/presentation/pages/home_page.dart # entry const

test/announcement_cache_test.dart                     # BARU 4 test
docs/performance-findings.md                          # BARU
docs/performance-report.md                            # BARU
```

## Cara menjalankan

```bash
flutter pub get
flutter run
# profiling
flutter run --profile
flutter analyze
dart format --set-exit-if-changed lib test
flutter test
```

## Dokumentasi

- [Temuan profiling](docs/performance-findings.md)
- [Laporan performa before/after](docs/performance-report.md)
- [Refleksi](docs/refleksi.md)
