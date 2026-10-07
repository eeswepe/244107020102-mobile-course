# AI Challenge — Refactor `campus_notify` ke Clean Architecture

## Prompt yang dipakai

```
Project Flutter saya: campus_notify (auth + FCM + daftar pengumuman).
Kondisi kini: folder lib/{data, providers, pages, messaging},
repository tercampur dengan implementasi, widget memanggil Dio langsung.
Tugas:
1. Usulkan struktur feature-first Clean Architecture
   (presentation/domain/data) untuk fitur auth + announcements.
2. Untuk tiap file lama, sebutkan tujuan barunya (pindah/pecah/hapus).
3. Tandai bagian yang over-engineering bila diterapkan ke CRUD sederhana,
   dan kapan use case benar-benar dibutuhkan vs repository langsung.
4. Tunjukkan wiring DI dengan Riverpod (tanpa package DI tambahan).
Jelaskan trade-off setiap keputusan.
```

## Ringkasan usulan AI

1. Tiga layer `presentation` / `domain` / `data` per fitur, dependensi mengarah
   ke dalam.
2. Kontrak repository di `domain`, implementasi di `data`; mapping
   (`fromJson`/`toMap`) hanya di `data/models/`.
3. Satu use case per operasi bisnis, dipanggil presentation.
4. DI lewat provider Riverpod; widget tidak pernah menginstansiasi repository.
5. `Failure` menggantikan exception mentah; dipetakan di batas `data`.
6. Fitur: `auth`, `announcements`, `profile`, `notifications`.
7. `messaging/` (FCM) dipindah menjadi fitur `notifications` dengan kontrak
   di domain.
8. `ApiException` sebagai Exception kustom, ditangkap di presentation dan
   dikonversi menjadi pesan.
9. Setiap provider mengembalikan `AsyncNotifier<Result<T>>` — tipe hasil
   kustom yang membungkus sukses/gagal, sehingga presentation memeriksa
   `result.failure` sebelum membaca `result.data`.
10. Semua method simulasi (`killRefreshToken`, `expireAccessToken`) ikut
    dimasukkan ke kontrak repository.

## Tabel usulan vs keputusan final

| # | Usulan AI | Keputusan | Alasan teknis |
| --- | --- | --- | --- |
| 1 | Tiga layer, dependensi ke dalam | **Diterima** | Inti codelab; memungkinkan domain diuji murni. |
| 2 | Kontrak di `domain`, impl di `data` | **Diterima** | Tanpa ini, use case terpaksa mengimpor lapisan data dan fake repository tidak bisa dipakai. |
| 3 | Mapping hanya di `data/models/` | **Diterima** | Entity jadi bebas detail serialisasi; terbukti dari hasil grep sterilitas. |
| 4 | Satu use case per operasi bisnis | **Diterima sebagian** | Lihat baris 5. |
| 5 | Use case untuk **setiap** operasi | **Ditolak untuk `GetProfile`** | `GetProfile` hanya meneruskan panggilan ke repository — nol aturan bisnis. Codelab menyebutnya over-engineering. File itu **dihapus**; `ProfileNotifier` memanggil repository langsung, dengan alasan tertulis di kode. Bandingkan dengan `Login`, yang menggabungkan `AuthRepository` + `SessionRepository` dan menegakkan aturan "berhasil hanya bila sesi tersimpan" — di situ use case jelas dibutuhkan. |
| 6 | DI lewat provider Riverpod | **Diterima, diperkuat** | AI menaruh wiring di provider tiap fitur (pola codelab). Saya memindahkannya ke satu `di/providers.dart`. Alasannya: dengan wiring tersebar, tidak ada satu tempat untuk melihat "apa yang dipakai aplikasi ini", dan menggantinya berarti menyentuh beberapa file. Hasil grep: nol instansiasi konkret di luar `di/`. |
| 7 | Fitur `notifications` dari `messaging/` | **Diterima** | 212 baris FCM sebelumnya berada di luar tiga layer, tanpa kontrak, sehingga tidak bisa diuji tanpa Firebase. |
| 8 | `ApiException` sebagai Exception kustom | **Ditolak, diganti `Failure`** | `sealed class Failure` memberi `switch` yang diperiksa tuntas compiler; `ApiException` tidak. `Failure` juga mengimplementasikan `Exception`, sehingga tetap bisa dilempar ke `AsyncValue.guard`. Ditambah `asFailure()` agar UI aman terhadap error non-`Failure` (mis. bug) — tanpa itu pesan internal bisa bocor ke layar. |
| 9 | `AsyncNotifier<Result<T>>` kustom | **Ditolak** | Riverpod sudah punya `AsyncValue` (`loading`/`error`/`data`). Membungkusnya lagi membuat dua representasi kegagalan yang harus dijaga sinkron, dan `state.when(...)` kehilangan gunanya. Dipakai `AsyncValue.guard` + melempar `Failure`. |
| 10 | Method simulasi di kontrak produksi | **Ditolak, dipisah** | `killRefreshToken` di `AuthRepository` memaksa setiap implementasi nyata (Firebase Auth, backend kampus) menyediakannya. Itu pelanggaran **Interface Segregation** dan **Liskov Substitution** yang persis diperingatkan codelab. Dibuat kontrak terpisah `AuthSimulation`, diimplementasikan kelas yang sama. |
| 11 | (tidak disebut AI) | **Tambahan: `core/validators.dart`** | Validasi email/sandi sebelumnya **diduplikasi** di `login_page.dart` dan `AuthRepository`. Disatukan sebagai fungsi murni agar aturan hanya hidup di satu tempat. |
| 12 | (tidak disebut AI) | **Tambahan: `core/format.dart`** | Ada **dua** implementasi pemotongan token yang berbeda (`TokenStore.mask` 4 karakter, `PushService.maskToken` 6 karakter). Disatukan jadi `maskToken(token, prefix:)`, sehingga perbedaan itu sekarang disengaja dan terlihat, bukan kebetulan. |

