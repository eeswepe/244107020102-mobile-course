# Week 3: Navigation & State Management

Aplikasi ToDo Flutter untuk praktikum Minggu 3.

## Fitur

- Navigasi declarative dengan GoRouter: `/`, `/stats`, dan `/detail/:id`.
- State ToDo menggunakan Riverpod `Notifier` dan immutable list.
- Tambah, centang, dan hapus tugas.
- Statistik asynchronous menggunakan `AsyncNotifier` dan `AsyncValue`.
- UI loading, error, success, retry, dan `NavigationBar`.
- Widget test untuk ToDo dan deep link detail.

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

## Screenshot

Simpan bukti setiap fitur penting di folder `screenshots/`: Home, detail, dialog tambah, ToDo selesai, loading/error statistik, dan hasil testing.

A new Flutter project.

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Learn Flutter](https://docs.flutter.dev/get-started/learn-flutter)
- [Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Flutter learning resources](https://docs.flutter.dev/reference/learning-resources)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.
