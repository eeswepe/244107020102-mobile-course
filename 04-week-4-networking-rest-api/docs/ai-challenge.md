# AI Challenge

## Tujuan

Membuat repository layer Flutter untuk mengambil komentar berdasarkan `postId`
dari endpoint JSONPlaceholder:

```text
GET /comments?postId={id}
```

## Prompt

```text
Buatkan repository layer Flutter untuk endpoint GET /comments?postId={id}
dari JSONPlaceholder menggunakan Dio + flutter_riverpod.

Requirements:
- Model Comment dengan fromJson aman null (postId, id, name, email, body).
- CommentRepository dengan method fetchComments(postId) + timeout 10 detik.
- AsyncNotifierProvider dengan penanganan error otomatis (AsyncError)
  dan fungsi pesan error ramah pengguna untuk timeout, connection error,
  404, dan 500.
- Satu unit test untuk fromJson dengan field yang hilang.
Jelaskan setiap bagian kode dalam komentar.
```

## Implementasi Akhir

File yang dibuat:

- `lib/data/models/comment.dart`
- `lib/data/repositories/comment_repository.dart`
- `lib/data/comment_providers.dart`
- `test/comment_test.dart`

Provider menerima `postId` sebagai parameter dan menggunakan repository untuk
mengambil komentar. UI tidak memanggil Dio secara langsung.

## Verifikasi dan Perbaikan

- Parsing JSON menggunakan default aman ketika field hilang atau bernilai null.
- Request dilakukan melalui `CommentRepository`.
- Query `postId` dikirim melalui `queryParameters`.
- Base URL dan timeout tetap menggunakan Dio client terpusat dari Praktikum 1.
- Error message menggunakan `friendlyErrorMessage` yang sudah ada sehingga
  tidak membuat error mapper duplikat.
- Repository palsu digunakan agar test tidak melakukan request internet.
- Provider menggunakan retry yang dinonaktifkan agar error dapat diuji langsung.
- Implementasi disesuaikan dengan struktur package dan dependency project.

Provider komentar menggunakan `AsyncNotifierProviderFamily` agar sesuai dengan
requirement jobsheet dan tetap menerima `postId` sebagai parameter.

## Hasil Testing

Test mencakup:

- `Comment.fromJson` dengan field yang hilang.
- Provider sukses menggunakan fake repository.
- Provider error menggunakan fake repository.
- Pemetaan connection error ke pesan ramah pengguna.

Perintah verifikasi:

```text
flutter analyze
flutter test
```

Hasil akhir:

```text
No issues found!
All tests passed!
```

## Kesimpulan

AI digunakan untuk membantu merancang model, repository, provider, dan test.
Kode akhir diperiksa, disesuaikan dengan project yang sudah ada, tidak
menduplikasi error mapper, dan diuji tanpa koneksi internet.

## Refactoring dan Testing

- Item post diekstrak menjadi `PostTile` agar tidak diduplikasi di halaman list.
- `go_router` digunakan untuk route `/post/:id`.
- `PostDetailPage` menampilkan title, body, dan komentar berdasarkan `postId`.
- Error mapper tetap digunakan bersama oleh halaman post dan komentar.
- Widget test ditambahkan untuk `PostTile` dan halaman detail.

Test tambahan menggunakan provider override dan tidak melakukan request
internet.

## Identifikasi Masalah Navigasi

Saat mencoba membuka detail post dari halaman pagination, post tidak bisa
diklik dan halaman detail tidak pernah terbuka. Awalnya routing untuk
`/post/:id` sudah dibuat di `main.dart`, sehingga masalahnya kemungkinan bukan
berasal dari definisi route.

Setelah kode halaman utama diperiksa, ditemukan bahwa `PagedPostPage` masih
menggunakan `ListTile` biasa. Widget tersebut hanya menampilkan data post dan
belum memiliki `onTap`. Akibatnya, tidak ada aksi yang memanggil
`context.push('/post/:id')`, meskipun route detail sudah tersedia.

Masalah ini juga tidak terdeteksi oleh test sebelumnya karena test yang ada
baru menguji `PostTile` secara terpisah. Test tersebut memang membuktikan bahwa
`PostTile` bisa menerima callback, tetapi belum membuktikan bahwa halaman
pagination benar-benar memasang callback navigasi pada item post.

## Rencana Perbaikan Navigasi

Perbaikan akan dilakukan dengan langkah berikut:

1. Mengganti `ListTile` di `PagedPostPage` dengan widget reusable `PostTile`.
2. Menambahkan callback `onTap` pada `PostTile` untuk memanggil:

   ```dart
   context.push('/post/${post.id}', extra: post)
   ```

3. Menambahkan import `go_router` dan `PostTile` ke halaman pagination.
4. Menambahkan regression test yang menekan item post dari halaman pagination
   dan memastikan halaman detail terbuka.
5. Menjalankan `flutter analyze` dan `flutter test` setelah perubahan.
6. Melakukan full restart aplikasi di device, lalu memeriksa navigasi secara
   manual.

Dengan perbaikan ini, alurnya menjadi:

```text
User menekan post
  → PostTile menjalankan onTap
  → GoRouter membuka /post/:id
  → PostDetailPage menerima object Post
  → komentar dimuat berdasarkan post.id
```
