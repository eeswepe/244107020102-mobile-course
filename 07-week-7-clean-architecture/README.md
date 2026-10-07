# Week 7 — Clean Architecture

Refactor `campus_notify` (project Minggu 6) menjadi **Clean Architecture
feature-first**: tiap fitur dipisah ke `domain/`, `data/`, dan `presentation/`,
dengan aturan dependensi yang mengarah ke dalam.

Project ini **bukan** project baru. Perilakunya identik dengan Minggu 6, dan itu
dibuktikan lewat perbandingan screenshot di `screenshots/` — bukan diklaim.

## Tujuan

1. Memisahkan entity murni (domain) dari model ber-mapping (data).
2. Menaruh kontrak repository di `domain`, implementasinya di `data`.
3. Memusatkan dependency injection di provider Riverpod; widget tidak pernah
   menginstansiasi repository sendiri.
4. Membuktikan dependency rule dengan grep, bukan dengan membaca sekilas.
5. Menguji use case dengan repository palsu — tanpa SQLite, Dio, atau Firebase.

## Diagram layer dan arah dependensi

```
                    ┌─────────────────────────────────────┐
                    │            presentation             │
                    │  pages · providers · widgets        │
                    └──────────────┬──────────────────────┘
                                   │ bergantung ke
                                   ▼
                    ┌─────────────────────────────────────┐
                    │               domain                │
                    │  entities · kontrak repository ·    │
                    │  use case · Failure                 │
                    └──────────────▲──────────────────────┘
                                   │ diimplementasikan oleh
                    ┌──────────────┴──────────────────────┐
                    │                data                 │
                    │  models · repository impl ·         │
                    │  Dio · FCM · secure storage         │
                    └─────────────────────────────────────┘

        di/  ── composition root: satu-satunya yang melihat semua layer
        core/ ── murni Dart, boleh diimpor semua layer, tidak mengimpor apa pun
        shared/ ── infrastruktur bersama, hanya dipakai data/ dan di/
```

Aturan yang berlaku di repo ini:

- `domain` tidak pernah mengimpor `flutter`, `dio`, `sqflite`, `firebase`,
  `go_router`, maupun `flutter_secure_storage`.
- `presentation` tidak pernah mengimpor `data`; ia hanya melihat `domain` dan
  `di`.
- Mapping (`fromJson`, `toMap`) hanya hidup di `data/models/`.
- Kelas konkret (`*Impl`, `*Repository`) hanya diinstansiasi di `di/providers.dart`.

## Struktur folder

```
lib/
├── core/                                  # murni Dart
│   ├── failures.dart                      # sealed Failure + asFailure()
│   ├── format.dart                        # maskToken, formatTanggal, routeFromMessage
│   ├── routes.dart                        # AppRoutes
│   └── validators.dart                    # aturan email/sandi (satu tempat)
├── di/
│   └── providers.dart                     # composition root
├── features/
│   ├── announcements/{domain,data,presentation}
│   ├── auth/{domain,data,presentation}
│   ├── notifications/{domain,data,presentation}
│   └── profile/{domain,data,presentation}
├── shared/
│   ├── network/                           # Dio + interceptor, failure mapper, mock API
│   └── widgets/                           # ErrorView
├── app.dart                               # GoRouter + MaterialApp
└── main.dart                              # bootstrap saja
```

## Fitur utama

| Fitur | Isi |
| --- | --- |
| **auth** | Login, logout, restore sesi, guard rute, refresh token 401 → retry sekali |
| **profile** | Profil mahasiswa dari `/profile`, bukti jalur refresh, jalur sesi mati |
| **announcements** | Halaman deep link `/pengumuman/:id`, data dari REST API, 404 → `NotFoundFailure` |
| **notifications** | Izin, token FCM → `POST /devices`, langganan topik, banner foreground, deep link 3 app state |

## Stack teknologi

| Lapisan | Pilihan |
| --- | --- |
| Bahasa / SDK | Dart `^3.11.3`, Flutter |
| State & DI | `flutter_riverpod ^3.3.2` (`AsyncNotifier`, `Provider`, `Notifier`) |
| Routing | `go_router ^17.5.0` |
| HTTP | `dio ^5.11.1` + `InterceptorsWrapper` |
| Penyimpanan aman | `flutter_secure_storage ^11.2.0` |
| Push | `firebase_core ^4.15.0`, `firebase_messaging ^16.7.0`, `flutter_local_notifications ^22.3.1` |
| Test | `flutter_test` (tanpa mockito, tanpa database) |

