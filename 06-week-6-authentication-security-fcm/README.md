# Week 6: Authentication, Security & FCM

Campus Notification App: login dengan guard route, token di secure storage
dengan refresh otomatis saat 401, dan notifikasi FCM yang membuka deep link
`/pengumuman/:id` dari ketiga app state.

## Tujuan

Menerapkan alur autentikasi dan keamanan token pada aplikasi Flutter, serta
mengintegrasikan Firebase Cloud Messaging. Project ini melatih penyimpanan
token yang aman, token refresh otomatis tanpa login ulang, pengelolaan token
lifecycle FCM, penanganan payload `notification + data`, dan deep link dari
notifikasi ke halaman tujuan.

## Stack Teknologi

- Flutter dan Dart
- flutter_riverpod untuk state management
- go_router untuk navigasi, guard route, dan deep link
- dio dengan interceptor refresh otomatis saat 401
- flutter_secure_storage untuk access dan refresh token
- firebase_core dan firebase_messaging untuk FCM
- flutter_local_notifications untuk banner foreground

## Fitur

- Login dengan validasi, lalu guard route: pengguna yang belum login selalu
  diarahkan ke `/login`, dan yang sudah login tidak bisa kembali ke `/login`.
- Access dan refresh token disimpan **hanya** di secure storage
  (Keystore/Keychain), tidak pernah di SharedPreferences.
- Interceptor Dio: saat server menjawab 401, refresh token ditukar, request
  diulang **satu kali**; bila refresh ikut mati, sesi dibersihkan dan pengguna
  dipaksa login ulang.
- Token selalu ditampilkan dalam bentuk terpotong (`mask`), tidak pernah utuh
  di layar maupun log.
- Permission notifikasi runtime, `getToken`, dan `onTokenRefresh` yang
  mengirim token baru ke `POST /devices`.
- Langganan topik `pengumuman-kampus` untuk siaran.
- Banner lokal manual saat aplikasi foreground, karena sistem tidak
  menampilkannya otomatis.
- Deep link: klik notifikasi membuka `/pengumuman/:id` pada state foreground,
  background, dan terminated.
- Pemetaan `DioException` menjadi pesan ramah pengguna di `lib/data/api_errors.dart`.

## Struktur Folder

```text
lib/
├── main.dart
├── routes.dart
├── data/
│   ├── api_client.dart
│   ├── api_errors.dart
│   ├── auth_repository.dart
│   ├── mock_campus_api.dart
│   └── token_store.dart
├── messaging/
│   └── push_service.dart
├── providers/
│   ├── auth_provider.dart
│   ├── profile_provider.dart
│   └── push_provider.dart
└── pages/
    ├── announcement_page.dart
    ├── home_page.dart
    └── login_page.dart
```

## Setup Firebase (wajib sebelum menjalankan)

Konfigurasi Firebase **tidak** ikut di-commit karena repository ini publik.
Ikuti langkah berikut.

1. Login CLI dan pilih project:

   ```bash
   firebase login
   firebase projects:list
   ```

2. Daftarkan aplikasi Android (package `com.example.campus_notify`):

   ```bash
   firebase apps:create ANDROID "Campus Notify" \
     --package-name com.example.campus_notify --project <PROJECT_ID>
   ```

3. Unduh konfigurasinya:

   ```bash
   firebase apps:sdkconfig ANDROID <APP_ID> \
     --project <PROJECT_ID> --out android/app/google-services.json
   ```

4. Pasang plugin Google Services. File ini tidak di-commit, jadi perlu
   ditambahkan manual setelah `flutter create`.

   `android/settings.gradle.kts`, di dalam blok `plugins`:

   ```kotlin
   id("com.google.gms.google-services") version "4.4.4" apply false
   ```

   `android/app/build.gradle.kts`, di dalam blok `plugins`:

   ```kotlin
   id("com.google.gms.google-services")
   ```

   Blok `compileOptions` dan `dependencies` yang sama juga wajib memuat
   desugaring, karena `flutter_local_notifications` membutuhkannya:

   ```kotlin
   compileOptions {
       isCoreLibraryDesugaringEnabled = true
       sourceCompatibility = JavaVersion.VERSION_17
       targetCompatibility = JavaVersion.VERSION_17
   }

   dependencies {
       coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
   }
   ```

5. Izin dan channel notifikasi di `android/app/src/main/AndroidManifest.xml`:

   ```xml
   <uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>
   ```

   dan di dalam `<application>`:

   ```xml
   <meta-data
       android:name="com.google.firebase.messaging.default_notification_channel_id"
       android:value="pengumuman" />
   ```

## Menjalankan

```bash
flutter pub get
flutter run
```

Login memakai kredensial apa pun yang valid: email mengandung `@` dan kata
sandi minimal 6 karakter (contoh: `mahasiswa@polinema.ac.id` / `rahasia123`).

## Mengirim Notifikasi Uji

Dua cara yang bisa dipakai.

### A. Firebase Console

Firebase Console → Messaging → Create campaign → Notifications. Isi `title`
dan `body`, lalu tambahkan **custom data** `route` = `/pengumuman/3`.

Catatan: tombol **"Send test message"** di Console umumnya hanya menyediakan
title dan body, tanpa kolom custom data. Untuk menguji deep link, pakai jalur
campaign + custom data.

### B. FCM HTTP v1 API (dipakai pada verifikasi di README)

CLI `firebase` tidak punya perintah untuk mengirim pesan, tetapi access token
yang sudah tersimpan CLI bisa dipakai langsung, sehingga tidak perlu membuat
service account baru:

