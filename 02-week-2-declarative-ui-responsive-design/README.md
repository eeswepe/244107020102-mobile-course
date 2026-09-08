# Academic Overview

**Minggu:** 2 - Declarative UI & Responsive Design

## Hasil

Dashboard akademik Flutter dengan header profil, empat kartu informasi, layout satu kolom pada layar sempit, dua kolom pada layar lebar, toggle tema, dan label aksesibilitas.

## Checklist

- [x] Widget `Row`, `Column`, `Expanded`, dan `Container`
- [x] Responsive layout dengan `LayoutBuilder`
- [x] Light theme dan dark theme dengan `CupertinoSwitch`
- [x] Widget reusable `InfoCard`
- [x] Label `Semantics` untuk data penting
- [x] Widget test untuk layar sempit dan lebar
- [x] Screenshot hasil perangkat disimpan di `screenshots/screenshot_phone.png`

## Menjalankan

```bash
flutter pub get
flutter run
flutter analyze
flutter test
```

## Catatan AI Prompt Challenge

Implementasi menggunakan `GridView.count` dengan `LayoutBuilder`. Pendekatan ini dipilih karena sederhana, mendukung perubahan jumlah kolom, dan kartu tetap dapat dibaca oleh screen reader. `Expanded` digunakan untuk membagi ruang teks dan mencegah overflow di dalam `Row`.

Prompt yang digunakan untuk verifikasi konsep:

> Bandingkan dua tata letak dashboard akademik untuk Flutter: versi GridView dan versi LayoutBuilder + Column. Jelaskan trade-off responsif dan aksesibilitasnya.

## Refleksi

- Declarative UI mendeskripsikan tampilan berdasarkan state, sedangkan imperative UI mengubah elemen secara langkah demi langkah.
- `Expanded` membantu membagi ruang fleksibel, tetapi dapat menyebabkan overflow jika parent tidak memberi ruang fleksibel atau widget anak memiliki ukuran minimum terlalu besar.
- Breakpoint menentukan kapan struktur layout berubah; theme menjaga warna dan tipografi tetap konsisten pada mode terang maupun gelap.
- Rekomendasi layout diverifikasi dengan `flutter analyze`, `flutter test`, dan pengujian pada ukuran layar berbeda.
