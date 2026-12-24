# Temuan Profiling — `campus_notify`

## Metode

- Perangkat: AVD Medium Phone, Android 15 (API 35), `sdk_gphone64_x86_64`.
- Mode: `flutter run --profile` (bukan debug), DevTools 2.54.0.
- Skenario: beranda → Asisten AI (dua pertanyaan) → kembali → daftar
  pengumuman → scroll cepat → ketik `jadwal`.
- Halaman Performance dibuka sebelum skenario, data dibersihkan, lalu frame
  bermasalah dipilih dan dibaca detailnya.
- Baseline: `screenshots/before-profile.png`.
- Setelah: `screenshots/after-profile.png`.

Baseline yang terbaca: frame 570, **Raster Jank Detected**, UI 2,9 ms, Build
0,2 ms, Paint 1,4 ms, Raster 92,8 ms; chart dipenuhi frame merah.

## Temuan 1 — Streaming chat membangun ulang seluruh halaman

**Bukti kode sebelum:** `AssistantPage.build()` memakai
`ref.watch(assistantChatProvider)` untuk seluruh `AsyncValue`. Setiap `delta`
kata dari repository mengubah state, sehingga AppBar, hint API key, banner
error, empty state, dan composer ikut dibangun ulang — padahal hanya daftar
pesan yang berubah.

**Bukti profiling:** frame jank berulang saat jawaban streaming; UI phase
mencapai 2,9 ms pada frame 570.

**Perbaikan:** halaman tidak lagi `watch` seluruh provider. Setiap bagian punya
`select` sendiri:

| Bagian | Selector |
| --- | --- |
| Body/loading/error | `(isLoading, hasError, error)` |
| Hint API key | `hasApiKey` + `failure` |
| Daftar pesan | `messages` |
| Banner error | `(failure, lastQuestion)` |
| Composer | `sending` |

Hasil: `grep "ref.watch(assistantChatProvider)" assistant_page.dart` → 0;
lima `select` terpisah. Streaming hanya membangun ulang `_ChatArea`.

## Temuan 2 — Setiap karakter pencarian memicu filter, sort, dan rebuild

**Bukti kode sebelum:** `onChanged` langsung memanggil
`announcementQueryProvider.setKeyword(value)`. Untuk query 8 karakter,
`SearchAnnouncements` dan `filteredAnnouncementsProvider` dihitung 8 kali dan
`AnnouncementsPage` rebuild 8 kali.

**Perbaikan:** debounce 250 ms dengan `Timer`; timer dibatalkan saat clear,
ketik baru, atau `dispose`. Hasil: hanya nilai terakhir yang diproses.

**Trade-off:** hasil pencarian terasa 250 ms lebih lambat. Untuk daftar lokal
yang kecil ini tidak terasa; untuk pencarian server-side, debounce justru
menghemat request.

## Temuan 3 — Daftar pengumuman selalu memanggil server saat dibuka ulang

**Bukti kode sebelum:** `fetchAll()` selalu `GET /announcements`; `fetchById`
selalu `GET /announcements/:id`, meskipun daftar baru saja diambil. Membuka
daftar → detail → kembali mengulang request yang sama.

**Perbaikan:** `AnnouncementCache` di lapisan data:

- cache-first dengan TTL 30 detik;
- fallback ke data lama bila request gagal (tidak menampilkan error saat data
  masih ada);
- `fetchById` memakai item dari cache daftar bila tersedia.

**Bukti test:** `test/announcement_cache_test.dart` menghitung request lewat
adapter pembungkus. Dua `fetchAll()` dalam TTL → 1 request; `fetchById('3')`
setelah daftar → 0 request tambahan; cache kedaluwarsa + jaringan gagal →
data lama dikembalikan.

**Trade-off:** data bisa tertinggal maksimal 30 detik. Untuk pengumuman kampus
itu dapat diterima; untuk nilai ujian real-time, TTL harus lebih pendek atau
dipakai strategi network-first.

## Temuan 4 — Repaint tidak diisolasi

**Bukti:** setiap delta chat menggambar ulang seluruh daftar bubble; setiap
perubahan query menggambar ulang kartu pengumuman. Tidak ada
`RepaintBoundary`.

**Perbaikan:** `RepaintBoundary` pada bubble chat dan kartu pengumuman;
`addAutomaticKeepAlives: false` karena kartu tidak menyimpan state.

## Temuan 5 — Widget statis ikut dibangun ulang

**Bukti:** tiga kartu navigasi beranda dibuat inline di `build()`; ketika
`profileProvider` selesai memuat ulang (mis. setelah refresh sesi), ketiganya
dibangun ulang meski isinya tetap.

**Perbaikan:** diekstrak menjadi `_AssistantEntry`, `_AnnouncementsEntry`,
`_AnnouncementDeepLinkEntry` dengan constructor `const`, lalu dipakai sebagai
`const` di daftar anak.

## Yang sengaja tidak dioptimalkan

- **Gambar:** project tidak memuat gambar jaringan; tidak ada
  `Image.network`/decode besar untuk dioptimalkan.
- **Pagination:** data pengumuman hanya 6 item dan pencarian berjalan di
  seluruh daftar. Pagination akan mengubah arti pencarian (hanya mencari halaman
  yang termuat) tanpa manfaat nyata pada ukuran data ini. Bila daftar tumbuh,
  endpoint perlu paginasi + pencarian server-side, bukan pemotongan di UI.
- **Retry otomatis jaringan:** dapat menggandakan biaya/permintaan; retry tetap
  aksi pengguna.

## Ringkasan dampak

| Temuan | Perbaikan | Bukti |
| --- | --- | --- |
| Rebuild seluruh halaman saat streaming | `select` per slot | 0 page-wide watch, 5 selector |
| 8 rebuild untuk 8 ketikan | debounce 250 ms | timer tunggal |
| Request berulang | cache TTL + stale fallback | 2 fetch → 1 request (test) |
| Repaint berlebih | `RepaintBoundary` | 3 titik, keep-alive off |
| Rebuild kartu statis | widget `const` | 3 entry beranda |
