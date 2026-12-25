# Threat model Campus Notify

Campus Notify 1.3.0+4 menampilkan pengumuman kampus, mendemonstrasikan sesi dan FCM, serta menyediakan bantuan AI untuk teks, gambar, dan suara. Model ini mencakup klien Flutter dan konfigurasi mobile. API kampus dan autentikasi dalam aplikasi berjalan sebagai simulasi lokal. Firebase dan Google Gemini adalah layanan pihak ketiga yang opsional.

## Batas kepercayaan dan inventaris

| Alur | Data dan batas |
| --- | --- |
| Login dan sesi | Form menerima email dan kata sandi sintetis. Auth lokal memeriksa format, lalu menyerahkan pasangan token buram ke penyimpanan yang dilindungi Keystore/Keychain. Sesi ditampilkan oleh router berdasarkan status lokal. |
| API kampus | Dio menyelesaikan `GET /profile` dan `POST /devices` melalui adapter di proses aplikasi. Feed dan detail memakai data pengumuman fixture melalui repository. |
| AI | Jika pengguna memasang kunci, aplikasi dapat mengirim teks dan media yang telah disetujui ke Google Gemini melalui HTTPS. Kunci berada di secure storage. Chat dan cache jawaban berada di memori. Kuota demo berupa penghitung lokal. Rekaman sementara dihapus setelah selesai atau batal. |
| Push dan telemetry | Jika Firebase dikonfigurasi, FCM mendapatkan token perangkat setelah sesi masuk dan izin diberikan. Navigasi hanya menerima rute pengumuman dengan ID tervalidasi. Telemetry bersifat opt-in pada build. Bila aktif, SDK Firebase memproses sinyal diagnostik dan metadata perangkat. |
| Platform dan build | Android memakai internet, notifikasi, dan mikrofon saat digunakan. Pemilih OS memberi akses ke gambar pilihan. iOS mendeklarasikan alasan akses kamera, galeri, dan mikrofon. Kunci signing hanya disediakan di lingkungan build. |

Pelaku yang dipertimbangkan meliputi pemegang perangkat yang dipinjam atau hilang, pengamat jaringan, pengguna yang melampaui haknya, pihak yang memperoleh log, dan pemasok dependensi yang terkompromi. Permukaan utama meliputi penyimpanan native, backup, notifikasi, integrasi layanan pihak ketiga, dan build rilis.

## Risiko awal

Kemungkinan rendah, sedang, atau tinggi dipadukan dengan besarnya dampak. Dampak tinggi dengan kemungkinan sedang atau tinggi diprioritaskan sebagai risiko tinggi. Dampak rendah dengan kemungkinan rendah diklasifikasikan rendah. Kombinasi lain dinilai sedang berdasarkan paparan.

| Aset | Ancaman | Kontrol sebelum Minggu 15 | Kemungkinan × dampak → risiko awal | OWASP 2024 |
| --- | --- | --- | --- | --- |
| **Sesi dan kredensial pengguna** | Token demo memuat email, penulisan dua nilai bisa terputus, dan refresh lama dapat bersaing dengan logout. | Secure storage, router sesi, penanganan 401. | Sedang × tinggi → tinggi | M1, M3, M9 |
| **Konten privat dalam teks, gambar, dan audio AI** | Teks bebas atau media mengandung identitas, cache hidup terlalu lama, serta detail error mengalir ke log. | Validasi teks, preview/persetujuan media, cache memori, penghapusan rekaman normal. | Sedang × tinggi → tinggi | M4, M6, M9 |
| **Kunci Gemini dan batas kuota** | Test lama meminta kunci melalui file biasa dan klien dapat mengikuti redirect. | Kunci BYOK di secure storage dan dikirim dalam header HTTPS. | Sedang × tinggi → tinggi | M1, M5, M9 |
| Kredensial signing dan integritas rilis | Build release otomatis menggunakan debug signing tanpa konfigurasi signing. | Keystore lokal diabaikan oleh Git saat tersedia. | Sedang × tinggi → tinggi | M7, M8 |
| Token FCM dan metadata push | Fragmen token, ID pesan, atau rute tercatat di UI/log. Payload notifikasi dapat terlihat pada layar kunci. | Rute sudah dibatasi ke detail pengumuman. | Sedang × sedang → sedang | M4, M6 |
| Diagnostik dan Analytics | Exception, reason, stack trace atau atribut bebas membawa data ke log atau Firebase. | Penyaringan sebagian parameter event pada versi beta. | Sedang × tinggi → tinggi | M1, M6 |
| Komunikasi dan akses objek kampus | Konfigurasi dapat mengarah ke jaringan sementara identitas masih berasal dari login mock. | URL nominal HTTPS dan refresh demo. | Sedang × tinggi → tinggi | M3, M5 |
| Dependensi dan toolchain | Paket rentan, sumber berubah, atau proses build memakai artefak yang tidak diverifikasi. | Versi dan checksum Pub tercatat di lockfile. | Sedang × tinggi → tinggi | M2 |
| Materi kriptografis di perangkat | Perangkat terkompromi dapat membaca kredensial saat aplikasi menggunakannya. | Keystore/Keychain melalui plugin, TLS platform. | Rendah × tinggi → sedang | M10 |

