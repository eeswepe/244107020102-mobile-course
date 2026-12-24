# AI Log — Pencarian Judul Pengumuman

Dokumen ini mencatat prompt, output awal, langkah verifikasi, dan keputusan
terima/tolak untuk fitur pencarian pengumuman di `campus_notify`.

## 1. Prompt 5 slot

```
Peran: senior Flutter developer
Konteks: campus_notify, feature-first Clean Architecture
  (presentation -> domain <- data), flutter_riverpod ^3.3.2,
  go_router ^17.5.0, Dio + MockCampusApi. Fitur announcements saat ini hanya punya:
  - AnnouncementRepository.fetchById(id) -> ({Announcement?, Failure?})
  - GetAnnouncement (usecase) untuk deep link /pengumuman/:id
  - AnnouncementsPage belum ada; daftar pengumuman belum ada endpoint.
Tugas: tambah fitur pencarian judul pengumuman + empty state + urutan
  (terbaru, terlama, judul A-Z) di halaman daftar /pengumuman.
Batas: jangan ubah arsitektur, jangan panggil Dio/repository dari widget,
  jangan tambah package baru, maks 80 baris logika non-UI.
Output: kode + 3 test case + cara uji manual.
```

Konteks kode yang ditempel (bagian relevan, bukan seluruh repo):

```dart
abstract class AnnouncementRepository {
  Future<({Announcement? announcement, Failure? failure})> fetchById(String id);
}
```

```dart
class Announcement {
  final String id;
  final String title;
  final String body;
  final DateTime publishedAt;
}
```

Dari `pubspec.yaml`: `flutter_riverpod: ^3.3.2`, `go_router: ^17.5.0`,
`dio: ^5.11.1`. Tidak ada token/secret yang ditempel.

## 2. Output awal yang diusulkan

Ringkasan (kode lengkap diparafraskan karena yang penting temuannya):

1. Menambah `fetchAll()` di `AnnouncementRepository` dengan tipe
   `Future<({List<Announcement>? announcements, Failure? failure})>`.
2. Menambah `AnnouncementSort` enum (`newest`, `oldest`, `titleAsc`).
3. Menambah use case `SearchAnnouncements.call(source, {query, sort})`.
4. Menambah `announcementsProvider`, `announcementQueryProvider`
   (`Notifier<AnnouncementQuery>`), dan `filteredAnnouncementsProvider`.
5. Menambah `AnnouncementsPage` dengan `TextField`, `SegmentedButton`, dan
   `AnnouncementEmptyState`.
6. Menambah endpoint `GET /announcements` di `MockCampusApi` berisi 6 judul.
7. **Ikut mengusulkan** `announcementRepository.searchFuzzy(query)` dan
   `context.goNamed('announcements')`.
8. **Ikut mengusulkan** filter ditulis langsung di `build()`:
   `source.where((a) => a.title.contains(query))`.

Satu berkas output awal (`announcements_page.dart`) sempat ~140 baris dan
diminta turun di bawah 80 baris logika non-UI; hasil akhirnya 230 baris
termasuk widget privat dan komentar, dengan logika filter **nol baris** di
halaman (semua di use case).

## 3. Verifikasi 6 langkah

| Langkah | Yang dilakukan | Hasil |
| --- | --- | --- |
| 1. Baca tiap baris | Periksa `fetchAll`, provider, widget | Tandai `searchFuzzy` dan `goNamed` belum dikenal |
| 2. Cek import | `grep` import `package:` di `domain/` dan `core/` | 0 baris — domain bebas Flutter/Dio/go_router |
| 3. Cek API | Cocokkan dengan kode nyata di repo | `searchFuzzy` tidak ada; `name:` di `app.dart` 0 baris; `AnnouncementSort` enum dipakai benar |
| 4. `flutter analyze` | Jalankan analisis | Awalnya 2 issue (`unused_import`, `unnecessary_underscores`) → diperbaiki → `No issues found!` |
| 5. Test | 12 test domain + 7 widget + 1 query reset | Semua hijau; test case-sensitive awal merah, memaksa perbaikan `toLowerCase()` |
| 6. Uji manual | Emulator Android API 35 | Query kosong, cocok, tidak cocok, urutan, detail — lihat README |

