# Refleksi Minggu 4

## 1. Mengapa UI Dilarang Memanggil Dio Langsung?

Menurut saya, UI tidak seharusnya memanggil Dio secara langsung karena UI
sebaiknya hanya mengatur tampilan dan merespons perubahan state. Kalau request
jaringan dilakukan langsung dari widget, logika tampilan dan logika data akan
tercampur. Akibatnya, base URL, timeout, parsing response, dan penanganan
error bisa tersebar di banyak tempat dan sulit dirawat.

Dengan repository, akses ke API memiliki satu pintu. Provider mengubah hasil
repository menjadi state asynchronous, sedangkan UI cukup menampilkan state
loading, error, empty, atau success. Struktur ini juga membuat kode lebih
mudah diuji karena repository dapat diganti dengan fake repository tanpa
memanggil internet sungguhan.

## 2. Kapan Pagination Client-Side Cukup dan Kapan Harus Server-Side?

Pagination client-side masih cukup jika jumlah data kecil dan seluruh data
memang aman untuk dimuat ke device sejak awal. Data tersebut kemudian bisa
dibagi atau difilter di sisi aplikasi. Cara ini sederhana, tetapi kurang
efisien jika jumlah datanya besar.

Pagination server-side lebih tepat jika data yang tersedia banyak. Dengan
parameter seperti `_page` dan `_limit`, aplikasi hanya meminta data yang sedang
dibutuhkan. Hal ini mengurangi ukuran response, penggunaan memori, dan waktu
loading. Pada project ini saya menggunakan pagination server-side agar data
post dimuat sepuluh item per halaman dan ditambahkan ketika user melakukan
scroll.

## 3. Bagaimana Exception Repository Menjadi AsyncError?

`AsyncNotifier.build()` mengembalikan sebuah `Future`. Jika future dari
repository berhasil, Riverpod memberikan state `AsyncData`. Jika future
tersebut melempar exception, Riverpod menangkapnya dan mengubah state menjadi
`AsyncError`. Karena itu, widget tidak perlu membuat `try/catch` sendiri untuk
setiap request. Widget cukup membaca provider dan menangani state menggunakan
`when` untuk loading, error, dan data.

`try/catch` eksplisit tetap diperlukan ketika saya perlu mengatur state secara
manual atau mempertahankan data lama. Contohnya adalah proses refresh dan
pagination. Saat mengambil halaman berikutnya gagal, data yang sudah tampil
sebaiknya tidak dihapus. Karena itu, notifier menangkap error tersebut,
mempertahankan item lama, lalu menyimpan error untuk ditampilkan di bagian
bawah list.

## 4. Bagian Hasil AI yang Saya Perbaiki

Saya menggunakan bantuan AI untuk mempercepat pembuatan model, repository,
provider, test, dan beberapa bagian UI. Namun, hasil dari AI tidak langsung
saya gunakan tanpa pemeriksaan. Saya menyesuaikan import dan struktur file
dengan project yang sudah ada, menggunakan error mapper yang sudah tersedia,
dan memastikan test memakai fake repository agar tidak bergantung pada koneksi
internet.

Saya juga memeriksa kembali penggunaan Riverpod, parsing JSON, timeout, dan
penanganan error. Saat melakukan pengujian manual, saya menemukan bahwa item
post pada halaman pagination belum memiliki aksi ketika ditekan. Akibatnya,
route detail sudah tersedia tetapi halaman detail tidak bisa dibuka. Masalah
tersebut saya perbaiki dengan menghubungkan `PostTile` ke route detail melalui
GoRouter, kemudian menambahkan regression test untuk memastikan navigasi tetap
berfungsi.

Dari proses ini saya belajar bahwa bantuan AI tetap perlu diverifikasi. Kode
yang terlihat benar belum tentu sudah terhubung dengan alur aplikasi dan belum
tentu memenuhi kebutuhan testing.
