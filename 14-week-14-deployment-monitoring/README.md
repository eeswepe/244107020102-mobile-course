# Minggu 14: Deployment dan Monitoring

Campus Notify dari Minggu 13 ditingkatkan menjadi kandidat rilis beta **`1.2.0+3`** sesuai [codelab Minggu 14](https://jti-polinema.github.io/flutter-codelab/14-minggu-14-deployment-monitoring/index.html#0). Proyek disalin dari `13-week-13-ci-cd-automation/` ke `14-week-14-deployment-monitoring/`, ditambahkan integrasi **Firebase Crashlytics** dan **Firebase Analytics** non-sensitif dengan lapisan sanitasi PII, dilengkapi konfigurasi Android release upload signing lokal (gitignored), dibangun menjadi **AAB** dan **APK** rilis bertanda tangan, didistribusikan secara privat melalui **Firebase App Distribution** (release ID `42eg3qnkpmbq0`), serta diverifikasi langsung pada emulator Android 17.

Seluruh bukti distribusi, hasil pengujian, analisis dampak, keputusan rilis, dan log penggunaan AI terdokumentasi lengkap pada [`docs/release-report.md`](./docs/release-report.md).

## Identitas Mahasiswa

- Nama: Singgih Wahyu Permana
- NIM: 244107020102
- Kelas: TI-3E
- Mata Kuliah: Pemrograman Mobile
- Program Studi: D4 Teknik Informatika
- Jurusan: Teknologi Informasi

## Tujuan Pembelajaran

- Menjelaskan alur kandidat rilis hingga pengujian beta
- Menyiapkan versi aplikasi (`1.2.0+3`) dan Android App Bundle (AAB) bertanda tangan rilis untuk pengujian internal
- Mengonfigurasi Firebase Crashlytics dan Firebase Analytics non-sensitif untuk pengujian
- Meninjau sinyal rilis dan menentukan tindak lanjut berdasarkan bukti (`docs/release-report.md`)
- Menggunakan AI secara bertanggung jawab saat menganalisis log yang sudah disamarkan

## Pemetaan Langkah Codelab

| Langkah codelab | Penerapan di Campus Notify |
| --- | --- |
| 1. Memahami alur rilis & monitoring | Alur CI → kandidat rilis `1.2.0+3` → distribusi internal via Firebase App Distribution (alternatif privat tanpa Play Console) → pemantauan Crashlytics & Analytics → triage & keputusan rilis |
| 2. Menyiapkan kandidat rilis | `pubspec.yaml` dinaikkan ke `1.2.0+3`; `dart format`, `flutter analyze --fatal-infos`, dan 92/92 test lulus; upload keystore rilis dikonfigurasi via `android/key.properties` (gitignored); `app-release.aab` & `app-release.apk` dibangun dan diverifikasi SHA-256 + tanda tangan `CN=Singgih Wahyu Permana` |
| 3. Mendistribusikan pengujian internal | APK rilis `1.2.0 (3)` diunggah dan didistribusikan ke tester internal lewat `firebase appdistribution:distribute` (project `campus-notify-244107020102`, release ID `42eg3qnkpmbq0`) dengan catatan rilis dan dokumentasi keterbatasan vs Google Play Internal Testing |
| 4. Mengumpulkan crash & event Analytics | Menambahkan `firebase_crashlytics: ^5.4.1`, `firebase_analytics: ^12.6.1`, plugin Gradle `com.google.firebase.crashlytics:3.0.8`, handler `FlutterError.onError` & `PlatformDispatcher.instance.onError` di `lib/main.dart`, serta `FirebaseTelemetryService` dengan event non-sensitif `beta_feedback_sent` dan filter sanitasi PII |
| 5. Menguji telemetry & keputusan rilis | Dipasang & diuji pada emulator `Medium_Phone_API_37.0` (Android 17 / API 37): `beta_feedback_sent` terkirim HTTP 204, error non-fatal `BetaTelemetryCheckException` tersimpan, dan crash fatal uji terkirim ke DataTransport (`6B0EA7A2015600011CE070786F0CD2D3`, Mapping File ID `d4ac0a70f1794f87bd45169bd49eca83`, tanpa `userId`) |
| 6. Tugas, laporan rilis, & refleksi | Laporan lengkap di [`docs/release-report.md`](./docs/release-report.md), workflow CI Minggu 14 di [`.github/workflows/flutter-week14-ci.yml`](../.github/workflows/flutter-week14-ci.yml), serta jawaban refleksi di bawah |

## Praktikum & Bukti Pengujian

### 1. Kandidat Rilis & Verifikasi Artefak (`1.2.0+3`)

| Pemeriksaan / Artefak | Hasil Terverifikasi |
| --- | --- |
| `dart format --output=none --set-exit-if-changed .` | Lulus — 73 berkas, 0 perubahan |
| `flutter analyze --fatal-infos` | Lulus — `No issues found!` |
| `flutter test --coverage` | Lulus — **92 test passed**, coverage **71,1%** (`963/1355` baris) |
| GitHub Actions CI (`flutter-week14-ci.yml`) | Run [`46634939861`](https://github.com/eeswepe/244107020102-mobile-course/actions/runs/46634939861) pada commit `306b81e` (`v1.2.0-beta.1`) — **Sukses** (7m 39d, artefak `android-builds-week14`) |
| `app-release.aab` | 55.393.769 byte (52,8 MiB), SHA-256 `54e2e0a71b5fa6822b071275db1c98b04a4cd2f1bd35a5ad546818843ec93c5b`, signer `CN=Singgih Wahyu Permana` |
| `app-release.apk` | 54.772.608 byte (52,2 MiB), SHA-256 `117501dee74bc212bcc08a3741138b89d984f6f1e7216226a522d778d075c5b4`, `versionName=1.2.0`, `versionCode=3`, signer `CN=Singgih Wahyu Permana` |
| Firebase App Distribution | Release **`42eg3qnkpmbq0`** (`1.2.0 (3)`) terunggah, release notes ditambahkan, didistribusikan ke tester internal (`de***@gmail.com`) |

### 2. Pengujian Build Beta & Telemetry di Emulator Android 17

| Layar Login (Beta `1.2.0+3`) | Beranda & Kartu Monitoring Beta |
| :---: | :---: |
| <img src="screenshots/beta_login.png" alt="Layar login kandidat beta 1.2.0+3 di emulator Android 17" width="240"> | <img src="screenshots/beta_monitoring_home.png" alt="Kartu Monitoring Rilis Beta 1.2.0+3 dengan status Firebase aktif" width="240"> |

| Event Analytics `beta_feedback_sent` | Error Non-Fatal Crashlytics | Dialog Konfirmasi Crash Fatal |
| :---: | :---: | :---: |
| <img src="screenshots/beta_analytics_sent.png" alt="Konfirmasi event beta_feedback_sent terkirim ke Firebase Analytics" width="240"> | <img src="screenshots/beta_non_fatal_sent.png" alt="Konfirmasi error non-fatal terkirim ke Firebase Crashlytics" width="240"> | <img src="screenshots/beta_fatal_dialog.png" alt="Dialog konfirmasi sebelum memicu uji crash fatal pada perangkat uji" width="240"> |

Cuplikan log terverifikasi dari emulator (`adb logcat`, tanpa PII):

```text
V FA-SVC  : Logging event: origin=app,name=beta_feedback_sent,params=Bundle[{rating=helpful, screen_name=home, release_version=1.2.0+3}]
V FA-SVC  : Network upload successful with code, uploadAttempted: 204, true
D FirebaseCrashlytics: disk worker: log non-fatal event to persistence
D FirebaseCrashlytics: Sending report through Google DataTransport: 6B0EA7A2015600011CE070786F0CD2D3
D FirebaseCrashlytics: Mapping file ID is: d4ac0a70f1794f87bd45169bd49eca83
D FirebaseCrashlytics: No userId set for session 6B0EA7EF021900021CE070786F0CD2D3
```

## Cara Menjalankan

Pemeriksaan lokal sebelum rilis:

```bash
cd 14-week-14-deployment-monitoring
flutter pub get
dart format --output=none --set-exit-if-changed .
flutter analyze --fatal-infos
flutter test --coverage
flutter build appbundle --release
flutter build apk --release
```

Distribusi ke Firebase App Distribution (memerlukan sesi `firebase login` dan berkas lokal `android/app/google-services.json`):

```bash
firebase appdistribution:distribute \
  build/app/outputs/flutter-apk/app-release.apk \
  --app 1:692441386755:android:c49177aa4f36268586e336 \
  --testers "<email-tester>" \
  --release-notes "Kandidat beta v1.2.0+3"
```

Struktur hasil pengerjaan:

```text
.github/workflows/flutter-week14-ci.yml
14-week-14-deployment-monitoring/
  pubspec.yaml                                              (version: 1.2.0+3, firebase_crashlytics & firebase_analytics)
  android/settings.gradle.kts                               (com.google.firebase.crashlytics 3.0.8)
  android/app/build.gradle.kts                              (conditional Crashlytics plugin + local release signing)
  lib/main.dart                                             (FlutterError.onError & PlatformDispatcher.instance.onError)
  lib/core/telemetry/telemetry_service.dart                 (TelemetryService + sanitizeTelemetryParameters)
  lib/features/monitoring/presentation/widgets/beta_monitoring_card.dart
  test/telemetry_service_test.dart                          (7 unit & widget test telemetry + PII guard)
  docs/release-report.md                                    (laporan rilis beta, triage, keputusan, & audit AI)
  screenshots/
    beta_login.png
    beta_home_top.png
    beta_monitoring_home.png
    beta_analytics_sent.png
    beta_non_fatal_sent.png
    beta_fatal_dialog.png
  README.md
```

## Refleksi Praktikum

1. **Bukti apa yang diperlukan sebelum memperluas distribusi beta?**
   Sebelum memperluas distribusi dari internal beta ke kelompok lebih besar atau produksi, diperlukan bukti: (a) seluruh gerbang kualitas otomatis (`dart format`, `flutter analyze --fatal-infos`, seluruh unit/widget test, dan build release AAB bertanda tangan upload key) lulus pada commit bertag; (b) pengujian nyata pada beragam perangkat fisik dan versi OS Android untuk seluruh alur utama tanpa crash organik; (c) sinyal monitoring stabil selama periode observasi (crash-free users/sessions tinggi, tidak ada issue baru berseverity tinggi pada alur inti, mapping file Crashlytics terunggah sehingga stack trace terbaca); (d) fitur diagnostik/uji crash sudah dimatikan pada build produksi; dan (e) verifikasi kepatuhan privasi bahwa event Analytics serta log Crashlytics bebas PII/kredensial.

2. **Bagaimana Anda memutuskan untuk menahan atau melanjutkan rilis?**
   Keputusan diambil berbasis bukti kuantitatif dan dampak pengguna (bukan asumsi): bandingkan metrik crash-free users/sessions antarversi, jumlah pengguna terdampak, tingkat keparahan (apakah memblokir login, feed utama, atau keamanan sesi), serta reproduksi bug dari laporan tester yang dicocokkan dengan stack trace. Jika ada bug berseverity tinggi pada alur utama, kebocoran data/izin bermasalah, atau belum ada bukti cakupan perangkat yang memadai (seperti tombol uji crash yang masih aktif pada UI `1.2.0+3`), rilis ditahan (*hold*) untuk perluasan, distribusi bermasalah dihentikan/di-rollback, dan perbaikan dirilis dengan `versionCode` baru. Rilis dilanjutkan hanya jika seluruh kriteria keluar (*exit criteria*) terpenuhi.

3. **Data apa yang tidak perlu dikirim ke layanan monitoring?**
   Data pribadi (PII) dan rahasia tidak boleh dikirim ke Firebase Analytics, Crashlytics, maupun AI: alamat email, kata sandi, NIM/NIK, nomor telepon, isi pesan/teks bebas formulir feedback atau percakapan AI, access/refresh token, FCM token penuh, API key, header `Authorization`/cookie, URL privat dengan query sensitif, serta ID pengguna mentah yang dapat mengidentifikasi individu secara langsung. Monitoring cukup menerima nama aksi terstruktur (`beta_feedback_sent`), nama layar (`home`), kategori/bucket rating, versi build, dan stack trace ter-symbolicate.

## Referensi Pendukung

- [Modul Minggu 14 JTI Polinema: Deployment dan Monitoring](https://jti-polinema.github.io/flutter-codelab/14-minggu-14-deployment-monitoring/index.html#0)
- [Flutter: Build and release an Android app](https://docs.flutter.dev/deployment/android)
- [Google Play: Internal testing](https://support.google.com/googleplay/android-developer/answer/9845334)
- [Firebase Crashlytics for Flutter](https://firebase.google.com/docs/crashlytics/get-started?platform=flutter)
- [Firebase Analytics for Flutter](https://firebase.google.com/docs/analytics/get-started?platform=flutter)
- [Firebase App Distribution](https://firebase.google.com/docs/app-distribution/android/distribute-cli)