## Checklist verifikasi AI (dari codelab)

| Pertanyaan | Hasil | Bukti |
| --- | --- | --- |
| Interface repository di `domain`, implementasi di `data`? | **Ya** | `features/*/domain/repositories/` vs `features/*/data/repositories/` |
| `domain` bebas import Flutter/Dio/SQLite/Firebase? | **Ya** | grep sterilitas #2 → 0 baris |
| AI membuat use case untuk tiap CRUD satu-baris? | **Ya, dan ditolak** | `GetProfile` dihapus; alasan di kode + tabel baris 5 |
| Entity bebas mapping? | **Ya** | grep #3 → 0 baris kode; mapping hanya di `data/models/` |
| Wiring DI terpusat, widget tidak `new Repository()`? | **Ya** | grep bonus → 0 baris |
| Keputusan final berargumen dan boleh beda dari AI? | **Ya** | 4 penolakan di atas, masing-masing dengan alasan |

## Hasil tiga grep sterilitas

```
# 1. Presentation steril dari data mentah
grep -rnE "Dio\(|openDatabase|getDatabasesPath|FlutterSecureStorage|SharedPreferences\.getInstance|jsonDecode|FirebaseMessaging|sqflite" \
  lib/features/*/presentation
→ 0 baris

# 2. Domain steril dari framework & package
grep -rnE "import 'package:flutter|import 'package:dio|import 'package:sqflite|import 'package:firebase|import 'package:go_router|import 'package:flutter_secure_storage" \
  lib/features/*/domain lib/core
→ 0 baris

# 3. Mapping hanya di model
grep -rnE "fromJson|toJson|fromMap|toMap" lib/features/*/domain lib/core lib/features/*/presentation
→ 3 baris, semuanya komentar dokumentasi. Tanpa komentar: 0 baris kode.
```

## Bug nyata yang ditemukan saat refactor

Saat menguji jalur "matikan refresh token → paksa login ulang → login lagi",
beranda menampilkan **"Sesi Anda berakhir. Silakan masuk kembali."** padahal
pengguna baru saja berhasil login.

Diagnosis dari bukti, bukan tebakan: setelah menekan "Coba lagi", penghitung
menampilkan `1×`. Kalau request benar-benar dijalankan setelah login, interceptor
sudah menukar refresh token otomatis, jadi seharusnya `0×`. Karena nilainya
`1×`, request itu **tidak** dijalankan ulang — yang tampil adalah **pesan error
basi** dari sesi sebelumnya yang tersimpan di `profileProvider`.

Penyebabnya: `profileProvider` menyimpan data milik pengguna, tetapi tidak
pernah dimuat ulang saat identitas pengguna berganti. Bug yang sama ada di
project Minggu 6 dan belum pernah terdeteksi karena pada Minggu 6 satu-satunya
cara keluar adalah logout manual, yang kebetulan memicu pemuatan ulang.

Perbaikan:
1. `sessionRevisionProvider` — nomor revisi yang naik saat login, logout, atau
   sesi kedaluwarsa.
2. `ProfileNotifier` mengawasi revisi itu, sehingga memuat ulang saat pengguna
   berganti.
3. `ProfileNotifier` berhenti lebih awal bila belum ada sesi, agar tidak
   menghasilkan 401 yang menyesatkan.

Setelah perbaikan, skenario yang sama langsung menampilkan beranda bersih
(`screenshots/after-06-relogin-clean.png`).

## Dead code yang dihapus

Ketika memindahkan `messaging/` ke fitur `notifications`, saya grep setiap
anggota publik untuk melihat pemakainya. Delapan di antaranya tidak dipakai
siapa pun — termasuk oleh test:

| Simbol | Pemakai | Keputusan |
| --- | --- | --- |
| `PushService.markListening()` | 0 | hapus |
| `PushService.lastToken` | 0 | hapus |
| `PushService.onTokenRegistered` | 0 | hapus (digantikan parameter `onTokenRegistered` yang benar-benar dipakai) |
| `MockCampusApi.lastRequestPath` | 0 | hapus |
| `PushService.unsubscribeFromTopic()` | 0 | hapus |
| `AuthRepository.restoreRefreshToken()` | 0 | hapus |
| `profileErrorProvider` | 0 | hapus |
| `isAuthFailure()` | 0 | hapus |
| `AuthRepository.isRefreshAlive` | 0 | hapus |

Karena `restoreRefreshToken` tidak pernah dipakai, ia juga **tidak** dimasukkan
ke kontrak `AuthSimulation` yang baru — hanya `killRefreshToken` yang bertahan,
karena hanya itu yang dipakai tombol demo.

## Yang saya terima dari AI tanpa perubahan

Justru bagian terpenting: pemisahan tiga layer, aturan dependensi, kontrak di
domain, mapping hanya di model, dan pengujian domain dengan repository palsu.
Struktur itu yang membuat bug di atas bisa dilacak — pada struktur lama, logika
profil, pemetaan JSON, dan penyimpanan sesi bercampur di satu file, dan tidak
ada cara menguji "pengguna berganti" tanpa menjalankan aplikasi.
