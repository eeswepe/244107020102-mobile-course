# Refleksi Minggu 10 — Integrasi Fitur AI

## 1. Fitur AI yang dipilih dan alasannya

Saya memilih **chat asisten kampus**, bukan OCR atau Speech-to-Text, karena
tiga alasan yang bisa dipertanggungjawabkan:

1. **Bisa diuji tanpa perangkat khusus.** OCR butuh kamera/galeri dan
   Speech-to-Text butuh mikrofon; keduanya sulit dibuat deterministik di
   widget test dan emulator. Chat hanya butuh teks, sehingga 4 test domain dan
   7 widget test bisa berjalan tanpa izin runtime.
2. **Memanfaatkan data yang sudah ada.** Project ini sudah punya pengumuman
   tentang jadwal, beasiswa, dan UKT. Asisten menjadi pintu masuk bahasa alami
   ke informasi yang sama, bukan fitur tempelan.
3. **Jalur error-nya kaya dan realistis.** API key salah, rate limit, respons
   kosong, dan koneksi putus semuanya bisa diperagakan, sehingga fallback
   benar-benar dirancang, bukan hanya `try/catch` kosong.

Chat juga memaksa saya memikirkan streaming. Jawaban yang muncul sekaligus
terasa seperti loading 5 detik; jawaban yang bertambah per kata terasa lebih
hidup meski total waktunya sama.

## 2. Cara melindungi privasi pengguna

Lapisan pertahanannya berlapis, bukan satu tombol:

- **Key tidak pernah ada di kode atau URL.** Nilai key dibaca dari
  `FlutterSecureStorage` di `AiKeyStore`, lalu dikirim lewat header
  `X-Api-Key`. Query string tidak dipakai karena URL mudah tercatat di proxy,
  riwayat, dan log.
- **Prompt membatasi data.** System prompt melarang meminta NIM, password,
  token, atau data pribadi. UI juga menampilkan pengingat yang sama sebelum
  pengguna mengetik.
- **Riwayat dibatasi.** Hanya 6 pesan terakhir yang dikirim. Semakin panjang
  konteks, semakin besar biaya dan semakin besar kemungkinan data lama ikut
  terkirim tanpa perlu.
- **Pesan error tidak membocorkan detail.** UI hanya menerima `Failure`
  dengan pesan yang aman; response mentah dan URL tidak pernah ditampilkan.
- **Mode demo tidak keluar perangkat.** Endpoint `/ai/chat` dilayani
  `MockCampusApi` di dalam proses, jadi saat pengembangan tidak ada data yang
  benar-benar dikirim ke pihak ketiga.

Yang belum saya lakukan dan perlu dicatat: belum ada enkripsi tambahan pada
isi percakapan di memori, belum ada kebijakan retensi, dan belum ada
persetujuan eksplisit sebelum pesan pertama dikirim. Untuk aplikasi kampus
sungguhan, tiga hal itu harus ada sebelum fitur dirilis.

## 3. Fallback saat layanan AI error

Fallback dibedakan menurut penyebabnya, karena satu pesan "terjadi kesalahan"
tidak membantu:

| Kondisi | Yang dilihat pengguna |
| --- | --- |
| API key belum diatur | Banner + tombol **Atur API key**; input tetap bisa dibuka |
| API key ditolak (401) | Pesan "API key AI ditolak", tombol atur ulang |
| Jaringan/timeout/5xx | Pesan ramah + **Coba lagi** tanpa mengetik ulang pertanyaan |
| Respons kosong/berbentuk aneh | `UnknownFailure` — tidak menampilkan stack trace |
| Rate limit | Pesan sibuk; tidak ada retry otomatis agar biaya tidak berlipat |

Retry sengaja hanya lewat aksi pengguna. Retry otomatis terlihat nyaman, tetapi
pada API berbayar ia bisa menggandakan biaya tepat saat kuota sedang habis.
Tombol **Coba lagi** memakai `lastQuestion`, sehingga pertanyaan tidak perlu
diketik ulang dan riwayat tidak terduplikasi.

Fallback "mode offline" yang sesungguhnya belum ada: jawaban masih dari server
tiruan di perangkat, bukan cache jawaban nyata. Kalau nanti dipakai produksi,
saya akan menambahkan cache jawaban per pertanyaan dan daftar pertanyaan yang
aman dijawab tanpa AI (mis. tautan ke pengumuman).

## 4. Satu pelajaran UX tentang fitur AI di mobile

Pelajaran terbesar: **streaming mengubah persepsi kecepatan lebih besar
daripada optimasi latency.** Dengan respons yang sama, pengguna yang melihat
kata demi kata muncul tetap merasa aplikasi bekerja, sedangkan spinner statis
5 detik terasa seperti hang. Karena itu repository mengirim `delta` dan UI
menambahkannya ke bubble terakhir; indikator "Mengetik…" hanya muncul saat
bubble masih kosong.

Pelajaran kedua: **kejujuran lebih penting daripada kepintaran.** Saya
menambahkan catatan "AI bisa salah • jangan kirim data pribadi" secara
permanen, bukan hanya di onboarding. Untuk fitur yang bisa memberi jawaban
salah dengan sangat percaya diri, batas kemampuan harus terlihat di layar yang
sama dengan jawabannya.

Pelajaran ketiga: **input AI bukan tempat menyimpan state rahasia.** Awalnya
key disimpan di controller dialog dan langsung dibuang; widget test menangkap
controller yang dipakai setelah di-dispose. Perbaikannya adalah memindahkan
kepemilikan controller ke `StatefulWidget` dialog dan menulis key ke secure
storage lewat notifier. Ini pengingat bahwa jalur rahasia harus diuji seperti
jalur biasa — bahkan lebih ketat.