```bash
# access token diambil dari kredensial CLI, tidak dicetak ke layar
python - <<'PY'
import json, os, urllib.request
PROJECT = '<PROJECT_ID>'
cfg = json.load(open(os.path.expanduser('~/.config/configstore/firebase-tools.json')))
payload = {'message': {
    'topic': 'pengumuman-kampus',
    'notification': {'title': 'Jadwal kuliah berubah',
                     'body': 'Kelas Mobile pindah ke Ruang A2 jam 13.00'},
    'data': {'route': '/pengumuman/3', 'id': '3'},
    'android': {'priority': 'high'}}}
req = urllib.request.Request(
    f'https://fcm.googleapis.com/v1/projects/{PROJECT}/messages:send',
    data=json.dumps(payload).encode(),
    headers={'Authorization': 'Bearer ' + cfg['tokens']['access_token'],
             'Content-Type': 'application/json'})
print(urllib.request.urlopen(req, timeout=30).read().decode())
PY
```

Balasan `{"name": "projects/.../messages/..."}` berarti pesan diterima FCM.

### Menguji ketiga app state

Kirim payload yang sama tiga kali dengan kondisi aplikasi berbeda:

1. **Foreground** — aplikasi terbuka, banner lokal muncul (dibuat aplikasi),
   ketuk untuk membuka `/pengumuman/3`.
2. **Background** — tekan Home, banner sistem muncul, ketuk untuk membuka rute.
3. **Terminated** — `adb shell am kill <package>` saat aplikasi tidak di depan
   (bukan `force-stop`), lalu kirim dan ketuk notifikasinya.

Catatan penting: **jangan pakai `adb shell am force-stop`** untuk pengujian
terminated. Perintah itu menandai aplikasi sebagai *stopped*, dan Android tidak
mengantarkan FCM ke aplikasi berstatus stopped sampai aplikasi dibuka manual.
Gunakan `am kill`, yang mematikan proses tanpa menandai stopped — setara
dengan swipe-close dari recents pada codelab.

## Verifikasi

```bash
flutter analyze
flutter test
```

Hasil verifikasi terakhir:

- `flutter analyze`: tidak ada issue.
- `flutter test`: seluruh 19 test berhasil.

### Matriks pengujian tiga app state

Diuji pada emulator Android 15 (API 35, `google_apis_playstore`) dengan
payload yang sama: `notification {title, body}` + `data {route: /pengumuman/3}`.
Dikirim lewat FCM HTTP v1 API ke topik `pengumuman-kampus`.

| State | Yang diharapkan | Hasil observasi | Screenshot |
| --- | --- | --- | --- |
| Foreground | Banner lokal muncul, klik masuk ke `/pengumuman/3` | Banner lokal muncul (3 notifikasi terkumpul di shade), klik membuka halaman Pengumuman dengan `ID pengumuman: 3` | `06-fcm-foreground-notification.png`, `07-fcm-deeplink-announcement.png` |
| Background | Banner sistem muncul, klik masuk ke rute yang benar | Banner sistem muncul di atas launcher, klik membuka `/pengumuman/3` | `08-fcm-background-banner.png`, `09-fcm-background-deeplink.png` |
| Terminated | Aplikasi terbuka ke rute yang benar via `getInitialMessage` | Notifikasi tampil tanpa proses aplikasi berjalan (`pidof` kosong), klik membuka `/pengumuman/3` | `10-fcm-terminated-notification.png`, `11-fcm-terminated-deeplink.png` |

Catatan pengujian: banner heads-up terlalu singkat untuk difoto pada state
foreground maupun background, jadi bukti yang disimpan adalah notifikasi yang
sudah tersimpan di notification shade (persisten, isi sama) ditambah halaman
tujuan setelah diketuk. Screenshot banner sesaat dilewati, bukan diganti
dengan bukti lain.

Satu perilaku platform yang tercatat saat pengujian: setelah
`am force-stop`, aplikasi masuk status *stopped* sehingga FCM tidak lagi
mengantarkan pesan sampai aplikasi dibuka manual. Pengujian terminated
karena itu memakai `am kill` (proses dimatikan tanpa menandai *stopped*),
yang sesuai dengan skenario "swipe-close dari recents" pada codelab.

### Bukti lain

| Bukti | Screenshot |
| --- | --- |
| Guard route mengarahkan ke `/login` sebelum login | `01-login-success-home.png` |
| 401 → refresh → retry, profil tetap tampil (401 dihitung 1×) | `02-token-refresh-401-retry.png` |
| Refresh token mati → sesi dibersihkan, kembali ke `/login` | `03-refresh-dead-force-relogin.png` |
| Sesi bertahan setelah force-stop (secure storage) | `04-session-persisted-after-restart.png` |
| Token FCM terpotong + status langganan topik + token terkirim ke backend | `05-push-status.png` |

## Keamanan

- Access dan refresh token hanya di `flutter_secure_storage`.
- Token tidak pernah dicetak utuh: `TokenStore.mask` dan
  `PushService.maskToken` memotongnya sebelum ditampilkan.
- Deep link dari payload FCM disaring `routeFromMessage`: hanya rute yang
  dikenal yang diterima, sehingga payload dari luar tidak bisa mengarahkan
  aplikasi ke halaman sembarangan.
- Tidak ada secret di dalam kode; `google-services.json` tidak di-commit.
- Pesan error tidak memuat token maupun URL lengkap (diuji pada
  `test/auth_push_test.dart`).

## Dokumentasi

- [AI Challenge dan verifikasinya](docs/ai-challenge.md)
- [Refleksi](docs/refleksi.md)
