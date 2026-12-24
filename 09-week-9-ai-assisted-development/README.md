# Week 9 — AI-Assisted Development / Vibe Coding

Menambah satu fitur kecil ke `campus_notify` (project Minggu 7): **pencarian
judul pengumuman** dengan empty state, filter, dan pengurutan. Alurnya
mengikuti siklus codelab: prompt → generate → verify → test → refactor →
explain, dengan setiap keputusan terima/tolak dicatat di `docs/ai-log.md`.

Project ini **bukan** project baru. Semua fitur Minggu 7 (auth, refresh token,
pengumuman deep link, notifikasi FCM) tetap utuh; yang bertambah hanya satu
fitur di fitur `announcements`.

## Tujuan

1. Menulis prompt dan konteks yang efektif untuk fitur Flutter kecil.
2. Mengenali halusinasi AI (method fiktif, API package kadaluarsa, logika
   yakin tapi salah) dan membuktikannya dengan grep/test.
3. Memindahkan aturan pencarian dari widget ke use case domain yang murni.
4. Menguji hasil generate dengan `flutter analyze`, `dart format`, dan
   `flutter test`.
5. Mendokumentasikan prompt, output awal, keputusan, dan bukti uji di
   `docs/ai-log.md`.

## Fitur yang ditambahkan

| Isi | Detail |
| --- | --- |
| Halaman daftar | Route `/pengumuman`, dibuka dari kartu "Daftar pengumuman" di beranda |
| Pencarian judul | Case-insensitive, spasi tepi dibuang, hanya mencocokkan **judul** (bukan isi) |
| Filter | Query kosong berarti tampilkan semua |
| Pengurutan | `Terbaru` (bawaan), `Terlama`, `Judul A–Z` lewat `SegmentedButton` |
| Empty state | Pesan berbeda untuk "tidak ada yang cocok" dan "daftar memang kosong"; tombol **Hapus pencarian** / **Reset** |
| Detail | Ketuk kartu → `/pengumuman/:id` (memakai ulang halaman deep link Minggu 7) |
| Data | Endpoint tiruan `GET /announcements` berisi 6 pengumuman di `MockCampusApi` |

Aturan pencarian dan pengurutan hidup di **satu** tempat:
`features/announcements/domain/usecases/search_announcements.dart`. Widget
hanya mengirim query/urutan ke notifier dan menampilkan hasil.

## Struktur folder (yang berubah dari Minggu 7)

```
lib/
├── core/routes.dart                         # + AppRoutes.announcements
├── app.dart                                 # + GoRoute '/pengumuman' (daftar)
├── di/providers.dart                        # + searchAnnouncementsProvider
├── features/announcements/
│   ├── domain/
│   │   ├── entities/announcement_sort.dart          # BARU enum urutan
│   │   ├── usecases/search_announcements.dart       # BARU aturan search/sort
│   │   └── repositories/announcement_repository.dart # + fetchAll()
│   ├── data/repositories/announcement_repository_impl.dart # + fetchAll()
│   └── presentation/
│       ├── pages/announcements_page.dart            # BARU daftar + search
│       ├── widgets/announcement_empty_state.dart    # BARU empty state
│       └── providers/announcement_providers.dart    # + list, query, filtered
├── features/profile/presentation/pages/home_page.dart # + kartu daftar
└── shared/network/mock_campus_api.dart              # + endpoint & seed

test/
├── search_announcements_test.dart     # BARU 12 test domain (murni)
├── announcements_page_test.dart       # BARU 7 widget test (termasuk empty state)
└── announcement_query_test.dart       # BARU reset query saat sesi berganti
```

Layer lain (`auth`, `notifications`, `profile`, `shared/network/api_client.dart`)
tidak diubah.

## Stack teknologi

Sama dengan Minggu 7, tanpa dependensi baru:

| Lapisan | Pilihan |
| --- | --- |
| Bahasa / SDK | Dart `^3.11.3`, Flutter 3.41.5 |
| State & DI | `flutter_riverpod ^3.3.2` (`Notifier`, `AsyncNotifier`, `FutureProvider`) |
| Routing | `go_router ^17.5.0` |
| HTTP | `dio ^5.11.1` + server tiruan `MockCampusApi` |
| Test | `flutter_test` (tanpa mockito) |

Tidak ada package pencarian tambahan (`fuzzy`, `intl`, dsb). Untuk pencarian
judul, `String.toLowerCase().contains()` sudah cukup dan bisa diuji.

## Cara menjalankan

```bash
flutter pub get
flutter run
```

Login dengan email `mahasiswa@polinema.ac.id` dan kata sandi minimal 6
karakter (mis. `rahasia123`). Dari beranda, gulir ke bawah lalu buka kartu
**Daftar pengumuman**.

```bash
flutter analyze
dart format --set-exit-if-changed lib test
flutter test
```

## Hasil yang dicapai

### Verifikasi mesin

```
flutter analyze                             →  No issues found!
dart format --set-exit-if-changed lib test  →  Formatted 52 files (0 changed)
flutter test                                →  All tests passed! (42 test)
```

| Berkas test | Isi |
| --- | --- |
| `test/search_announcements_test.dart` | 12 test murni: query kosong, spasi saja, case-insensitive, trim, tidak cocok, hanya judul, sumber tidak berubah, tiga urutan, pemecah seri `id`, urutan pada hasil search |
| `test/announcements_page_test.dart` | 7 widget test: daftar awal, filter saat mengetik, empty state + tombol hapus, hapus pencarian, ganti urutan `Terlama`, tidak overflow di lebar 360dp, empty state "belum ada pengumuman" |
| `test/announcement_query_test.dart` | Query & urutan direset saat `sessionRevisionProvider` naik (logout/login/sesi kedaluwarsa) |
| 3 berkas Minggu 7 | Tetap hijau: `core_format_test`, `session_refresh_test`, `use_case_test` |

