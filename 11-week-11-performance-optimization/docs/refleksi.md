# Refleksi Minggu 11 — Optimasi Performa

## 1. Optimasi mana yang paling besar dampaknya, dan mengapa?

Yang paling terasa adalah **memecah `ref.watch(assistantChatProvider)` menjadi
lima `select`**. Sebelumnya satu kata yang datang dari stream membuat AppBar,
hint API key, empty state, banner error, dan composer ikut dibangun ulang.
Sekarang hanya daftar pesan yang berubah. Di profiling, UI frame turun dari
2,9 ms menjadi 1,4 ms dan Paint dari 1,4 ms menjadi 0,1 ms pada frame yang
dibandingkan.

Alasannya sederhana: stream chat mengirim puluhan delta per jawaban. Kalau
setiap delta membangun ulang seluruh halaman, biayanya dikalikan jumlah kata.
`select` membuat biaya itu sebanding dengan yang benar-benar berubah, bukan
dengan ukuran halaman.

Optimasi kedua yang dampaknya jelas adalah **cache daftar pengumuman**.
Sebelumnya membuka daftar, membuka detail, lalu kembali berarti tiga request
untuk data yang sama. Sekarang dua pemanggilan `fetchAll()` dalam TTL hanya
menghasilkan satu request — dibuktikan dengan adapter penghitung di test,
bukan dengan perasaan.

## 2. Bagaimana saya memverifikasi bahwa optimasi benar-benar bekerja?

Saya memakai tiga lapis bukti, karena satu lapis mudah menipu:

1. **Profiling before/after dengan skenario identik.** Frame yang dipilih
   memang berlabel `Raster Jank Detected`; nilai UI/Build/Paint dibaca dari
   Frame Analysis, bukan dari tebakan. Screenshot disimpan di
   `screenshots/before-profile.png` dan `after-profile.png`.
2. **Test perilaku.** Cache diuji dengan adapter yang menghitung request:
   dua `fetchAll()` → satu request; `fetchById` setelah daftar → nol request
   tambahan; cache kedaluwarsa + jaringan gagal → data lama dikembalikan.
   Ini mencegah "optimasi" yang ternyata merusak fallback.
3. **Pemeriksaan kode.** `grep` memastikan tidak ada lagi page-wide watch di
   halaman chat, debounce benar-benar membatalkan timer, dan tidak ada
   `setState` baru yang diam-diam mengembalikan rebuild boros.

Saya juga sengaja tidak mengklaim penurunan jank raster. Emulator memakai
SwiftShader, sehingga raster 65–92 ms adalah batas renderer, bukan bukti kode
masih lambat. Klaim yang saya buat dibatasi pada metrik yang memang berubah:
UI thread, build, paint, dan jumlah request.

## 3. Trade-off apa yang dihadapi?

- **Debounce vs responsivitas.** Menunda 250 ms membuat pencarian terasa
  sedikit lebih lambat, tetapi menghemat delapan kali filter/sort/rebuild untuk
  delapan ketikan. Untuk daftar 6 item, saya memilih debounce karena biaya
  menunggu lebih kecil daripada biaya rebuild berulang saat mengetik cepat.
- **Cache vs kesegaran data.** TTL 30 detik berarti pengumuman bisa tertinggal.
  Saya memilih cache-first karena pengumuman kampus bukan data transaksional;
  fallback data lama juga lebih baik daripada layar error. Kalau ini nilai ujian
  atau stok, strategi harus network-first.
- **Pecah widget vs jumlah kode.** Halaman chat sekarang punya lebih banyak
  widget kecil. Itu menambah baris kode, tetapi setiap widget punya satu
  tanggung jawab dan hanya rebuild saat datanya berubah. Bagi saya itu
  sepadan; kalau halaman ini tidak pernah streaming, pemecahan ini akan
  berlebihan.
- **Tidak pagination.** Pagination terlihat seperti "optimasi wajib", tetapi
  dengan 6 item ia hanya menambah state, indikator loading, dan mengubah arti
  pencarian. Saya menolaknya sampai data benar-benar tumbuh.

## 4. Kapan optimasi prematur harus dihindari?

Optimasi prematur terjadi ketika kita mengubah struktur untuk masalah yang
belum diukur. Di minggu ini saya hampir melakukannya dua kali:

1. **Ingin menambah pagination** karena codelab menyebutnya. Setelah melihat
   data hanya 6 item dan pencarian berjalan di seluruh daftar, pagination akan
   membuat hasil pencarian tidak lengkap. Saya batalkan dan mencatat alasannya.
2. **Ingin memakai `RepaintBoundary` di semua tempat.** Boundary punya biaya
   memori (layer tambahan). Saya hanya memasangnya di bubble chat dan kartu
   daftar yang benar-benar digambar ulang sering.

Aturan yang saya pegang: optimasi harus punya **baseline**, **hipotesis**, dan
**bukti after**. Tanpa ketiganya, perubahan hanya menambah kompleksitas. Itulah
sebabnya laporan ini memuat angka before/after dan batasannya, bukan hanya
daftar teknik yang terlihat keren.
