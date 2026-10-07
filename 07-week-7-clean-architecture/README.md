# Week 7 — Clean Architecture

Refactor `campus_notify` (project Minggu 6) menjadi **Clean Architecture
feature-first**: tiap fitur dipisah ke `domain/`, `data/`, dan `presentation/`,
dengan aturan dependensi yang mengarah ke dalam.

Project ini **bukan** project baru — perilakunya harus identik dengan Minggu 6,
dan itu dibuktikan lewat screenshot before/after di `screenshots/`.

## Tujuan

1. Memisahkan entity murni (domain) dari model ber-mapping (data).
2. Menaruh kontrak repository di `domain`, implementasinya di `data`.
3. Memusatkan dependency injection di provider Riverpod; widget tidak pernah
   menginstansiasi repository sendiri.
4. Membuktikan dependency rule dengan grep, bukan dengan membaca sekilas.
5. Menguji use case dengan repository palsu — tanpa SQLite, Dio, atau Firebase.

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

### Tiga pelanggaran klasik (bukti grep)

Codelab meminta tiga pencarian. Berikut output mentahnya, plus dua pemeriksaan
tambahan yang menemukan pelanggaran dependency rule yang tidak tertangkap tiga
grep bawaan.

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
Nol hasil. Parsing JSON dan formatting tanggal sudah cukup tertib di project
ini; yang belum tertib adalah **pemetaan model** dan **validasi**, yang tidak
tertangkap grep ini.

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

Empat temuan, **nol di `lib/pages`**. Perlu dicatat: grep ini, kalau
diterapkan harfiah pada `lib/providers`, bertabrakan dengan struktur target
codelab sendiri — codelab menaruh wiring DI di
`features/<fitur>/presentation/providers/`. Jadi instansiasi di dalam
`Provider` itu justru yang diinginkan; yang dilarang adalah instansiasi di
dalam `build()` widget. Yang benar-benar perlu dibereskan dari grep ini adalah
**lokasinya**: keempatnya masih tersebar di provider masing-masing, bukan di
satu composition root.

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
| 3 | `_TokenPreview` memanggil `TokenStore` dari widget | presentation → data | sediakan use case/state, widget hanya membaca provider |
| 4 | Validasi email/sandi diduplikasi di widget | SRP | pindah ke domain; widget hanya memanggil use case |
| 5 | `AuthRepository` = interface + impl jadi satu | DIP | pisah kontrak (`domain`) dan implementasi (`data`) |
| 6 | `api_errors.dart` diimpor `pages` | presentation → data | ganti dengan `Failure` murni di `core/` |
| 7 | `messaging/` di luar layer | — | jadikan fitur `notifications` dengan kontrak di domain |
| 8 | Wiring DI tersebar di tiap provider | — | pusatkan di `di/providers.dart` |
| 9 | `routes.dart` mencampur rute + parsing payload | SRP | pisah konstanta (`core/routes.dart`) dan parser (`core/format.dart`) |
| 10 | `PushState` (model) di presentation | presentation | pindah ke domain sebagai entity |

### Struktur target

```
lib/
├── core/                      # murni Dart — tanpa Flutter, Dio, FCM
│   ├── failures.dart          # Failure sealed + LocalFailure/NetworkFailure/AuthFailure
│   ├── format.dart            # fungsi murni: formatTanggal, maskToken, routeFromMessage
│   └── routes.dart            # AppRoutes
├── di/
│   └── providers.dart         # composition root: satu-satunya tempat wiring
├── features/
│   ├── auth/
│   │   ├── domain/            # Session (entity), AuthRepository (interface), Login/Logout/RestoreSession
│   │   ├── data/              # SessionModel, MockAuthApi, AuthRepositoryImpl
│   │   └── presentation/      # authProviders, login_page
│   ├── announcements/
│   │   ├── domain/            # Announcement, AnnouncementRepository, GetAnnouncement
│   │   ├── data/              # AnnouncementModel, AnnouncementRepositoryImpl
│   │   └── presentation/      # announcementProviders, announcement_page
│   ├── profile/
│   │   ├── domain/            # Profile, ProfileRepository, GetProfile
│   │   ├── data/              # ProfileModel, ProfileRepositoryImpl
│   │   └── presentation/      # profileProviders, home_page
│   └── notifications/
│       ├── domain/            # NotificationRepository (interface), PushStatus
│       ├── data/              # FcmNotificationRepository
│       └── presentation/      # notificationProviders, push_card
├── shared/
│   ├── network/               # api_client (Dio + interceptor), failure_mapper, mock_campus_api
│   ├── storage/               # token_store (secure storage)
│   └── widgets/               # error_view
├── app.dart                   # MaterialApp.router
└── main.dart                  # bootstrap
```

Arah dependensi:

```
presentation ──▶ domain ◀── data
      │             ▲
      └──▶ di/ ─────┘        (composition root melihat semua layer)
                   
core ◀── semua layer         (core tidak mengimpor apa pun dari features/)
shared ◀── data, di          (presentation & domain tidak menyentuh shared/network)
```

## Verifikasi

```bash
flutter analyze
flutter test
```