## 4. Tiga halusinasi yang ditemukan

### a. Method fiktif — `searchFuzzy`

- Usulan: repository mendapat method `searchFuzzy(String query)`.
- Bukti: `grep -rn "searchFuzzy" lib test` → 0 baris; kontrak nyata hanya
  punya `fetchById`, setelah ditambah hanya `fetchAll()`.
- Keputusan: **ditolak**. Pencarian adalah aturan domain, bukan detail
  transport; `fetchAll()` + `SearchAnnouncements` bisa diuji tanpa server.

### b. API fiktif — `goNamed`

- Usulan: navigasi `context.goNamed('announcements')`.
- Bukti: semua `GoRoute` di `lib/app.dart` tidak memiliki parameter `name`;
  `grep -n "name:" lib/app.dart` → 0.
- Keputusan: **ditolak**. Dipakai `context.push(AppRoutes.announcements)`
  dengan konstanta di `core/routes.dart`, konsisten dengan rute Minggu 7.
  `push` (bukan `go`) dipilih agar tombol back kembali ke beranda, sama
  seperti jalur deep link detail.

### c. Logika yakin tapi salah — filter case-sensitive

- Usulan: `source.where((a) => a.title.contains(query))`.
- Bukti: test `huruf besar/kecil diabaikan` gagal untuk `JADWAL` (hanya
  menemukan 0 dari 2). Data seed juga sengaja memuat `JADWAL ujian tengah
  semester` untuk menangkap ini di perangkat.
- Keputusan: **diperbaiki** di use case dengan `trim().toLowerCase()` pada
  query dan `title.toLowerCase()` pada data.

## 5. Tabel usulan vs keputusan final

| # | Usulan AI | Keputusan | Alasan teknis |
| --- | --- | --- | --- |
| 1 | `fetchAll()` di kontrak repository | **Diterima** | Daftar butuh semua item; repository tetap bodoh soal filter |
| 2 | Enum `AnnouncementSort` di domain | **Diterima** | Tiga pilihan urutan adalah aturan yang tampil di UI dan diuji murni; bukan string lepas |
| 3 | Use case `SearchAnnouncements` | **Diterima + refactor** | AI awalnya menaruh filter di widget; dipindah ke use case agar bisa diuji tanpa widget (codelab Refactoring Challenge) |
| 4 | `announcementsProvider` + `announcementQueryProvider` + `filteredAnnouncementsProvider` | **Diterima** | State query milik pengguna, data mentah milik server, hasil turunan dihitung use case — tiga tanggung jawab terpisah |
| 5 | `repository.searchFuzzy(query)` | **Ditolak** | Method tidak ada; menambahnya ke kontrak memaksa setiap implementasi (termasuk backend nyata) menyediakan fuzzy search. Pencarian di domain lebih sederhana dan bisa diuji |
| 6 | `context.goNamed('announcements')` | **Ditolak** | Rute tidak diberi nama; `AppRoutes.announcements` + `context.push` konsisten dengan kode yang ada dan memberi tombol back |
| 7 | Filter di `build()` widget | **Ditolak** | Melanggar Refactoring Challenge poin 3; grep logika filter di halaman/widget → 0 baris |
| 8 | Package `fuzzywuzzy` untuk pencarian | **Ditolak** | Tidak ada substring fuzzy yang diminta codelab; menambah dependensi hanya untuk `contains` adalah over-engineering. `toLowerCase().contains()` cukup dan teruji |
| 9 | Endpoint `GET /announcements` tanpa filter di server | **Diterima** | Server tiruan mengembalikan data mentah; aturan search/sort ada di domain. Di backend nyata, endpoint bisa tetap mengembalikan semua atau versi paginasi tanpa mengubah use case |
| 10 | Query disimpan di provider keluarga/argumen | **Ditolak** | Argumen `family` akan membuat provider baru tiap ketikan dan menyulitkan reset; `Notifier` dengan `setKeyword` lebih sederhana dan bisa direset saat sesi berganti |
| 11 | (tidak disebut AI) | **Tambahan: reset query saat `sessionRevisionProvider` naik** | Pola yang sama dengan bug "pesan error basi" Minggu 7: state milik pengguna sebelumnya tidak boleh terbawa setelah logout/login. Dibuktikan `test/announcement_query_test.dart` |
| 12 | (tidak disebut AI) | **Tambahan: seed 6 judul dengan kapitalisasi berbeda** | Supaya case-insensitive bisa dibuktikan di perangkat, bukan hanya di unit test |

