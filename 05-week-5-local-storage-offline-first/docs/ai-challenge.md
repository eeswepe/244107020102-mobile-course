# AI Challenge

## Tujuan

Memutuskan storage untuk dua kebutuhan aplikasi Offline Notes: preferensi tema
(key-value kecil) dan CRUD catatan (koleksi data yang tumbuh), lalu
memverifikasi rekomendasi AI sebelum diterima.

## Prompt

```text
Aplikasi Flutter Offline Notes: CRUD catatan + preferensi tema.
Bandingkan SharedPreferences, Hive, sqflite (SQLite), dan Drift
untuk dua kebutuhan ini. Requirements:
- Kriteria: kompleksitas query, kebutuhan relasi, reaktivitas (stream),
  type-safety, ukuran boilerplate, dan kemudahan testing.
- Beri rekomendasi final: mana untuk preferensi, mana untuk catatan,
  beserta alasannya dalam 1 tabel.
- Tunjukkan skema tabel/kotak untuk 1000+ catatan.
Jelaskan trade-off setiap pilihan.
```

## Ringkasan Jawaban AI

| Kriteria | SharedPreferences | Hive | sqflite | Drift |
| --- | --- | --- | --- | --- |
| Kompleksitas query | key-value, tanpa query | filter/sort manual di Dart | SQL penuh | SQL penuh + DSL type-safe |
| Kebutuhan relasi | tidak ada | manual (denormalisasi) | join/FK | join/FK/cascade |
| Reaktivitas (stream) | tidak native | `box.watch()` | harus dibuat sendiri | `watch()` bawaan |
| Type-safety | primitif/dynamic | typed box + adapter | `Map<String, Object?>` | codegen compile-time |
| Boilerplate | sangat rendah | rendah–sedang | tinggi | sedang (codegen) |
| Kemudahan testing | sangat mudah | mudah | sedang (butuh FFI) | mudah (in-memory) |

Rekomendasi AI: **SharedPreferences** untuk preferensi tema, dan **Drift**
untuk catatan (dengan catatan `sqflite` sebagai alternatif bila menolak
codegen, serta `Hive` hanya untuk CRUD yang sangat sederhana).

Skema yang diusulkan AI untuk 1000+ catatan: tabel `notes` dengan index pada
`updated_at`, `(is_pinned, updated_at)`, dan `deleted_at`, tabel `tags` +
`note_tags` (relasi many-to-many), serta tabel virtual FTS5 `notes_fts` untuk
pencarian teks. Untuk Hive, padanannya adalah `Box<Note>` dengan key `id`.

## Verifikasi Klaim AI

Klaim diperiksa satu per satu, bukan diterima apa adanya.

### 1. Klaim "testing sqflite butuh `sqflite_common_ffi`" — terbukti benar

Diuji dengan unit test sementara yang benar-benar memanggil `openNotesDb()`
di dalam `flutter test` (tanpa FFI):

```text
Bad state: databaseFactory not initialized
databaseFactory is only initialized when using sqflite.
When using `sqflite_common_ffi` you must call
`databaseFactory = databaseFactoryFfi;` before using global openDatabase API
```

Artinya repository yang menyentuh SQLite sungguhan tidak bisa diuji di
`flutter test` tanpa setup tambahan. Konsekuensi desain yang saya ambil:
seluruh test memakai `FakeNoteRepository` (override provider) sehingga tidak
menyentuh database sama sekali, dan repository asli tetap menerima
`openDb` sebagai parameter agar bisa disuntik.

### 2. Klaim "boilerplate sqflite tinggi" — benar, dan terukur

Hitungan nyata pada project ini:

```text
lib/data/local/db.dart                     32 baris
lib/data/local/note.dart                   56 baris
lib/data/repositories/note_repository.dart 85 baris
--------------------------------------------------
lapisan sqflite total                     173 baris
```

Sebagai pembanding, lapisan preferensi (`prefs.dart` + `prefs_providers.dart`)
hanya 79 baris untuk dua nilai. Jadi menambah satu tabel baru berarti
menambah pembuka DB, model + mapping, dan method repository secara manual.
Drift memang mengurangi bagian itu lewat codegen, tetapi menambah langkah
build (`build_runner`) dan dependency baru.

### 3. Klaim "Hive punya stream reaktif" — benar untuk API-nya, tetapi
paket `hive` sudah tidak dirawat

Dicek langsung ke pub.dev:

| Paket | Versi terbaru | Terakhir dirilis |
| --- | --- | --- |
| `hive` | 2.2.3 | 2022-06-30 |
| `hive_ce` (fork komunitas) | 2.20.2 | 2026-10-06 |
| `drift` | 2.35.1 | 2026-09-30 |
| `sqflite` | 2.4.4+1 | 2026-10-05 |
| `shared_preferences` | 2.5.6 | 2026-10-05 |

`hive` 2.2.3 masih bisa di-resolve dan lolos `dart analyze` di Dart 3.11.3
(diuji pada project probe terpisah), tetapi paketnya tidak lagi menerima
rilis sejak 2022 — untuk project baru, `hive_ce` adalah pilihan yang dirawat.
Klaim "Hive punya `box.watch()`" valid secara API, namun biaya perawatannya
tidak disebut AI.

### 4. Klaim "Drift mudah diuji dengan in-memory" — masuk akal, tidak saya uji

Saya tidak memasang Drift, sehingga klaim ini **tidak diverifikasi**. Yang
terverifikasi adalah bagian sqflite (poin 1). Ini saya catat sebagai batas
verifikasi, bukan sebagai dukungan.

### 5. Estimasi boilerplate AI vs hasil nyata

AI menyebut boilerplate Drift "sedang (codegen)" dan sqflite "tinggi".
Setelah benar-benar menulis kodenya, angka 173 baris untuk satu tabel
mendukung label "tinggi" tersebut. Yang tidak diperhitungkan AI: biaya
`onUpgrade` saat skema berubah dan biaya membungkus `dirty`/`updated_at`
ke dalam alur sync — keduanya tetap manual di sqflite.

## Keputusan Final

| Kebutuhan | Pilihan saya | Alasan |
| --- | --- | --- |
| Preferensi tema + waktu terakhir dibuka | **SharedPreferences** | Sepakat dengan AI. Hanya dua nilai skalar (`bool`, `String`), tanpa query maupun relasi. 79 baris kode sudah mencakup repository + provider, dan tidak perlu database. |
| CRUD catatan | **sqflite**, bukan Drift | Berbeda dari rekomendasi AI. Alasan: (a) jobsheet minggu ini menetapkan sqflite sebagai jalur praktikum, (b) saya sudah memverifikasi perilakunya di device, termasuk mode pesawat, (c) menghindari `build_runner` dan codegen agar `flutter analyze` + `flutter test` tetap satu langkah, (d) kebutuhan query project ini masih sederhana (`ORDER BY updated_at DESC`, `COUNT` dengan `dirty = 1`). |
| Skema untuk pertumbuhan 1000+ catatan | Ikut usulan AI, belum diterapkan | Index `updated_at`, kolom `deleted_at` untuk soft delete, tabel `tags`/`note_tags`, dan FTS5 adalah arah yang benar ketika fitur bertambah. Pada tahap ini saya menahan diri: skema `notes` sengaja minimal (`id`, `title`, `body`, `updated_at`, `dirty`) supaya `version: 1` dan alur sync tetap mudah ditelusuri. |

Poin yang saya tolak dari AI: rekomendasi Drift sebagai default. Drift lebih
unggul pada reaktivitas dan type-safety, tetapi keunggulan itu baru terbayar
saat query menjadi kompleks atau aplikasi butuh stream dari database. Untuk
satu tabel dengan urutan sederhana, biaya codegen dan migrasinya belum
sepadan. Keputusan ini dicatat sebagai perbedaan yang disengaja, bukan
kelalaian.

## Hasil Testing

```text
flutter analyze  -> No issues found!
flutter test     -> All tests passed! (9 test)
```

Test mencakup: `Note.fromMap` dengan field hilang, flag `dirty` yang bertahan
pada serialisasi, provider sukses/gagal dengan repository palsu, pembacaan
halaman detail `/note/:id` dari repository, dan `SyncService.syncNotes` yang
menandai catatan kotor sebagai tersinkron. Tidak ada test yang menyentuh
SQLite maupun jaringan sungguhan.

## Kesimpulan

AI berguna untuk memetakan trade-off dan mengusulkan skema, tetapi dua hal
yang paling menentukan keputusan justru muncul dari pengujian sendiri:
`flutter test` tidak bisa memakai sqflite tanpa FFI (mengubah cara saya
mendesain test), dan paket `hive` sudah tidak dirawat sejak 2022 (mengubah
status "alternatif ringan" menjadi "perlu fork"). Rekomendasi AI tetap
dipakai untuk bagian preferensi dan arah skema jangka panjang, sedangkan
pilihan storage untuk catatan saya ubah agar konsisten dengan project dan
lebih sederhana untuk dirawat.