Test domain pencarian berjalan tanpa `TestWidgetsFlutterBinding`, tanpa
database, dan tanpa jaringan — konsekuensi domain yang bebas framework.

### Bukti dependency rule

```
# 1. Domain steril dari framework & package
grep -rnE "import 'package:(flutter|dio|sqflite|firebase|go_router|flutter_secure_storage)" \
  lib/features/*/domain lib/core
→ 0 baris

# 2. Tidak ada logika filter di widget (halaman & widget announcements)
grep -rnE "\.contains\(|toLowerCase|\.sort\(" \
  lib/features/announcements/presentation/pages \
  lib/features/announcements/presentation/widgets
→ 0 baris

# 3. Mapping hanya di data/models
grep -rnE "fromJson|toJson|fromMap|toMap" \
  lib/features/*/presentation lib/features/*/domain lib/core | grep -v "///"
→ 0 baris

# 4. Tidak ada instansiasi repository konkret di presentation/domain
grep -rnE "RepositoryImpl\(|MockCampusApi\(" \
  lib/features/*/presentation lib/features/*/domain
→ 0 baris
```

### Uji manual di emulator Android

Perangkat: AVD Medium Phone, API 35, `sdk_gphone64_x86_64`, 1080×2400. Alur:
login → beranda → kartu "Daftar pengumuman" → daftar → ketik query → kosongkan
→ ganti urutan → buka detail.

| # | Uji | Hasil | Screenshot |
| --- | --- | --- | --- |
| 1 | Beranda menampilkan kartu "Daftar pengumuman" | kartu muncul di bawah `PushCard` | `01-home-with-announcements-card.png` |
| 2 | Query kosong | 6 pengumuman, urutan terbaru lebih dulu | `02-announcements-list.png` |
| 3 | Query cocok `jadwal` | 2 pengumuman: "Jadwal ujian tengah semester", "Jadwal kuliah berubah"; label `2 pengumuman cocok dengan "jadwal"` | `03-search-match-jadwal.png` |
| 4 | Query tak cocok `ZZZ tak ada` | empty state `Tidak ada pengumuman yang cocok dengan "ZZZ tak ada".` + tombol **Hapus pencarian** | `04-search-no-match.png` |
| 5 | Urutan `Judul A–Z` | Beasiswa → Jadwal kuliah → Jadwal ujian → Libur → Pendaftaran → Praktikum | `05-sort-title-az.png` |
| 6 | Ketuk kartu dari daftar | detail `/pengumuman/3` tampil (ID 3, tanggal, isi) — regresi jalur Minggu 7 | `06-detail-from-list.png` |

Tombol **Hapus pencarian** / **Reset** mengembalikan daftar penuh dan
mengosongkan kolom teks (diperiksa lewat `uiautomator dump` setelah tap).

Pemeriksaan visual screenshot menemukan dua hal yang lalu diperbaiki:

- Chip `ID pengumuman` di halaman detail tadinya berada di tengah sementara
  judul, tanggal, dan isi rata kiri. Sekarang dibungkus `Align(centerLeft)`
  dan jaraknya dirapikan (`screenshots/06-detail-from-list.png`).
- Segmen urutan yang aktif tadinya hanya dibedakan warna latar. Sekarang
  `SegmentedButton` menampilkan ikon centang bawaan, dan ada widget test
  tambahan pada lebar 360dp untuk memastikan tiga segmen tetap muat.

Catatan: tombol panjang "Kedaluwarsakan access token (401 → refresh → retry)"
di beranda membungkus dua baris dengan kata `retry)` sendirian. Itu berasal
dari halaman Minggu 7 dan tidak diubah karena di luar fitur minggu ini.

### Sebelum / sesudah (ukuran kode)

| | Minggu 7 | Minggu 9 |
| --- | --- | --- |
| Berkas `lib/` | 42 | 46 |
| Baris `lib/` | 2277 | 2799 |
| Berkas test | 3 | 6 |
| Baris test | 453 | 751 |
| Test lulus | 22 | 42 |

Kenaikan `lib/` ~23% untuk satu fitur kecil. Rinciannya: 4 berkas baru
(≈360 baris, 230 di antaranya halaman UI), sisanya modifikasi kontrak
repository, provider, seed data, dan kartu beranda.

## Tiga halusinasi yang ditemukan dan dibuktikan

| Halusinasi | Bukti | Keputusan |
| --- | --- | --- |
| `announcementRepository.searchFuzzy(query)` | `grep -rn searchFuzzy lib test` → 0; kontrak hanya punya `fetchById` dan `fetchAll` | **Ditolak**, ganti `fetchAll()` + use case domain |
| `context.goNamed('announcements')` | `grep -n "name:" lib/app.dart` → 0; rute tidak pernah didaftarkan dengan nama | **Ditolak**, pakai `context.push(AppRoutes.announcements)` |
| Filter `title.contains(query)` case-sensitive | Test `search_announcements_test.dart` kelompok "huruf besar/kecil diabaikan" merah untuk `JADWAL` | **Diperbaiki** dengan `toLowerCase()` di use case |

Detail lengkap, prompt mentah, output awal, dan tabel terima/tolak ada di
[docs/ai-log.md](docs/ai-log.md).

## Dokumentasi

- [AI Log — prompt 5 slot, output awal, verifikasi 6 langkah, keputusan terima/tolak](docs/ai-log.md)
- [Refleksi](docs/refleksi.md)
