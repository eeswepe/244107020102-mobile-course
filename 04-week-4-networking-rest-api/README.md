# Week 4: Networking & REST API

Flutter app untuk mengambil data posts dan comments dari JSONPlaceholder.

## Tujuan

Menerapkan komunikasi REST API pada aplikasi Flutter menggunakan Dio,
repository pattern, dan Riverpod. Project ini juga melatih penanganan state
asynchronous, error jaringan, pagination, testing, serta penggunaan bantuan
AI yang tetap diverifikasi secara manual.

## Stack Teknologi

- Flutter dan Dart
- Dio untuk HTTP client
- flutter_riverpod untuk state management
- go_router untuk navigasi detail post
- JSONPlaceholder sebagai REST API dummy

## Fitur

- Dio client terpusat dengan base URL dan timeout.
- Model `Post` dan `Comment` dengan parsing aman terhadap field yang hilang.
- Repository pattern untuk posts dan comments.
- Riverpod `AsyncNotifier` untuk state asynchronous.
- Pagination dengan infinite scroll, guard request ganda, dan end state.
- Detail post dengan GoRouter dan daftar komentar.
- Loading, error, empty, dan success state.
- Unit test dan widget test tanpa request internet.

## Menjalankan

```bash
flutter pub get
flutter run
```

## Verifikasi

```bash
flutter analyze
flutter test
```

Hasil verifikasi terakhir:

- `flutter analyze`: tidak ada issue.
- `flutter test`: seluruh 14 test berhasil.
- Screenshot device tersedia di folder `screenshots/`.

## Dokumentasi

- [AI Challenge, refactoring, dan testing](docs/ai-challenge.md)
- [Refleksi](docs/refleksi.md)
