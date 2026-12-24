# Refleksi Minggu 9 — AI-Assisted Development

## 1. Satu halusinasi yang ditemukan dan cara membuktikannya

Halusinasi yang paling halus bukan yang jelas-jelas mengarang nama, melainkan
`source.where((a) => a.title.contains(query))`. Kodenya masuk akal, lolos
`flutter analyze`, dan untuk data yang semua hurufnya kecil ia memang bekerja.
Yang menjatuhkannya adalah test:

```dart
expect(search(data, query: 'jadwal'), hasLength(2));
expect(search(data, query: 'JADWAL'), hasLength(2));
```

Baris kedua gagal (0, bukan 2) karena `JADWAL ujian tengah semester` memakai
huruf kapital semua. Perbaikannya kecil (`trim().toLowerCase()` pada query dan
judul), tetapi pelajarannya besar: **"yakin" bukan bukti**. Tanpa test yang
sengaja memakai kapitalisasi berbeda, bug ini baru terlihat di perangkat saat
pengguna mengetik huruf besar — atau tidak pernah terlihat sama sekali.

Dua halusinasi lain lebih mudah dibuktikan dengan grep:

- `searchFuzzy` → `grep -rn searchFuzzy lib test` → 0. Kontrak repository
  tidak pernah punya method itu.
- `goNamed('announcements')` → semua `GoRoute` di `app.dart` tidak punya
  parameter `name`. Kalau langsung ditempel, aplikasi tetap terkompilasi tetapi
  gagal saat runtime dengan `GoError: unknown route name`. Yang benar adalah
  `context.push(AppRoutes.announcements)`.

## 2. Prompt mana yang paling membantu, dan apa yang saya ubah

Prompt 5 slot dengan **batas eksplisit** ("jangan panggil Dio/repository dari
widget", "jangan tambah package baru", "lihat kontrak repository yang
ditempel") adalah yang paling membantu. Output yang mengikuti batas itu hampir
langsung bisa dipakai untuk domain dan provider.

Yang saya ubah setelah output pertama:

1. **Menambahkan contoh data yang bervariasi kapitalisasi** ke prompt. Putaran
   pertama menghasilkan filter case-sensitive; putaran kedua dengan contoh
   `JADWAL` dan `jadwal` langsung menghasilkan `toLowerCase()`.
2. **Menegaskan larangan mengubah kontrak dengan method yang tidak ada.**
   Awalnya prompt hanya menyebut "pencarian"; model menambahkan
   `searchFuzzy` ke `AnnouncementRepository`. Setelah menyebut "kontrak yang
   boleh berubah hanya `fetchAll()` (atau usulkan alternatif dengan alasan)",
   usulannya berubah menjadi `fetchAll()` + use case.
3. **Menanyakan trade-off, bukan hanya kode.** Prompt review ("beri 3 temuan +
   level + alasan") menghasilkan satu temuan yang benar-benar berguna (query
   lintas sesi) dan satu saran yang pantas ditolak (`DropdownButton`).

## 3. Satu refactor yang dilakukan pada kode hasil generate

Output awal menaruh filter dan pengurutan di dalam `build()` halaman daftar.
Saya memindahkannya ke `SearchAnnouncements.call()` di domain. Dampaknya
langsung terasa:

- 12 test domain berjalan dalam hitungan milidetik tanpa `TestWidgetsFlutterBinding`,
  tanpa database, tanpa jaringan, tanpa membaca widget apa pun.
- Halaman tinggal memanggil `ref.watch(filteredAnnouncementsProvider)`; tidak
  ada satu pun `.where`, `.sort`, atau `toLowerCase` di folder halaman/widget.
- Urutan `titleAsc` bisa diuji terpisah dari `SegmentedButton`, sehingga
  mengganti kontrol UI tidak perlu mengubah test aturan.

Refactor kedua adalah memindahkan state query ke `AnnouncementQueryNotifier`
yang mengawasi `sessionRevisionProvider`. Ini temuan review yang tidak
terpikirkan saat menulis prompt awal, dan polanya sudah ada dari Minggu 7:
state milik pengguna harus ikut direset saat identitas berganti.

## 4. Keputusan terima/tolak yang paling sulit

Yang paling sulit adalah **menolak `searchFuzzy`**. Di permukaan, menambah
method pencarian di repository terasa "lebih scalable" — seolah nanti tinggal
diteruskan ke endpoint `GET /announcements?q=...`. Tapi kontrak repository
adalah janji ke semua implementasi. Begitu `searchFuzzy` masuk, setiap
implementasi nyata (backend kampus, SQLite lokal) dipaksa menyediakan pencarian
fuzzy, padahal aturan bisnisnya hanya "judul mengandung kata kunci, abaikan
kapitalisasi". Menolaknya berarti memindahkan aturan ke domain dan menjaga
kontrak data tetap kecil. Biayanya: pencarian berjalan di memori klien, yang
untuk 6 pengumuman (atau puluhan) tidak masalah, tetapi tidak cocok untuk
ribuan data tanpa paginasi. Batas itu saya catat di sini, bukan disembunyikan:
kalau daftar membesar, `fetchAll()` perlu diganti endpoint berpaginasi dan
pencarian bisa turun ke server — dengan test domain yang sama tetap menjaga
perilaku.

Keputusan tersulit kedua adalah menolak `DropdownButton` dari review senior.
Saran itu masuk akal secara estetika, tetapi tanpa bukti overflow di lebar
target (1080px), menggantinya hanya menambah churn. Saya lebih suka menolak
dengan alasan tertulis dan menunggu bukti dari layar yang benar-benar sempit.

## 5. Yang saya terima tanpa perubahan

Struktur tiga provider (`announcementsProvider` untuk data mentah,
`announcementQueryProvider` untuk state pengguna, `filteredAnnouncementsProvider`
untuk hasil turunan) dan pemisahan `AnnouncementSort` sebagai enum domain.
Keduanya membuat alur data jelas: server → data mentah → aturan domain →
tampilan, dan setiap tahap bisa diuji atau diganti sendiri. Ini bagian yang
paling terasa manfaatnya saat menambah fitur, dan bagian yang paling mahal
kalau ditinggalkan.