Tidak ada package DI tambahan (`get_it`, `injectable`) dan tidak ada package
hasil (`fpdart`, `dartz`) — keduanya sengaja dihindari, alasannya di
`docs/ai-challenge.md`.

## Cara menjalankan

```bash
flutter pub get
flutter run
```

Aplikasi memakai server kampus tiruan di dalam proses (`MockCampusApi`), jadi
tidak butuh backend. Firebase hanya dibutuhkan untuk fitur notifikasi; tanpa
`android/app/google-services.json`, login dan pengumuman tetap berjalan.

```bash
flutter analyze
flutter test
```

## Hasil yang dicapai

### Verifikasi otomatis

```
flutter analyze  →  No issues found!
flutter test     →  All tests passed! (22 test)
```

| Berkas test | Isi |
| --- | --- |
| `test/core_format_test.dart` | `routeFromMessage` (termasuk penolakan rute asing), `maskToken`, `formatTanggal` |
| `test/use_case_test.dart` | `GetAnnouncement`, `Login`, `RestoreSession`, `Logout` dengan repository palsu |
| `test/session_refresh_test.dart` | Interceptor: 401 → refresh → retry sekali; tidak berputar; refresh mati → sesi dibersihkan |

Test domain berjalan **tanpa** `TestWidgetsFlutterBinding` dan tanpa satu pun
plugin Firebase — konsekuensi langsung dari domain yang bebas framework.

### Bukti dependency rule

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

# 4. Instansiasi kelas konkret di luar composition root
grep -rnE "RepositoryImpl\(|MockAuthApi\(|MockCampusApi\(|FcmNotificationRepository\(|SecureSessionRepository\(" \
  lib/features/*/presentation lib/features/*/domain
→ 0 baris
```

### Perbandingan sebelum / sesudah

| | Sebelum | Sesudah |
| --- | --- | --- |
| Berkas di `lib/` | 14 | 42 |
| Baris kode `lib/` | 1376 | 2277 |
| Berkas test | 1 | 3 |
| Baris test | 291 | 453 |
| Layer `domain` | tidak ada | 4 fitur |
| Kontrak repository | 0 | 6 |
| Use case | 0 | 4 |
| Wiring DI | tersebar di 3 provider | 1 composition root |

Baris kode naik ~65%, dan itu **memang biayanya** — bukan keberhasilan.
Penilaian kapan kenaikan itu sepadan ada di `docs/refleksi.md` bagian 3.

Perbandingan visual, dihasilkan dengan diff piksel:

| Pasangan | Selisih piksel | Letak selisih |
| --- | --- | --- |
| Login | 0,04% | hanya jam di status bar |
| Beranda | 0,61% | jam, label yang diganti, token FCM yang berotasi |
| Uji refresh | 0,62% | jam, label, token FCM |
| Pengumuman | 1,81% | jam + baris tanggal terbit yang ditambahkan |

Halaman login **piksel-identik** selain jam. Beranda berbeda hanya pada label
`401 diterima` → `Sesi di-refresh` (label lama menyesatkan: yang dihitung
sekarang adalah refresh yang berhasil, bukan 401 mentah) dan token FCM yang
memang berotasi tiap pemasangan. Perbedaan halaman pengumuman adalah
penambahan tanggal terbit, yang sebelumnya tidak ada karena isinya hardcode.

Berkas: `screenshots/compare-*.png` (bersebelahan), `screenshots/before-*.png`,
`screenshots/after-*.png`.

### Bukti tiga app state notifikasi

| State | Hasil | Screenshot |
| --- | --- | --- |
| Foreground | banner lokal muncul, ketuk → `/pengumuman/3` | `after-07`, `after-08` |
| Background | banner sistem, ketuk → `/pengumuman/3` | `after-09`, `after-10` |
| Terminated (`am kill`) | banner sistem, ketuk → `/pengumuman/3` | `after-11`, `after-12` |

Catatan: gunakan `adb shell am kill`, **bukan** `am force-stop`. `force-stop`
menandai aplikasi sebagai *stopped* dan FCM berhenti mengantarkan pesan.

### Bukti jalur token

| Skenario | Hasil | Screenshot |
| --- | --- | --- |
| Access token kedaluwarsa | 401 → refresh → retry, penghitung `1×` (401 hanya sekali) | `after-03` |
| Refresh token dimatikan | sesi dibersihkan, kembali ke `/login` | `after-05` |
| Login lagi setelah sesi mati | beranda bersih, tanpa sisa error | `after-06` |

## Praktikum 1 — Audit layer project lama

### Pemetaan file ke layer (kondisi sebelum refactor)

| File | Layer saat ini | Masalah |
| --- | --- | --- |
| `lib/pages/home_page.dart` | presentation | `_TokenPreview` memanggil `store.readAccess()` langsung dari widget (baris 219) |
| `lib/pages/login_page.dart` | presentation | validasi email/sandi diduplikasi dari `AuthRepository` (baris 89, 106); menyentuh `TokenStore.mask` (baris 125) |
| `lib/pages/announcement_page.dart` | presentation | isi pengumuman di-hardcode; tidak ada sumber data |
| `lib/providers/profile_provider.dart` | presentation | `Profile` **dan** `Profile.fromJson` (mapping) lahir di sini; `ProfileResult` membawa diagnostik mock |
| `lib/providers/push_provider.dart` | presentation | `PushState` (model) didefinisikan di presentation |
| `lib/providers/auth_provider.dart` | presentation | berisi wiring DI sekaligus notifier state — dua tanggung jawab |
| `lib/data/auth_repository.dart` | data | interface dan implementasi menyatu dalam satu kelas; `AuthSession` (entity) ikut di sini |
| `lib/data/api_client.dart` | data | OK — hanya dipakai repository/provider, bukan widget |
| `lib/data/api_errors.dart` | data | pemetaan error Dio bocor ke presentation (`pages` mengimpornya) |
| `lib/data/token_store.dart` | data | OK sebagai utilitas, tapi dipanggil widget langsung |
| `lib/messaging/push_service.dart` | **tanpa layer** | 212 baris infrastruktur FCM di luar tiga layer; tidak ada kontrak domain |
| `lib/routes.dart` | **tanpa layer** | mencampur konstanta rute dengan parsing payload FCM |

### Tiga pelanggaran klasik (output mentah)

```bash
# GREP 1 — widget menyentuh jaringan/database langsung
grep -rnE "Dio\(|http\.|openDatabase|SharedPreferences\.getInstance|FlutterSecureStorage|FirebaseMessaging" \
  lib/pages lib/providers lib/messaging
