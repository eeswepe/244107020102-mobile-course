# Refleksi Minggu 5

## 1. Mengapa Daftar Catatan Tidak Boleh Disimpan di SharedPreferences?

Menurut saya, SharedPreferences memang dirancang untuk nilai tunggal, bukan
untuk koleksi. Menyimpan daftar catatan di sana berarti seluruh daftar
diserialisasi menjadi satu string lalu ditulis ulang setiap kali ada
perubahan. Setiap penambahan atau penghapusan catatan memaksa aplikasi
membaca, mengubah, dan menulis ulang seluruh koleksi.

Yang rusak kalau aturan ini dilanggar ada beberapa. Pertama, tidak ada query:
mengurutkan berdasarkan `updated_at`, menghitung catatan `dirty`, atau
memfilter catatan tertentu harus dilakukan manual di Dart setelah seluruh
data dimuat ke memori. Kedua, tidak ada transaksi, sehingga kegagalan di
tengah proses tulis bisa meninggalkan data yang setengah tersimpan. Ketiga,
skala: pada ratusan atau ribuan catatan, biaya baca-tulis seluruh koleksi
tumbuh terus dan waktu buka aplikasi ikut melambat. Keempat, pencarian teks
tidak mungkin dilakukan secara efisien.

Pada project ini daftar catatan disimpan di SQLite, sehingga pengurutan
(`ORDER BY updated_at DESC`) dan penghitungan antrean sync (`SELECT COUNT(*)
WHERE dirty = 1`) dikerjakan database. SharedPreferences hanya dipakai untuk
dua nilai skalar: `dark_mode` dan `last_opened_at`.

## 2. Kapan Cache-First Cukup, dan Kapan Butuh Strategi Lain?

Cache-first cukup ketika data yang dibaca tidak berubah cepat dan tampilan
yang agak tertinggal masih dapat diterima. Daftar post contohnya: menampilkan
cache lama satu atau dua detik sebelum data jaringan datang tidak
menimbulkan kerugian. Yang penting bagi pengguna adalah layar tidak kosong
saat offline. Pada project ini alurnya adalah membaca `cached_posts` lebih
dulu, menampilkan seketika, lalu me-refresh di background dan menyimpan
hasilnya.

Cache-first menjadi tidak tepat ketika kesalahan menampilkan data lama punya
konsekuensi nyata. Untuk data seperti harga saham, saldo dompet, atau status
pembayaran, menunjukkan angka lama bisa membuat pengguna mengambil keputusan
yang salah. Di situ network-first atau bahkan network-only lebih tepat:
tampilkan loading, ambil data terbaru, dan baru gunakan cache sebagai
lapisan kegagalan. Kompromi yang umum adalah stale-while-revalidate dengan
batas umur: cache dipakai bila usianya masih di bawah ambang tertentu,
selebihnya wajib menunggu jaringan.

Konsekuensinya, pada aplikasi nyata satu aplikasi bisa memakai beberapa
strategi sekaligus. Di project ini saya sudah menyiapkan `cached_at` pada
tabel cache justru agar ambang umur seperti itu bisa ditambahkan tanpa
mengubah skema.

## 3. Bagaimana Dirty Flag Berubah Menjadi Antrean Sync Tanpa Memblokir UI?

Dirty flag membuat penulisan lokal tidak perlu menunggu server. Saat pengguna
menambah atau mengubah catatan, repository langsung menulis ke SQLite dengan
`dirty = 1` dan mengembalikan hasilnya. UI sudah bisa menampilkan catatan itu
seketika, walaupun belum ada satu byte pun yang terkirim. Sinkronisasi
dijalankan terpisah, dan jumlah catatan `dirty` dipakai sebagai indikator
antrean — itulah angka yang muncul pada badge di AppBar.

Setelah jaringan tersedia, `syncNotes` membaca jumlah catatan kotor,
mengirimnya (pada codelab ini disimulasikan dengan delay satu detik), lalu
memanggil `markAllSynced` yang mengubah `dirty` menjadi 0. Karena state
daftar catatan diambil ulang dari repository setelah sync selesai, badge
langsung ikut berubah tanpa refresh manual. UI tidak pernah menunggu proses
ini; ia hanya menampilkan hasil akhirnya.

Antrean terpisah berupa tabel outbox menjadi perlu ketika urutan operasi
harus dipertahankan atau ketika operasi tidak bisa diringkas menjadi satu
flag. Contohnya: pengguna menambah catatan, mengubahnya dua kali, lalu
menghapusnya saat offline. Dengan satu flag `dirty`, server hanya tahu bahwa
"ada sesuatu yang berubah". Kalau yang diinginkan adalah memutar ulang
riwayat itu secara persis, atau kalau ada beberapa jenis operasi yang harus
dikirim berurutan (buat lalu tambah lampiran), maka setiap operasi perlu
barisnya sendiri di tabel outbox, lengkap dengan status dan jumlah percobaan.
Tabel outbox juga menjadi jawaban ketika konflik perlu diselesaikan per
operasi, bukan per baris data.

## 4. Bagian Mana dari Rekomendasi AI yang Saya Tolak?

Saya memakai prompt AI Challenge untuk membandingkan SharedPreferences, Hive,
sqflite, dan Drift. Rekomendasi untuk preferensi saya terima: SharedPreferences
untuk tema dan waktu terakhir dibuka. Untuk catatan, AI merekomendasikan Drift
dan saya memilih tetap memakai sqflite.

Alasannya bukan karena Drift buruk. Drift memang lebih unggul pada reaktivitas
stream dan type-safety, dan saya mencatat keunggulan itu. Yang membuat saya
menolak adalah konteks project ini: jobsheet menetapkan sqflite sebagai jalur
praktikum, kebutuhannya masih satu tabel dengan urutan sederhana, dan saya
ingin `flutter analyze` serta `flutter test` tetap satu langkah tanpa codegen
`build_runner`. Saya juga sudah memverifikasi sendiri bahwa lapisan sqflite di
project ini hanya 173 baris untuk satu tabel, sehingga biaya boilerplate-nya
masih terkendali.

Dua temuan dari verifikasi mengubah keputusan saya. Pertama, unit test sqflite
gagal dengan `Bad state: databaseFactory not initialized`, yang membuktikan
bahwa test tidak bisa menyentuh database sungguhan tanpa FFI. Karena itu saya
mendesain seluruh test memakai `FakeNoteRepository` dan membuat repository
menerima `openDb` sebagai parameter. Kedua, paket `hive` yang direferensikan
codelab sudah tidak menerima rilis sejak 2022, sehingga "alternatif ringan"
itu sebenarnya perlu diganti `hive_ce` untuk project baru. Keduanya tidak
disebutkan AI, dan keduanya baru muncul setelah saya mencoba sendiri.