## 6. AI Prompt Challenge — review sebagai senior dev

Prompt yang dipakai:

```
Review kode search Flutter ini sebagai senior dev.
Konteks: feature-first (presentation->domain<-data), Riverpod 3, Dio + MockCampusApi.
Fokus: kebenaran, arsitektur, test. Abaikan style.
Beri 3 temuan + level blocker/saran + alasan.
```

Tiga temuan:

| # | Temuan | Level | Keputusan | Bukti / alasan |
| --- | --- | --- | --- | --- |
| 1 | `title.contains(query)` case-sensitive dan tidak `trim()` | **Blocker** | **Diterima, diperbaiki** | Test merah untuk `JADWAL`; query `"  beasiswa "` gagal sebelum `trim()` |
| 2 | Query pencarian tersimpan lintas sesi (user A logout, user B login masih terfilter) | **Blocker** | **Diterima, diperbaiki** | `AnnouncementQueryNotifier.build()` mengawasi `sessionRevisionProvider`; test `announcement_query_test.dart` hijau |
| 3 | Pindahkan `SegmentedButton` ke `DropdownButton` agar lebih hemat tempat di layar sempit | **Saran** | **Ditolak** | Empat item tidak ada; tiga segmen (`Terbaru`, `Terlama`, `Judul A–Z`) muat di lebar 1080px tanpa overflow dan lebih cepat dipilih dengan satu tap. Di layar lebih sempit, `SegmentedButton` membungkus ke beberapa baris — belum diuji, jadi tidak diubah tanpa bukti |

Temuan ke-1 awalnya saya anggap aman karena data seed "kelihatan" huruf
kecil semua. Data seed ke-3 (`JADWAL ujian tengah semester`) dan test domain
adalah bukti yang menjatuhkannya.

## 7. Refactoring Challenge

1. Output awal berisi filter di widget (~20 baris di `build()`). Dipindah
   seluruhnya ke `SearchAnnouncements.call()` — satu fungsi murni 44 baris
   termasuk komentar, dengan switch atas enum urutan.
2. `AnnouncementsPage` tinggal membaca provider dan meneruskan input ke
   notifier; grep `.contains(`, `toLowerCase`, `.sort(` di folder
   `presentation/pages` dan `presentation/widgets` → 0 baris.
3. Tidak ada import lintas layer: halaman hanya mengimpor `domain/entities`,
   `domain/entities/announcement_sort.dart`, provider-nya sendiri, `core/`,
   dan `shared/widgets/error_view.dart`. `fetchAll` dipanggil dari provider
   lewat `announcementRepositoryProvider` (composition root), bukan dari UI.

Checklist AI Verification:

- [x] Minimal 1 temuan AI benar dan diperbaiki — case-sensitive filter (test merah → hijau).
- [x] Minimal 1 temuan AI ditolak dengan alasan tertulis — `searchFuzzy`, `goNamed`, `fuzzywuzzy`, `DropdownButton`.
- [x] Keputusan tiap file: terima, terima + refactor, tolak + tulis manual (tabel di atas).
- [x] Mampu menjelaskan tiap keputusan — ringkasan di `docs/refleksi.md`.

## 8. Bukti mesin

```
flutter analyze                        →  No issues found!
dart format --set-exit-if-changed .    →  0 changed
flutter test                           →  All tests passed! (42 test)
```

Baris dari output awal yang **tidak** masuk ke kode final: `searchFuzzy`,
`goNamed`, filter di `build()`, dan package `fuzzywuzzy`.