Kategori mengikuti [OWASP Mobile Top 10 (2024)](https://owasp.org/projects/mobile-top-10/) dan kontrol diverifikasi dengan acuan [OWASP MASVS](https://mas.owasp.org/MASVS/).

## Klasifikasi dan retensi

| Klasifikasi | Data | Tujuan dan masa simpan |
| --- | --- | --- |
| Publik | Judul dan isi pengumuman yang memang dipublikasikan | Fixture lokal. Notifikasi hanya boleh berisi materi publik selama topik bersifat publik. |
| Internal | Penghitung AI harian, status perangkat, versi build, kategori feedback | Penghitung ditimpa pada pemakaian di hari berikutnya. Event opsional membawa nilai tetap dan retensi cloud harus ditetapkan pemilik proyek sebelum produksi. |
| Konfidensial | Teks percakapan, gambar dan audio | Percakapan lokal berada di memori. Cache sesi memiliki masa pakai 10 menit dan batas 30 entri. Audio temporer dihapus pada akhir alur normal. Pengiriman media memerlukan konfirmasi. |
| Terbatas | Access token, refresh token, kunci Gemini, token FCM, keystore | Sesi lokal dihapus saat logout atau refresh gagal. Kunci BYOK dihapus melalui pengaturan AI. Token perangkat tetap tanggung jawab siklus hidup FCM. Keystore ada di lingkungan build dengan akses terbatas. |

Persetujuan saat mengirim media menjelaskan tujuan dan penerima. Risikonya tetap mencakup isi yang luput dari penyaringan dan retensi pihak ketiga. Untuk implementasi kampus, pengelola layanan perlu menentukan peran pengendali/prosesor, dasar pemrosesan, tujuan, retensi, hak penghapusan, dan penanganan insiden sesuai kebijakan institusi serta regulasi. [UU No. 27 Tahun 2022](https://peraturan.bpk.go.id/Details/229798/uu-no-27-tahun-2022)

## Mini Project / Industry Challenge

- Aset terpenting adalah sesi pengguna, konten privat AI, dan kunci Gemini. Dampaknya meliputi penyalahgunaan akses, paparan data yang sulit ditarik kembali, dan biaya kuota.
- Dua kontrol wajib sebelum pengguna kampus dilibatkan adalah autentikasi dan otorisasi objek di backend nyata dengan refresh yang dapat dicabut, serta persetujuan media dan telemetry dengan daftar field tetap.
- Dua risiko yang diterima untuk pilot laboratorium ialah perangkat yang sudah terkompromi dan perubahan sertifikat layanan pihak ketiga tanpa pin aplikasi. Batas pilot dan keputusan terperinci ada di [risk register](risk-register.md).
- Hari 1 mendata aset dan kontrol. Hari 2–3 menguji sesi, redirect, redaksi, dan runtime Android. Hari 4 memverifikasi signing, manifest, dan dependensi. Hari 5 meninjau bukti dan menahan perluasan distribusi sampai otorisasi backend dan kebijakan data selesai.
- Login ulang satu kali mengurangi kenyamanan tetapi menghapus token lawas yang membawa email. Pinning menambah pekerjaan rotasi sertifikat, sehingga latihan memakai dua CA lokal dan layanan pihak ketiga memakai TLS standar. Pelaporan hanya dengan kode tetap memudahkan redaksi tetapi mengurangi ketepatan triase.
