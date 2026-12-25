# Laporan Rilis Beta & Monitoring — Campus Notify `v1.2.0+3`

Laporan ini mendokumentasikan penyiapan kandidat rilis beta, distribusi internal melalui Firebase App Distribution, verifikasi telemetry Firebase Crashlytics dan Firebase Analytics, triage temuan, keputusan rilis, serta catatan penggunaan AI secara bertanggung jawab sesuai [Codelab Minggu 14: Deployment dan Monitoring](https://jti-polinema.github.io/flutter-codelab/14-minggu-14-deployment-monitoring/index.html#0).

---

## 1. Identitas Kandidat Rilis

| Atribut | Nilai |
| --- | --- |
| **Aplikasi** | Campus Notify (`id.ac.polinema.campus_notify`) |
| **Versi (`pubspec.yaml`)** | `1.2.0+3` (`versionName: 1.2.0`, `versionCode: 3`, naik dari `1.1.0+2` pada Minggu 13) |
| **Commit & Tag Git** | Commit `306b81e`, tag beranotasi `v1.2.0-beta.1` |
| **GitHub Actions CI Run** | [`46634939861`](https://github.com/eeswepe/244107020102-mobile-course/actions/runs/46634939861) — **Sukses** (`verify-and-build-beta` dalam 7m 39d, artefak `android-builds-week14` terunggah) |
| **Project Firebase** | `campus-notify-244107020102` (Project Number `692441386755`, Android App ID `1:692441386755:android:c49177aa4f36268586e336`) |
| **Tanggal Build & Pengujian** | 1 Desember 2026 |
| **Lingkungan Build Lokal** | Flutter 3.50.1 (`stable`), Dart 3.14.0, OpenJDK 25.0.4 (Android Studio JBR), AGP 9.3.1, Gradle 9.5.0, Android SDK Platform 36, Build-Tools 36.0.0 |
| **Jalur Distribusi Beta** | Firebase App Distribution (alternatif privat karena akun Google Play Console berbayar tidak tersedia) |

### Ringkasan Perubahan dari `1.1.0+2` ke `1.2.0+3`

- Menambahkan integrasi `firebase_crashlytics: ^5.4.1` dan `firebase_analytics: ^12.6.1`, termasuk plugin Gradle `com.google.firebase.crashlytics:3.0.8` yang aktif secara kondisional saat `android/app/google-services.json` tersedia.
- Mendaftarkan error handler global di `lib/main.dart` (`FlutterError.onError` dan `PlatformDispatcher.instance.onError`) segera setelah `Firebase.initializeApp()` selesai.
- Menambahkan lapisan `TelemetryService` (`lib/core/telemetry/telemetry_service.dart`) dengan sanitasi parameter ketat (`sanitizeTelemetryParameters`) untuk mencegah kebocoran PII/kredensial ke Analytics maupun Crashlytics.
- Menambahkan kartu `BetaMonitoringCard` (`lib/features/monitoring/presentation/widgets/beta_monitoring_card.dart`) untuk memicu event non-sensitif `beta_feedback_sent`, error non-fatal terkendali (`BetaTelemetryCheckException`), dan uji crash fatal yang dilindungi dialog konfirmasi.
- Mengonfigurasi Android release upload signing di `android/app/build.gradle.kts` melalui `android/key.properties` dan `android/upload-keystore.jks` (keduanya di-gitignore; fallback otomatis ke debug signing pada runner CI bersih tanpa secret).
- Menambahkan 7 unit & widget test baru di `test/telemetry_service_test.dart` (total 92 test lulus).

---

## 2. Pemeriksaan Kualitas dan Artefak Rilis

### Hasil Pemeriksaan Sebelum Build

| Pemeriksaan | Perintah | Hasil |
| --- | --- | --- |
| Resolusi dependensi | `flutter pub get` | Lulus (0 error) |
| Pemeriksaan format | `dart format --output=none --set-exit-if-changed .` | Lulus — 73 berkas, 0 perubahan |
| Analisis statis ketat | `flutter analyze --fatal-infos` | Lulus — `No issues found!` |
| Pengujian unit & widget | `flutter test --coverage` | Lulus — **92 test passed**, coverage **71,1%** (`963/1355` baris) |
| Build AAB rilis | `flutter build appbundle --release` | Sukses (`55,4 MB`) |
| Build APK rilis | `flutter build apk --release` | Sukses (`54,8 MB`) |

### Verifikasi Artefak & Signing

Kedua artefak dibangun secara lokal dengan konfigurasi Firebase nyata (`google-services.json` lokal, tidak di-commit) dan ditandatangani menggunakan upload keystore rilis (`CN=Singgih Wahyu Permana, OU=TI-3E, O=Polinema, L=Malang, ST=Jawa Timur, C=ID`, SHA-256 sertifikat `660ac69762e401f7b88e75d0a5780a5328aeb36cf7a266b2cc7929b9d243c8de`), bukan debug key:

| Artefak | Ukuran | SHA-256 | Verifikasi Metadata & Tanda Tangan |
| --- | --- | --- | --- |
| `build/app/outputs/bundle/release/app-release.aab` | 55.393.769 byte (52,8 MiB) | `54e2e0a71b5fa6822b071275db1c98b04a4cd2f1bd35a5ad546818843ec93c5b` | `jarsigner -verify`: terverifikasi `X.509, CN=Singgih Wahyu Permana` (upload key rilis) |
| `build/app/outputs/flutter-apk/app-release.apk` | 54.772.608 byte (52,2 MiB) | `117501dee74bc212bcc08a3741138b89d984f6f1e7216226a522d778d075c5b4` | `aapt2`: `id.ac.polinema.campus_notify`, `versionName=1.2.0`, `versionCode=3`, `minSdk=24`, `targetSdk=36`; `apksigner`: `CN=Singgih Wahyu Permana` |

> **Keamanan rahasia:** `android/upload-keystore.jks`, `android/key.properties`, dan `android/app/google-services.json` seluruhnya diverifikasi masuk `.gitignore` via `git check-ignore -v`. Tidak ada password keystore, token distribusi, maupun konfigurasi rahasia yang disimpan di repository atau log.

---

## 3. Bukti Distribusi Internal (Firebase App Distribution)

Karena akses akun Google Play Console tidak tersedia untuk praktikum ini, distribusi internal dilakukan menggunakan **Firebase App Distribution** pada project `campus-notify-244107020102` menggunakan perintah CLI resmi `firebase appdistribution:distribute`:

| Atribut Distribusi | Detail Terverifikasi |
| --- | --- |
| **Layanan** | Firebase App Distribution (`campus-notify-244107020102`) |
| **Release ID** | `42eg3qnkpmbq0` |
| **Versi Terunggah** | `1.2.0 (3)` (`app-release.apk`, SHA-256 `117501dee7...c5b4`) |
| **Tester Diundang (Disamarkan)** | `de***@gmail.com` (1 tester internal terundang) |
| **Catatan Rilis** | *"Kandidat beta v1.2.0+3: Integrasi Firebase Crashlytics (fatal & non-fatal), Firebase Analytics non-sensitif (beta_feedback_sent), kartu Monitoring Rilis Beta, dan Android release upload signing."* |
| **Tautan Console Rilis** | `https://console.firebase.google.com/project/campus-notify-244107020102/appdistribution/app/android:id.ac.polinema.campus_notify/releases/42eg3qnkpmbq0` |
| **Tautan Opt-in Tester** | `https://appdistribution.firebase.google.com/testerapps/1:692441386755:android:c49177aa4f36268586e336/releases/42eg3qnkpmbq0` |
| **Status CLI** | `uploaded new release 1.2.0 (3) successfully`, `added release notes successfully`, `distributed to testers/groups successfully` |

### Keterbatasan Jalur Alternatif (vs. Google Play Internal Testing)

1. **Format unggahan APK vs. AAB:** Tanpa menautkan akun Google Play Console ke Firebase App Distribution, Firebase App Distribution menerima distribusi biner **APK** secara langsung, sedangkan **AAB** (`app-release.aab`) tetap dibangun, ditandatangani dengan upload key, dan diverifikasi lokal sebagai kandidat rilis siap Play Console.
2. **Play App Signing & Pre-Launch Report:** Jalur ini tidak menjalankan pemeriksaan otomatis Google Play Pre-Launch Report, Play Integrity, atau Play App Signing; peninjauan izin manifest, ukuran bundel, dan pengujian kompatibilitas perangkat harus dilakukan manual sebelum publikasi ke Play Store.
3. **Verifikasi visual dashboard web:** Pengiriman event dan laporan Crashlytics telah dibuktikan langsung melalui unggahan CLI App Distribution (`42eg3qnkpmbq0`) dan respons jaringan SDK (`FA-SVC` HTTP 204 & `FirebaseCrashlytics` DataTransport); peninjauan grafik agregat pada Firebase Console web dilakukan pada browser akun pemilik proyek (tidak ada bukti screenshot palsu yang dibuat).

---

## 4. Hasil Pengujian Perangkat & Verifikasi Telemetry

### Perangkat Uji

- **Perangkat:** Android Emulator `Medium_Phone_API_37.0` (`sdk_gphone64_arm64`)
- **OS & ABI:** Android 17 (API 37), `arm64-v8a`
- **Build Terpasang:** `app-release.apk` (`1.2.0+3`, SHA-256 `117501de...`, ditandatangani upload key `CN=Singgih Wahyu Permana`)

### Skenario Pengujian Alur Utama & Telemetry

| # | Skenario Uji | Langkah Reproduksi | Hasil Diharapkan | Hasil Aktual & Bukti |
| :---: | --- | --- | --- | --- |
| 1 | Instalasi & Login Mock | Pasang `app-release.apk` → masukkan email uji `beta.tester@example.com` + sandi uji → ketuk **Masuk** → izinkan notifikasi | Aplikasi terbuka tanpa crash, Firebase aktif, masuk ke halaman beranda | **Lulus** — Firebase Analytics & Crashlytics aktif (`status: activated`), FCM subscribe topik `pengumuman-kampus`, feed pengumuman termuat ([`beta_login.png`](../screenshots/beta_login.png), [`beta_home_top.png`](../screenshots/beta_home_top.png)) |
| 2 | Event Analytics Non-Sensitif (`beta_feedback_sent`) | Aktifkan DebugView (`debug.firebase.analytics.app`) → gulir ke kartu `Monitoring Rilis Beta (1.2.0+3)` → ketuk **Kirim Feedback Beta** | Event `beta_feedback_sent` terkirim hanya dengan parameter non-sensitif (`screen_name`, `rating`, `release_version`), tanpa PII | **Lulus** — `FA-SVC` mencatat `name=beta_feedback_sent, params={rating=helpful, screen_name=home, release_version=1.2.0+3}` dan `Network upload successful with code: 204` ([`beta_analytics_sent.png`](../screenshots/beta_analytics_sent.png)) |
| 3 | Error Non-Fatal Crashlytics | Ketuk **Uji Error Non-Fatal** pada kartu `Monitoring Rilis Beta (1.2.0+3)` | `BetaTelemetryCheckException` terekam sebagai non-fatal (`fatal: false`) tanpa menutup aplikasi dan tanpa PII | **Lulus** — aplikasi tetap berjalan stabil, status UI terbarui, `FirebaseCrashlytics` mencatat `disk worker: log non-fatal event to persistence` ([`beta_non_fatal_sent.png`](../screenshots/beta_non_fatal_sent.png)) |
| 4 | Uji Crash Fatal Terkendali (Khusus Perangkat Uji) | Ketuk **Uji Crash Fatal** → verifikasi dialog konfirmasi muncul → ketuk **Picu Crash Uji** → buka kembali aplikasi | Dialog mencegah pemicuan tak sengaja; setelah dikonfirmasi, aplikasi crash lalu mengirim laporan Crashlytics dengan mapping file ID saat dibuka kembali | **Lulus** — dialog konfirmasi tampil ([`beta_fatal_dialog.png`](../screenshots/beta_fatal_dialog.png)); setelah dikonfirmasi, Crashlytics mengenqueue laporan `6B0EA7A2015600011CE070786F0CD2D3` ke Google DataTransport dengan Mapping File ID `d4ac0a70f1794f87bd45169bd49eca83` dan `No userId set` |

### Skema Event Analytics Non-Sensitif yang Didokumentasikan

| Nama Event | Parameter Diizinkan | Contoh Nilai | Data yang Dilarang (Disaring `sanitizeTelemetryParameters`) |
| --- | --- | --- | --- |
| `beta_feedback_sent` | `screen_name`, `rating`, `release_version` | `home`, `helpful`, `1.2.0+3` | `email`, `password`, `token`, `access_token`, `refresh_token`, `fcm_token`, `api_key`, `authorization`, `nim`, `phone`, `user_id`, `feedback_text`, `message`, pola email/JWT/Bearer |

---

## 5. Temuan, Analisis Dampak, dan Triage

| ID | Temuan | Bukti | Dampak & Severity | Status / Tindak Lanjut |
| :---: | --- | --- | --- | --- |
| **F-01** | Tombol **Uji Crash Fatal** dan **Uji Error Non-Fatal** pada `BetaMonitoringCard` tampil di build release beta | `lib/features/monitoring/presentation/widgets/beta_monitoring_card.dart`, screenshot `beta_monitoring_home.png` | **Tinggi (Blocker untuk Produksi)** — berguna untuk verifikasi internal beta, tetapi jika terbawa ke produksi dapat disalahgunakan/mengotori metrik crash-free users | **Wajib diperbaiki sebelum Open Testing/Production:** sembunyikan di belakang compile-time flag `--dart-define=ENABLE_BETA_DIAGNOSTICS=false` atau Android product flavor `beta` vs `prod` |
| **F-02** | Peringatan Gradle Flutter 3.50 terkait Kotlin Gradle Plugin (KGP 2.4.10) dan plugin `firebase_core`, `firebase_analytics`, `firebase_crashlytics` yang belum sepenuhnya bermigrasi ke Built-in Kotlin | Output `flutter build appbundle --release` (`Warning: Flutter support for your project's Kotlin version (2.4.10) will soon be dropped`) | **Rendah (Utang Teknis)** — build saat ini tetap lulus 100%, tetapi upgrade Flutter di masa depan dapat gagal jika plugin belum diperbarui | Pantau rilis terbaru FlutterFire (`firebase_core 5.x`, `firebase_crashlytics 6.x`, `firebase_analytics 13.x`) dan naikkan versi KGP ke `>= 2.4.20` pada iterasi `1.2.1+4` |
| **F-03** | Pengujian baru mencakup 1 perangkat emulator (Android 17 / API 37) dan 1 tester internal; backend masih menggunakan `MockCampusAdapter` | Log uji perangkat (`sdk_gphone64_arm64`), `useMockApi = true` | **Sedang** — belum mewakili variasi perangkat fisik (Android 10–16, memori rendah, kondisi jaringan tidak stabil) maupun latensi server kampus asli | Perluas pengujian ke minimal 5 perangkat fisik dengan variasi versi Android dan integrasikan staging API sebelum perluasan beta |
| **F-04** | Crash fatal yang muncul pada sesi uji berasal 100% dari tombol uji sengaja (`triggerTestFatalCrash`) | Log DataTransport `6B0EA7A2015600011CE070786F0CD2D3`, **0 crash organik** pada alur login, feed, AI chat, dan push | **Informasional** — membuktikan jalur Crashlytics & symbol mapping bekerja; harus difilter saat membaca metrik crash-free sessions | Buat catatan baseline pada triage agar crash uji `beta_non_fatal_probe` / `FirebaseCrashlyticsTestCrash` tidak disalahartikan sebagai regresi organik |

---

## 6. Keputusan Rilis & Prosedur Rollback

### Keputusan: **LANJUTKAN TERBATAS (Internal Beta) — TAHAN (Hold) untuk Perluasan ke Open Testing / Produksi**

- **Alasan Lanjut untuk Internal Beta (`1.2.0+3`):**
  1. Seluruh gerbang kualitas lulus bersih (`dart format`, `flutter analyze --fatal-infos`, 92/92 test, coverage 71,1%).
  2. AAB dan APK ditandatangani dengan upload keystore rilis yang valid (`CN=Singgih Wahyu Permana`) dan berhasil didistribusikan secara privat melalui Firebase App Distribution (`release 42eg3qnkpmbq0`).
  3. Tidak ditemukan crash organik pada alur utama, serta Crashlytics (fatal, non-fatal, mapping file) dan Analytics (`beta_feedback_sent`, HTTP 204, bebas PII) telah terverifikasi aktif.
- **Alasan Tahan untuk Open Testing / Produksi:**
  1. Temuan **F-01**: tombol uji crash fatal masih tampil di UI release sehingga wajib dibatasi hanya pada flavor/flag beta.
  2. Temuan **F-03**: cakupan perangkat uji baru 1 emulator Android 17 dan backend kampus masih mode simulasi (`USE_MOCK_API=true`).
  3. Peninjauan visual agregat minimal 24–72 jam pada Firebase Crashlytics & Analytics dashboard dengan minimal 5 tester aktif belum terpenuhi.

### Prosedur Penghentian / Rollback Jika Ditemukan Masalah Kritis

1. **Hentikan distribusi aktif:** Di Firebase App Distribution console (`releases/42eg3qnkpmbq0`), hapus grup tester atau hapus rilis bermasalah agar tester baru tidak lagi mengunduh build `1.2.0+3`.
2. **Komunikasikan ke tester:** Informasikan versi terdampak (`1.2.0+3`), dampak, dan larangan pemakaian sementara pada kanal grup tester internal.
3. **Reproduksi & perbaikan:** Cocokkan stack trace Crashlytics (dengan mapping file `d4ac0a70f1794f87bd45169bd49eca83`) ke kode sumber, tambahkan regression test, lalu siapkan rilis perbaikan dengan menaikkan build number ke **`1.2.1+4`** (tidak pernah menurunkan `versionCode`).
4. **Penanggung jawab:** Singgih Wahyu Permana (Release Owner / Developer Campus Notify).

### Langkah Berikutnya

1. **`v1.2.1+4` (Patch Beta):** Tambahkan guard `--dart-define=ENABLE_BETA_DIAGNOSTICS` pada `BetaMonitoringCard`, naikkan KGP ke `>= 2.4.20`, dan verifikasi ulang CI + distribusi ke grup tester internal (5 perangkat fisik Android berbeda).
2. **`v1.3.0+5` (Pre-Production):** Integrasikan backend staging kampus (non-mock), pindahkan signing keystore & `google-services.json` staging ke GitHub Actions Environment Secrets dengan *manual approval*, lalu uji pada Google Play Internal Testing track.

---

## 7. Catatan Penggunaan AI secara Bertanggung Jawab

### Ringkasan Penggunaan AI

AI (Antigravity coding assistant) digunakan untuk:
1. Membantu merancang abstraksi `TelemetryService` beserta filter sanitasi parameter PII (`sanitizeTelemetryParameters`) dan unit/widget test.
2. Menganalisis log build Gradle/Flutter (`flutter build appbundle --release`) serta log runtime Android (`logcat` `FA-SVC` & `FirebaseCrashlytics`) untuk memverifikasi kelengkapan pengiriman event dan crash report.

### Konteks Log yang Disamarkan Sebelum Dianalisis

Sebelum log dibagikan ke konteks AI atau dicatat di dokumentasi, seluruh data sensitif disamarkan:
- Email tester: `des***@gmail.com` (bukan alamat penuh di laporan).
- Signed download URL & token Firebase App Distribution: **dihapus seluruhnya** (`token=<REDACTED>`).
- Password keystore & isi `android/key.properties` / `google-services.json`: **tidak pernah dibaca, dicetak, atau dimasukkan ke log**.

Contoh cuplikan log tersamarkan yang dianalisis:

```text
V FA-SVC  : Logging event: origin=app,name=beta_feedback_sent,params=Bundle[{rating=helpful, screen_name=home, release_version=1.2.0+3}]
V FA-SVC  : Network upload successful with code, uploadAttempted: 204, true
D FirebaseCrashlytics: disk worker: log non-fatal event to persistence
D FirebaseCrashlytics: Sending report through Google DataTransport: 6B0EA7A2015600011CE070786F0CD2D3
D FirebaseCrashlytics: Mapping file ID is: d4ac0a70f1794f87bd45169bd49eca83
D FirebaseCrashlytics: No userId set for session 6B0EA7EF021900021CE070786F0CD2D3
```

### Cara Memverifikasi Saran AI

Setiap kode dan analisis yang disarankan AI tidak langsung dipercaya, melainkan diverifikasi melalui 4 lapisan bukti:
1. **Verifikasi kode & analisis statis:** Memeriksa langsung `lib/main.dart`, `lib/core/telemetry/telemetry_service.dart`, dan `android/app/build.gradle.kts`, lalu menjalankan `flutter analyze --fatal-infos` (sempat menangkap 3 isu `prefer_initializing_formals` yang langsung diperbaiki sebelum lulus 0 isu).
2. **Verifikasi test otomatis:** Menjalankan `flutter test --coverage` — sempat menangkap 2 kegagalan tipe perbandingan Record Map pada `test/telemetry_service_test.dart`, diperbaiki dan diverifikasi ulang hingga seluruh **92/92 test lulus** (coverage 71,1%).
3. **Verifikasi artefak biner:** Memeriksa tanda tangan dan metadata dengan `aapt2`, `apksigner`, dan `jarsigner` (memastikan sertifikat `CN=Singgih Wahyu Permana`, `versionCode=3`, `versionName=1.2.0`, serta `git check-ignore` pada semua file rahasia).
4. **Verifikasi runtime perangkat & layanan nyata:** Memasang APK rilis pada emulator Android 17, memicu ketiganya (Analytics, non-fatal, fatal crash), memeriksa respons HTTP 204 / DataTransport di `logcat`, dan memverifikasi unggahan rilis nyata di Firebase App Distribution (`release 42eg3qnkpmbq0`).
