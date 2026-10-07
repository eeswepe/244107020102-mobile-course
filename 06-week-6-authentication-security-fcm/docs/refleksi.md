# Refleksi Minggu 6

## 1. Mengapa Refresh Token Tidak Boleh Disimpan di SharedPreferences?

Menurut saya, masalah utamanya adalah sifat data yang disimpan. SharedPreferences
menyimpan nilainya sebagai berkas biasa di penyimpanan internal aplikasi, dan
pada perangkat yang sudah di-root atau lewat backup yang tidak terenkripsi,
isinya bisa dibaca. Access token berumur pendek, jadi kebocorannya terbatas
oleh waktu. Refresh token berbeda: ia berumur panjang, sering sampai berhari
atau berminggu-minggu, dan justru dirancang untuk menukar dirinya sendiri
menjadi access token baru tanpa kata sandi.

Kalau refresh token bocor, penyerang tidak perlu tahu kata sandi pengguna.
Dia cukup memakai token itu untuk meminta access token baru, berulang kali,
selama masa berlakunya belum habis. Pemilik akun tidak akan melihat apa pun
yang mencurigakan, karena tidak ada proses login yang terjadi. Yang lebih
buruk, pada banyak backend refresh token hanya bisa dicabut dengan logout di
perangkat yang sah, sehingga penyerang bisa bertahan lebih lama daripada sesi
normal.

Karena itu pada project ini refresh token disimpan di
`flutter_secure_storage`, yang di Android memakai Keystore dan di iOS memakai
Keychain. Nilainya dienkripsi dengan kunci yang terikat pada perangkat dan
aplikasi, sehingga berkas yang dicuri pun tidak langsung bisa dipakai. Saya
juga memastikan token tidak pernah muncul utuh di layar maupun log: kelas
`TokenStore` menyediakan `mask()` yang memotongnya, dan UI hanya menampilkan
bentuk terpotong itu.

## 2. Apa yang Rusak Bila `onTokenRefresh` Diabaikan Selama Satu Semester?

Registration token FCM tidak permanen. Token bisa berubah ketika aplikasi
diinstal ulang, ketika data aplikasi dibersihkan, ketika aplikasi dipulihkan
di perangkat baru, dan kadang ketika Google merotasi token untuk alasan
keamanan. Kalau `onTokenRefresh` tidak dipasang, backend akan terus menyimpan
token lama.

Akibatnya bukan error yang terlihat jelas, melainkan notifikasi yang diam-diam
berhenti sampai. Selama satu semester, mahasiswa yang pernah menginstal ulang
aplikasi atau berganti perangkat tidak akan menerima pengumuman apa pun,
sementara dari sisi backend semuanya tampak normal: token tersimpan, tidak ada
error pengiriman yang mencolok. Kegagalan seperti ini paling sulit dilacak
karena tidak ada yang rusak di kode, hanya ada data yang basi.

Pada project ini listener itu ada di `PushService.initToken`, dan setiap token
baru dikirim ulang ke `POST /devices`. Saya sengaja tidak hanya mencetaknya ke
log, karena mencetak token tidak memperbaiki apa pun — backend tetap tidak
tahu ada token baru. Untuk menguji bagian ini, `MockCampusApi` mencatat
permintaan terakhir yang diterima, sehingga pengiriman token bisa dibuktikan
tanpa backend sungguhan.

## 3. Kapan Memakai Topik dan Kapan Memakai Token Perangkat?

Aturan yang saya pakai: topik untuk siaran, token untuk pesan personal.
Topik cocok ketika isi pesan sama untuk semua penerima dan penerimanya
banyak. Contohnya pengumuman jadwal kuliah yang berubah untuk satu angkatan,
informasi pemadaman listrik di gedung, atau pengumuman kegiatan UKM. Pada
project ini topik `pengumuman-kampus` dipakai untuk itu, dan langganannya
dilakukan sekali saat aplikasi pertama dibuka.

Token perangkat dipakai ketika pesan hanya boleh dibaca satu orang. Contohnya
nilai ujian yang baru keluar, tagihan UKT dengan nominalnya, atau hasil
verifikasi berkas milik satu mahasiswa. Mengirim hal seperti itu ke topik
berarti seluruh pelanggan topik menerima data orang lain. Selain itu, topik
tidak cocok untuk pesan yang perlu status terkirim per perangkat, karena kita
tidak tahu perangkat mana yang sudah menerima.

Praktisnya, aplikasi nyata memakai keduanya sekaligus. Di project ini
`POST /devices` sudah menyiapkan jalur token perangkat, sementara topik dipakai
untuk broadcast. Yang perlu diingat, langganan topik tidak menjamin notifikasi
tampil: izin notifikasi tetap harus diberikan, dan kalau ditolak, langganan
tetap berhasil tetapi tidak ada banner yang muncul.

## 4. Bagian Mana dari Draf AI yang Saya Tolak atau Perbaiki?

Saya memakai prompt AI Challenge untuk membuat draf `PushService`, lalu
memeriksanya. Dua klaim AI terbukti benar dan saya terima tanpa perubahan:
handler background harus fungsi top-level, dan handler itu wajib memakai
`@pragma('vm:entry-point')`. Keduanya saya konfirmasi langsung di contoh resmi
paket `firebase_messaging`, bukan hanya dari ingatan.

Ada satu bagian yang AI benar dan justru saya yang salah. AI memanggil
`Firebase.initializeApp()` di dalam handler background. Draf pertama saya tidak
memanggilnya, karena saya menganggap init di `main()` sudah cukup. Ternyata
handler berjalan di isolate terpisah yang tidak mewarisi inisialisasi itu.
Saya perbaiki.

Yang paling penting: bagian yang tidak bisa diandalkan dari draf AI adalah
rantai eksekusi deep link. AI menyimpan payload klik banner ke sebuah variabel,
tetapi variabel itu hanya dibaca di jalur terminated. Akibatnya klik banner
saat aplikasi foreground tidak melakukan apa pun. Bug ini tidak terlihat dari
membaca kode, tidak ditangkap `flutter analyze`, dan tidak akan tertangkap unit
test mana pun karena letaknya di integrasi plugin dengan router. Saya baru
menemukannya setelah benar-benar mengirim notifikasi dan mengetuk bannernya di
emulator.

Saya perbaiki dengan meneruskan payload lewat stream yang didengarkan router,
dan menambahkan pemeriksaan `getNotificationAppLaunchDetails()` untuk kasus
aplikasi dibuka dari notifikasi lokal. Dua perubahan itu membuat ketiga app
state berfungsi.

Selain itu saya menolak satu hal: draf AI memakai `data['route']` apa adanya.
Saya menambahkan penyaringan lewat `routeFromMessage`, karena payload dari luar
tidak boleh bisa mengarahkan aplikasi ke halaman sembarangan. Saya juga tidak
memverifikasi klaim AI soal iOS (APNs token, `content-available`) karena seluruh
pengujian hanya di Android; klaim itu tidak saya jadikan dasar keputusan.

Pelajaran yang saya ambil: untuk FCM, kode yang benar secara sintaks dan lulus
analisis belum membuktikan apa pun. Yang membuktikan adalah mengirim pesan
sungguhan dan mengetuknya di tiga kondisi aplikasi yang berbeda.
