# Security review Campus Notify

Audit membandingkan Campus Notify Minggu 14 dengan implementasi Minggu 15. Bukti memakai data sintetis, emulator Android milik pengembang, dan server TLS lokal. Penilaian mengikuti kategori pada [OWASP Mobile Top 10](https://owasp.org/projects/mobile-top-10/) serta acuan uji [OWASP MASTG](https://mas.owasp.org/MASTG/).

## Temuan dan verifikasi

| ID | Bukti awal dan cara memeriksa | Dampak dan kemungkinan | Mitigasi, bukti setelahnya, dan status |
| --- | --- | --- | --- |
| SEC-001 · M1/M3/M9 | `token_store.dart` versi awal menulis dua key secure storage berturut-turut. `mock_auth_source.dart` memasukkan email ke string token. `api_client.dart` menyimpan hasil refresh tanpa mengecek perubahan sesi selama menunggu. | Metadata identitas tersimpan di token demo, hasil refresh dapat datang setelah logout, dan operasi parsial bisa menyisakan data. Kemungkinan sedang, **risiko tinggi**. | Satu record pasangan token buram di secure storage. Token lawas dibuang pada restore awal. Generasi sesi dan antrean operasi mencegah refresh lama menghidupkan kembali sesi. Tes menahan refresh dengan `Completer` sampai logout. Uji emulator menulis dan membaca data sintetis melalui plugin native serta memeriksa penyimpanan sebelum dan sesudah logout. **Diperbaiki untuk klien.** |
| SEC-002 · M1/M6 | `main.dart` dan `telemetry_service.dart` meneruskan exception, reason, dan stack trace ke Crashlytics. `push_service.dart` mencatat ID pesan/rute dan menampilkan prefiks token. | Exception dan metadata push dapat membawa kredensial atau informasi pengguna ke sink. Kemungkinan sedang, **risiko tinggi**. | Kode diagnostik tetap menggantikan detail error. Analytics menerima nama dan nilai tetap. Log lokal hanya untuk debug. FCM melaporkan status umum. Koleksi native default mati dan izin periklanan dihapus saat manifest digabung. Tes menyuntikkan marker sintetis pada error, stack, reason, dan nama event dan memeriksa isi sink. **Diperbaiki untuk kode aplikasi.** |
| SEC-003 · M1/M5/M9 | `tool/run_emulator_checks.py` varian awal menyalurkan kunci live melalui file biasa di sandbox. Dua jalur transport AI sebelumnya mengizinkan redirect bawaan klien. | File uji dapat tertinggal jika proses berhenti. Redirect menambah risiko salah tujuan untuk header kunci dan media. Kemungkinan sedang, **risiko tinggi**. | Uji AI menggunakan respons fixture di dalam kode uji. Pada runtime pengguna memasukkan kunci terbatas melalui UI ke secure storage, sementara kedua request HTTPS ke Gemini menolak redirect. Tes merekam URL, header, dan kebijakan redirect serta memastikan isi error penyedia tidak tampil. **Diperbaiki untuk praktikum.** |
| SEC-004 · M3/M5/M8 | `USE_MOCK_API=false` sebelumnya mengganti adapter lokal dengan jaringan, sementara autentikasi tetap mock dan base URL dapat diganti. Manifest juga belum memiliki aturan jaringan eksplisit. | Klien dapat mengirim data demo atau token perangkat ke origin yang salah. Kemungkinan sedang, **risiko tinggi**. | Adapter kampus selalu lokal. Dio menolak skema/origin lain sebelum menambahkan header. Android menolak cleartext dan memakai trust anchor sistem. Implementasi pinning tersendiri menerima dua CA pada origin HTTPS yang ditetapkan. Tes socket loopback mencakup sukses, CA asing, hostname salah, dan redirect. **Diperbaiki untuk praktikum. Backend kampus masih terbuka di R-03.** |
| SEC-005 · M7/M8/M9 | Konfigurasi lama memakai debug signing sebagai fallback release. Android sudah mematikan backup umum, tetapi belum mengecualikan transfer perangkat secara eksplisit. Diagnostik crash beta tersaji pada UI release. | Artefak uji berpotensi terkirim sebagai rilis dan data sensitif terekspos dari saluran platform. Kemungkinan sedang, **risiko tinggi**. | Build standar tanpa keystore menghasilkan AAB tanpa tanda tangan. Lab signing harus dipilih eksplisit dan memberi ID aplikasi `.lab`. Release memakai obfuscation dan simbol terpisah. Transfer dan backup mengecualikan data aplikasi, `FLAG_SECURE` melindungi seluruh jendela Android release, dan tombol probe crash hanya muncul di debug. Verifikasi melalui APK, AAB, dan perangkat. **Diperbaiki untuk Android.** |
| SEC-006 · M2 | Versi Pub sudah terkunci. Workflow Minggu 14 menjalankan tes dan build, tetapi belum memeriksa secrets atau advisori sebagai langkah terpisah. | Dependensi atau materi sensitif bisa lolos sebelum rilis. Kemungkinan sedang, **risiko tinggi**. | Lockfile diperiksa oleh `flutter pub get --enforce-lockfile`. CI Minggu 15 menjalankan Gitleaks pada working tree dan riwayat modul serta OSV-Scanner pada lockfile. Versi tool dan checksum unduhan dipin. **Pemeriksaan diterapkan.** |

Lokasi awal dapat dibandingkan pada [proyek Minggu 14](../../14-week-14-deployment-monitoring/) dan perbaikannya pada [source Minggu 15](../lib/) serta [konfigurasi Android](../android/app/).

## Uji negatif dan regresi

| Pemeriksaan | Bukti |
| --- | --- |
| Sesi rusak, token lawas, dan refresh tiba setelah logout | `test/security_session_test.dart`, `test/auth_data_test.dart`, dan `test/auth_push_test.dart`. |
| 401, refresh sukses satu kali, refresh gagal, dan 403 | `test/auth_push_test.dart` memeriksa alur 401 simulasi dan logout. `test/ai_service_test.dart` memeriksa respons izin 403 dari fixture Gemini. Otorisasi lintas pengguna dan revokasi server tercatat sebagai R-03. |
| Data pribadi dalam error dan telemetry | `test/telemetry_service_test.dart` menguji marker mentah, data di luar allowlist, dan kondisi SDK nonaktif. |
| CA utama/cadangan, hostname salah, origin lain, dan redirect | `test/pinned_api_client_test.dart` menghasilkan CA dan sertifikat sementara dengan OpenSSL. Server TLS hanya mendengarkan pada loopback. `test/ai_service_test.dart` menguji kebijakan redirect/HTTPS pada request AI. |
| Secure storage Android, login, feed/detail, dan logout | `integration_test/app_test.dart` berjalan di emulator Android API 37. Nilai sintetis dibaca kembali melalui plugin, lalu diuji agar tidak muncul dalam XML penyimpanan dan tidak bisa dipulihkan setelah logout. |
| APK dan AAB | APK lab Android memakai `--obfuscate --split-debug-info`. Manifest dan isi arsip diperiksa. AAB standar dibangun tanpa kredensial signing lokal. |

`flutter analyze --fatal-infos` lulus. Suite unit/widget lulus 101 tes dengan cakupan 72,6% (1.023 dari 1.409 baris terukur). Dua tes integrasi storage dan alur utama serta dua tes integrasi AI lulus pada emulator Android 17/API 37. Emulator sempat mengalami crash grafis saat skenario rekaman warisan berjalan. Pengujian ulang memakai renderer software dan mencakup pemilih media, penjelasan persetujuan, pembatalan, streaming fixture, fallback, dan retry. Perekaman mikrofon tidak termasuk hasil lulus. iOS diperiksa melalui `Info.plist`. Pemeriksaan backup/transfer Android dilakukan pada konfigurasi dan manifest APK. Migrasi antarperangkat dan Firebase/Gemini live memerlukan verifikasi lanjutan.

### Bukti build dan rantai pasok

- `flutter pub get --enforce-lockfile` lulus. `flutter pub outdated` dan `flutter pub deps --style=compact` menunjukkan pembaruan yang tersedia. `dio` 5.11.1 (MIT), `flutter_secure_storage` 11.2.0 (BSD-3-Clause), dan `http` 1.6.0 dipertahankan. Versi ini memenuhi kebutuhan kontrol, berada di lockfile Pub, dan berhasil melewati pengujian. Peringatan Kotlin pada build menunjukkan plugin Firebase masih perlu ditinjau saat toolchain berikutnya dirilis.
- Gitleaks 8.30.1 mula-mula menandai string mirip JWT dari fixture test lama. Pemeriksaan kode mengonfirmasi nilainya sintetis dan fixture diganti dengan marker biasa. Pemindaian ulang source Week 15 tidak menemukan indikasi secret. Berkas konfigurasi Firebase milik proyek minggu lalu tidak disalin ke hasil akhir.
- OSV-Scanner 2.7.1 memindai 127 paket pada `pubspec.lock` dan tidak melaporkan advisori. Cakupan ini terbatas pada lockfile Dart. Workflow GitHub [Flutter Week 15 Security](../../.github/workflows/flutter-week15-security.yml) disiapkan dan belum dijalankan pada runner GitHub. [Cakupan OSV-Scanner](https://google.github.io/osv-scanner/supported-languages-and-lockfiles/)
- `apksigner verify` menerima APK laboratorium `1.3.0 (4)` dengan sertifikat Android Debug dan ID `id.ac.polinema.campus_notify.lab`. SHA-256 APK `d06e43b36e9b3334f0e0b29136b38c3a63e443272f502c831b1464fb2cd3166b`.
- Manifest APK akhir menunjukkan `allowBackup=false`, `usesCleartextTraffic=false`, konfigurasi TLS, dan aturan ekstraksi data. Build tidak bertanda `debuggable` dan izin advertising ID serta install-referrer sudah hilang. APK dipasang dan jendela release berhasil dibuka dengan flag `SECURE`. [Bukti tangkapan release](../screenshots/release-secure-window.png)
- AAB release build standar tidak bertanda tangan, sesuai verifikasi `jarsigner`. SHA-256 AAB `4f677cc0ab3eaa6b7a4e84b17cd6893ef571b7b91459787a6b425e3e4fd99bdf`. Simbol Dart dihasilkan di `build/symbols/` dan disimpan terpisah dari artefak.

### Pengelolaan sertifikat

Salinan app saat ini berjalan dengan mock kampus. `buildPinnedApiClient` diuji sebagai klien tersendiri untuk origin kampus yang dikuasai pengelola. CA primer dan cadangan diujikan sebagai trust anchor tanpa CA sistem tambahan pada klien tersebut. Verifikasi TLS dan hostname tetap diaktifkan oleh Dart. Saat backend tersedia, pemilik API menyiapkan dua CA publik untuk klien, menjaga private key di infrastruktur server, mengumumkan jadwal kedaluwarsa, dan menguji rolling update di staging. Distribusikan pasangan pin awal sebelum rotasi, pindahkan server ke jalur cadangan yang sudah dipercaya, lalu rilis set baru sebelum CA lama pensiun. Pihak ketiga tetap menggunakan TLS standar. [Dart SecurityContext](https://api.flutter.dev/flutter/dart-io/SecurityContext-class.html)

## AI Challenge dan koreksi

Prompt review yang dipakai oleh asisten selama pengerjaan praktikum:

```text
Berperan sebagai reviewer keamanan Flutter. Petakan konteks berikut ke OWASP
Mobile Top 10 (2024). Tulis hipotesis, dampak, bukti yang diperlukan, dan uji
negatif. Tandai apa yang harus diperiksa di kode dan dokumentasi paket.

Konteks yang disamarkan
- Adapter Dio memiliki simulasi 401. Sumber autentikasi demo mengembalikan
  dua string token dan menulisnya dengan dua operasi secure storage.
- Telemetry menyaring sebagian field event. Jalur crash meneruskan
  exception dan stack dari pemanggil.
- Pengujian AI live dapat menaruh kunci sementara pada file biasa.
```

| Hipotesis AI | Verifikasi dan keputusan |
| --- | --- |
| M9 memerlukan migrasi dari SharedPreferences biasa. | **Ditolak.** Kode awal sudah memakai `FlutterSecureStorage` 11.2.0. Temuan yang sah ialah pasangan yang ditulis terpisah dan bentuk token yang mengandung email. Opsi `encryptedSharedPreferences: true` dari cuplikan lama tidak digunakan karena API versi ini memakai skema bawaan yang lebih baru. |
| M1/M6 muncul karena penyaringan event belum mencakup jalur exception. | **Diterima.** Jalur framework, platform, non-fatal, dan FCM dibaca ulang. Refactoring memakai allowlist kode dan nilai tetap. Tes sink menerima kode saja saat error sintetis mencoba membawa data lain. |
| Terapkan pinning pada setiap domain, termasuk Gemini dan Firebase. | **Ditolak.** Tim kampus tidak mengendalikan rotasi CA penyedia. Latihan pinning dilakukan pada jaringan lokal dengan CA primer/cadangan dan penolakan hostname salah. |
| Kunci file sementara aman karena tinggal di sandbox debug. | **Ditolak.** Interupsi pengujian dapat menyisakan file. Pengujian diganti dengan fixture dan kunci runtime tersedia melalui dialog pengguna yang terhubung ke secure storage. |

Pemeriksaan manual juga menemukan debug signing fallback dan izin advertising ID dari manifest gabungan. Kedua temuan ini berada di luar potongan prompt awal. [flutter_secure_storage 11.2.0](https://pub.dev/packages/flutter_secure_storage/versions/11.2.0)