```
```
lib/messaging/push_service.dart:45:  })  : _messaging = messaging ?? FirebaseMessaging.instance,
lib/messaging/push_service.dart:51:  final FirebaseMessaging _messaging;
lib/messaging/push_service.dart:157:    FirebaseMessaging.onMessage.listen((message) async {
lib/messaging/push_service.dart:177:    FirebaseMessaging.onMessageOpenedApp.listen((message) {
```
5 temuan, semuanya di `lib/messaging/` — folder yang tidak termasuk layer mana
pun. Presentation sendiri bersih dari FCM langsung, tetapi hanya karena
`push_provider.dart` menyerahkan seluruhnya ke service tanpa kontrak.

```bash
# GREP 2 — logika bisnis di dalam presentation
grep -rnE "DateFormat|jsonDecode|\.toIso8601String" lib/pages lib/providers
```
```
(kosong)
```
Nol hasil. Parsing JSON dan formatting tanggal sudah cukup tertib; yang belum
tertib adalah **pemetaan model** dan **validasi**, yang tidak tertangkap grep ini.

```bash
# GREP 3 — instansiasi manual (DI bocor)
grep -rnE "Repository\(|Dio\(BaseOptions|TokenStore\(|PushService\(|MockCampusApi\(" \
  lib/pages lib/providers
```
```
lib/providers/auth_provider.dart:9:final tokenStoreProvider = Provider<TokenStore>((ref) => TokenStore());
lib/providers/auth_provider.dart:12:  (ref) => AuthRepository(),
lib/providers/auth_provider.dart:18:  (ref) => MockCampusApi(),
lib/providers/push_provider.dart:6:final pushServiceProvider = Provider<PushService>((ref) => PushService());
```

Empat temuan, **nol di `lib/pages`**. Perlu dicatat: grep ini, kalau diterapkan
harfiah pada `lib/providers`, bertabrakan dengan struktur target codelab sendiri
— codelab menaruh wiring DI di `features/<fitur>/presentation/providers/`. Jadi
instansiasi di dalam `Provider` itu justru yang diinginkan; yang dilarang adalah
instansiasi di dalam `build()` widget. Yang benar-benar perlu dibereskan adalah
**lokasinya**: keempatnya tersebar, bukan di satu composition root.

### Pelanggaran dependency rule (pemeriksaan tambahan)

```bash
# A — mapping (fromJson/toJson) di luar data/
grep -rnE "fromJson|toJson|fromMap|toMap" lib/pages lib/providers lib/routes.dart
```
```
lib/providers/profile_provider.dart:15:  factory Profile.fromJson(Map<String, dynamic> json) {
lib/providers/profile_provider.dart:47:      profile: Profile.fromJson(response.data ?? const {}),
```

```bash
# B — presentation menyentuh data layer langsung
grep -rnE "TokenStore|readAccess|readRefresh|dio\.|MockCampusApi|AuthRepository|PushService" lib/pages
```
```
lib/pages/home_page.dart:219:        future: Future.wait([store.readAccess(), store.readRefresh()]),
lib/pages/home_page.dart:231:                subtitle: Text(TokenStore.mask(access)),
lib/pages/home_page.dart:237:                subtitle: Text(TokenStore.mask(refresh)),
lib/pages/login_page.dart:125:  'dalam bentuk terpotong (${TokenStore.mask('mock-access-for-a@b.c')}).',
```

```bash
# C — logika bisnis (validasi) di presentation
grep -rnE "contains\('@'\)|length >= 6|length < 6" lib/pages
```
```
lib/pages/login_page.dart:89:  (value ?? '').contains('@') ? null : 'Email tidak valid',
lib/pages/login_page.dart:106: validator: (value) => (value ?? '').length >= 6
```

```bash
# D — entity/model yang lahir di presentation
grep -rnE "^class (Profile|ProfileResult|PushState|AuthSession)" lib/providers lib/pages lib/data
```
```
lib/providers/profile_provider.dart:8:class Profile {
lib/providers/profile_provider.dart:26:class ProfileResult {
lib/providers/profile_provider.dart:38:class ProfileNotifier extends AsyncNotifier<ProfileResult> {
lib/providers/push_provider.dart:10:class PushState {
lib/data/auth_repository.dart:5:class AuthSession {
```

```bash
# E — import lintas concern di presentation
grep -rn "^import" lib/pages/*.dart | grep -E "data/|messaging/"
```
```
lib/pages/home_page.dart:5:import '../data/api_errors.dart';
lib/pages/home_page.dart:6:import '../data/token_store.dart';
lib/pages/home_page.dart:8:import '../messaging/push_service.dart';
lib/pages/login_page.dart:4:import '../data/api_errors.dart';
lib/pages/login_page.dart:5:import '../data/token_store.dart';
```

### Ringkasan temuan → item refactor

| # | Temuan | Layer yang dilanggar | Perbaikan |
| --- | --- | --- | --- |
| 1 | Tidak ada layer `domain` sama sekali | — | buat entity, kontrak repository, use case, `Failure` |
| 2 | `Profile.fromJson` di presentation | presentation → data | pindah ke `features/profile/data/models/` |
| 3 | `_TokenPreview` memanggil `TokenStore` dari widget | presentation → data | sediakan `currentSessionProvider`, widget hanya membaca provider |
| 4 | Validasi email/sandi diduplikasi di widget | SRP | pindah ke `core/validators.dart` |
| 5 | `AuthRepository` = interface + impl jadi satu | DIP | pisah kontrak (`domain`) dan implementasi (`data`) |
| 6 | `api_errors.dart` diimpor `pages` | presentation → data | ganti dengan `Failure` murni di `core/` |
| 7 | `messaging/` di luar layer | — | jadikan fitur `notifications` dengan kontrak di domain |
| 8 | Wiring DI tersebar di tiap provider | — | pusatkan di `di/providers.dart` |
| 9 | `routes.dart` mencampur rute + parsing payload | SRP | pisah `core/routes.dart` dan `core/format.dart` |
| 10 | `PushState` (model) di presentation | presentation | pindah ke domain sebagai `PushStatus` |
| 11 | Dua implementasi pemotongan token (4 vs 6 karakter) | DRY | satukan jadi `maskToken(token, prefix:)` |
| 12 | 8 anggota publik tanpa pemakai | dead weight | hapus (daftar di `docs/ai-challenge.md`) |

## Dokumentasi

- [AI Challenge — prompt, usulan vs keputusan, bug yang ditemukan](docs/ai-challenge.md)
- [Refleksi](docs/refleksi.md)
