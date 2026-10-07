# Week 5: Local Storage & Offline-First

Aplikasi Offline Notes: preferensi tema via SharedPreferences dan CRUD catatan
via SQLite (sqflite), dengan pola offline-first berbasis cache-first read,
dirty flag, dan antrean sinkronisasi.

## Tujuan

Menerapkan penyimpanan lokal pada aplikasi Flutter. Preferensi sederhana
disimpan sebagai key-value, catatan disimpan di SQLite melalui repository
lokal, dan seluruh akses data tetap berada di belakang Riverpod. Project ini
juga melatih pola offline-first, penanganan state loading/error/empty/success,
testing dengan repository palsu, serta verifikasi hasil AI.

## Stack Teknologi

- Flutter dan Dart
- flutter_riverpod untuk state management
- shared_preferences untuk preferensi key-value
- sqflite untuk database relasional di perangkat
- go_router untuk navigasi antar halaman
- Dio untuk refresh cache dari JSONPlaceholder
- path untuk menyusun lokasi file database

## Fitur

- Toggle tema gelap/terang yang persisten, beserta waktu terakhir aplikasi
  dibuka, keduanya lewat `PrefsRepository`.
- CRUD catatan persisten di SQLite melalui `NoteRepository`; daftar diurutkan
  berdasarkan `updated_at` terbaru.
- Dirty flag: setiap perubahan lokal ditandai `dirty = 1` dan ditampilkan
  sebagai badge "belum tersinkron" pada baris catatan.
- Antrean sinkronisasi: `syncNotes` mengirim catatan kotor (disimulasikan),
  lalu badge pada AppBar kembali ke nol.
- Cache-first read untuk data post: cache lokal tampil seketika, refresh
  jaringan berjalan di background dan hasilnya disimpan ke `cached_posts`.
- Toggle `forceOffline` untuk mensimulasikan offline secara deterministik.
- Halaman detail catatan pada route `/note/:id` yang membaca ulang dari
  repository lokal.
- State loading, error, empty, dan success untuk seluruh data lokal.
- Unit test model dan test provider dengan repository palsu, tanpa database
  maupun jaringan sungguhan.

## Struktur Folder

```text
lib/
├── main.dart
├── data/
│   ├── api_client.dart
│   ├── formatters.dart
│   ├── local/
│   │   ├── db.dart
│   │   └── note.dart
│   ├── models/
│   │   └── post.dart
│   ├── network_errors.dart
│   ├── note_providers.dart
│   ├── post_providers.dart
│   ├── prefs.dart
│   ├── prefs_providers.dart
│   ├── providers.dart
│   ├── repositories/
│   │   ├── note_repository.dart
│   │   └── post_repository.dart
│   └── sync.dart
├── pages/
│   ├── note_detail_page.dart
│   ├── notes_page.dart
│   ├── posts_page.dart
│   └── settings_page.dart
└── widgets/
    ├── note_form_dialog.dart
    └── note_tile.dart
```

## Menjalankan

```bash
flutter pub get
flutter run
```

Halaman pengaturan (`/`) menjadi titik masuk; dari sana tersedia halaman
catatan (`/notes`) dan postingan cache-first (`/posts`).

## Verifikasi

```bash
flutter analyze
flutter test
```

Hasil verifikasi terakhir:

- `flutter analyze`: tidak ada issue.
- `flutter test`: seluruh 9 test berhasil.
- Diuji pada emulator Android (Medium Phone, API sdk gphone64 x86 64) dengan
  force-stop dan relaunch untuk membuktikan persistensi.

Bukti mode pesawat (airplane mode aktif di perangkat):

| Langkah | Hasil observasi | Screenshot |
| --- | --- | --- |
| Buka aplikasi dengan mode pesawat | Cache `cached_posts` tetap tampil, refresh jaringan gagal dengan pesan ramah | `08-posts-airplane-mode-cache.png` |
| Tambah catatan saat mode pesawat | Catatan tersimpan, badge dirty menjadi 1 | `09-notes-offline-crud-dirty.png` |
| Nyalakan kembali koneksi lalu jalankan sync | Badge kembali ke 0, muncul pesan "1 catatan berhasil disinkronkan" | `10-notes-after-sync-badge-zero.png` |

## Aturan Konflik

Sinkronisasi memakai aturan **last-write-wins berdasarkan `updated_at`**:
setiap perubahan lokal memperbarui `updated_at`, sehingga catatan yang paling
akhir diubah adalah versi yang dianggap menang ketika server menerima lebih
dari satu versi. Pada codelab ini backend tulis belum ada, sehingga konflik
disimulasikan melalui urutan sinkronisasi; aturan ini dipilih karena sederhana
dan mudah ditelusuri untuk data catatan pribadi.

## Dokumentasi

- [AI Challenge dan verifikasinya](docs/ai-challenge.md)
- [Refleksi](docs/refleksi.md)
