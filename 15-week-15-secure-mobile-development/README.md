# Minggu 15 · Secure Mobile Development

Praktikum ini mengeraskan Campus Notify 1.3.0+4 dari Minggu 14. Tujuannya menghubungkan ancaman pada aplikasi mobile dengan kontrol yang dapat diuji, mulai dari siklus hidup sesi dan secrets hingga jaringan, privasi, dan artefak rilis. Ruang lingkupnya meliputi kode Flutter, konfigurasi Android/iOS, dependensi, dan layanan opsional Firebase serta Gemini. [Codelab Minggu 15](https://jti-polinema.github.io/flutter-codelab/15-minggu-15-secure-mobile-development/index.html#0)

## Hasil praktikum

| Materi | Penerapan |
| --- | --- |
| OWASP Mobile Top 10 dan threat modeling | Inventaris endpoint, permission dan data, sembilan aset, risiko awal, dan skenario industri. [Threat model](docs/threat-model.md) |
| Secure storage dan secrets | Pasangan token disimpan dalam satu record. Logout dan refresh tidak saling menghidupkan kembali sesi. Kunci Gemini diisi saat runtime dan disimpan melalui Keystore/Keychain. |
| Keamanan API dan certificate pinning | API kampus terisolasi sebagai simulasi lokal. Android menolak cleartext. Klien pinning untuk origin terkendali diverifikasi dengan CA primer, cadangan, dan CA asing pada server TLS lokal. |
| Hardening build dan rantai pasok | Build release non-debuggable, proteksi backup/transfer, obfuscation dengan simbol terpisah, signing lab eksplisit, audit lockfile dan Gitleaks. |
| Privasi dan minimisasi | Telemetry opsional, field event diizinkan secara eksplisit, error dan status FCM diringkas, izin advertising ID dibuang, dan jendela release Android memakai `FLAG_SECURE`. |
| Review, verifikasi, dan AI Challenge | Enam temuan sebelum/sesudah, uji negatif, audit prompt AI, dan bukti pengujian lokal. [Security review](docs/security-review.md) |
| Refleksi dan sign-off | Dua risiko diterima khusus praktikum. Backend dan otorisasi yang sesungguhnya menjadi syarat produksi. [Risk register](docs/risk-register.md) |

## Menjalankan dan memverifikasi

Gunakan Flutter 3.50.1, Android SDK, dan OpenSSL untuk uji TLS lokal. Gunakan akun demo sintetis dengan format email valid dan kata sandi minimal enam karakter. Sesi yang dibuat oleh versi lama akan meminta login ulang agar token yang memuat email dibuang.

```bash
cd 15-week-15-secure-mobile-development
flutter pub get --enforce-lockfile
dart format --output=none --set-exit-if-changed lib test integration_test test_driver
flutter analyze --fatal-infos
flutter test --coverage
flutter run
```

Pada emulator `emulator-5554`, skrip berikut menjalankan uji storage dan alur login, feed, detail, serta logout. Tangkapan layar debug hanya menampilkan data sintetis yang sudah diperiksa.

```bash
python3 tool/run_app_test.py
python3 tool/run_emulator_checks.py
```

### Build Android

```bash
CAMPUS_LAB_SIGNING=1 flutter build apk --release --obfuscate \
  --split-debug-info=build/symbols/apk
flutter build appbundle --release --obfuscate \
  --split-debug-info=build/symbols/aab
```

APK lab memakai kunci debug secara eksplisit dan paket `id.ac.polinema.campus_notify.lab`. Untuk distribusi resmi, abaikan variabel lab dan sediakan `android/key.properties` dari lingkungan build dengan `storeFile`, `storePassword`, `keyAlias`, dan `keyPassword` yang sah. AAB standar tanpa file tersebut dibuat tanpa signature. Simpan simbol per versi di penyimpanan terbatas untuk simbolikasi. [Flutter obfuscation](https://docs.flutter.dev/deployment/obfuscate)

Firebase bersifat opsional. Jika diperlukan, sediakan `android/app/google-services.json` atau konfigurasi iOS lokal untuk ID aplikasi yang sesuai. Koleksi telemetry default mati dan dikendalikan oleh `ENABLE_TELEMETRY` saat build. `GEMINI_MODEL` dapat diatur dengan `--dart-define` sebagai konfigurasi publik. Masukkan kunci Gemini milik pengguna pada dialog pengaturan AI di perangkat. Rahasia layanan institusi harus dikelola di backend.

## Bukti Android

| Validasi login | Setelah logout | Feed pengumuman | Detail pengumuman |
| :---: | :---: | :---: | :---: |
| <img src="screenshots/login_invalid.png" alt="Form login menampilkan kesalahan validasi" width="180"> | <img src="screenshots/logout.png" alt="Aplikasi kembali ke layar login setelah logout" width="180"> | <img src="screenshots/home_feed.png" alt="Daftar pengumuman kampus sintetis" width="180"> | <img src="screenshots/announcement_detail.png" alt="Detail pengumuman kampus sintetis" width="180"> |

| Dialog kunci Gemini | Pemilih gambar | Proteksi layar release |
| :---: | :---: | :---: |
| <img src="screenshots/04_api_settings.png" alt="Dialog pengaturan Gemini dengan kolom kunci kosong" width="180"> | <img src="screenshots/06_image_sources.png" alt="Pemilih sumber gambar untuk OCR dan deskripsi" width="180"> | <img src="screenshots/release-secure-window.png" alt="Tangkapan layar release berwarna hitam karena dilindungi FLAG_SECURE" width="180"> |

APK lab berhasil dipasang dan dibuka pada emulator Android API 37. Tangkapan layar release tampak hitam karena Android memblokirnya. Pemeriksaan `dumpsys window` mengonfirmasi flag `SECURE` pada jendela Campus Notify.

Sebanyak 101 tes unit/widget dan 4 tes integrasi Android lulus. Uji TLS positif dan negatif memakai server lokal pada host. Integrasi AI memakai fixture HTTP. Firebase/Gemini live, perekaman mikrofon, dan iOS berada di luar verifikasi runtime ini.

## Refleksi

1. Risiko paling berdampak adalah sesi yang dapat muncul kembali setelah logout dan potensi kebocoran data melalui diagnostik, karena keduanya melangkahi tindakan pengguna untuk melindungi data.
2. Kontrol yang diprioritaskan adalah penulisan pasangan token dalam satu operasi, penghapusan saat sesi berakhir, penolakan origin/redirect, dan telemetry dengan nilai tetap. Otorisasi per objek di server tetap menjadi syarat sebelum data kampus dipakai.
3. Saran AI untuk mengganti SharedPreferences biasa ditolak setelah menemukan plugin secure storage yang sudah terpasang. Saran mem-pin semua domain juga ditolak karena tim tidak mengendalikan sertifikat pihak ketiga.
4. Risiko perangkat terkompromi dan ketergantungan pada TLS standar pihak ketiga diterima untuk praktikum berskala kecil. Data uji sintetis dan pembatasan ke lingkungan lab membatasi dampaknya.

## Struktur proyek

```text
lib/
├── core/                  # failure, format, telemetry (event dan field diizinkan eksplisit)
├── app/                   # router, providers, session_expiry, klien API
│   └── data/              # api_client, pinned_api_client, failure_mapper, adapter kampus lokal
└── features/
    ├── auth/              # login, token_store (secure storage), validasi
    ├── announcements/     # feed dan detail pengumuman
    ├── ai_chat/           # chat, OCR, STT, dialog kunci Gemini (BYOK)
    ├── push/              # FCM dan registrasi perangkat
    └── monitoring/        # kartu monitoring beta
docs/                      # threat model, security review, risk register
test/ integration_test/    # tes unit/widget dan integrasi Android
tool/                      # skrip emulator dan profiling
android/ ios/              # konfigurasi platform (network security, backup, Info.plist)
```

Arsitektur mengikuti Clean Architecture per fitur (`data` / `domain` / `presentation`) dengan Riverpod untuk state.

## Ringkasan temuan keamanan

| ID | Kategori | Temuan | Perbaikan |
| --- | --- | --- | --- |
| SEC-001 | M1/M3/M9 | Token ditulis ke dua key dan memuat email. Refresh dapat menghidupkan kembali sesi setelah logout. | Satu record token buram, generasi sesi, dan antrean operasi. |
| SEC-002 | M1/M6 | Exception dan metadata push diteruskan ke Crashlytics dan log. | Kode diagnostik tetap, event bernilai tetap, dan izin advertising ID dihapus. |
| SEC-003 | M1/M5/M9 | Kunci live melewati file uji dan transport AI mengikuti redirect. | Fixture di kode uji, kunci hanya via secure storage, redirect ditolak. |
| SEC-004 | M3/M5/M8 | Base URL dapat diganti dan tidak ada aturan jaringan eksplisit. | Adapter lokal, validasi origin, cleartext ditolak, dan pinning dua CA. |
| SEC-005 | M7/M8/M9 | Fallback debug signing, transfer data perangkat, dan diagnostik crash di UI release. | AAB tanpa signature secara default, lab signing eksplisit, `FLAG_SECURE`, obfuscation. |
| SEC-006 | M2 | Tidak ada pemindaian secrets dan advisori di CI. | Gitleaks dan OSV-Scanner dengan versi dan checksum dipin. |

Detail bukti sebelum/sesudah ada di [Security review](docs/security-review.md).

## Pengujian

| Jenis | Cakupan | Hasil |
| --- | --- | --- |
| Unit/widget | Login dan validasi, token store, sesi dan refresh, pinning TLS (sukses, CA asing, hostname salah, redirect), telemetry, AI chat, feed, router | 101 tes lulus |
| Integrasi Android | Alur login, feed, detail, logout, dan storage native di emulator | 4 tes lulus |
| Coverage | `flutter test --coverage` | 1023 dari 1409 baris (sekitar 72,6%) |
| Pemindaian | Gitleaks 8.30.1 dan OSV-Scanner 2.7.1 (127 paket) | Tidak ada secret atau advisori |

## Batasan dan risiko sisa

- Workflow [Flutter Week 15 Security](../.github/workflows/flutter-week15-security.yml) belum dijalankan di runner GitHub.
- Perekaman mikrofon, Firebase/Gemini live, dan iOS pada perangkat nyata belum diverifikasi.
- Autentikasi masih mock. Backend dengan otorisasi per objek menjadi syarat produksi (R-03).
- Delapan risiko sisa (R-01 sampai R-08) beserta pemilik dan pemicu peninjauan ada di [Risk register](docs/risk-register.md).
