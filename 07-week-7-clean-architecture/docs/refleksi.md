# Refleksi Minggu 7 — Clean Architecture

## 1. Mengapa interface repository harus tinggal di domain, bukan di data?

Menurut saya jawabannya terletak pada **arah panah dependensi**. Yang menentukan
sebuah abstraksi hidup di mana bukan seberapa "penting" ia, melainkan **siapa
yang membutuhkannya**.

Yang membutuhkan `NoteRepository` adalah use case — yaitu domain. Domain butuh
tahu "ada sesuatu yang bisa memberi saya daftar catatan", tetapi ia tidak boleh
tahu apakah catatan itu datang dari SQLite, Dio, atau Firebase. Kalau kontrak
dipindah ke `data`, maka domain harus mengimpor lapisan data untuk bisa
menyebutkan tipe kontraknya. Pada titik itu, aturan dependensi sudah rusak:
domain bergantung pada data.

Yang rusak bila dibalik, secara konkret di project ini:

1. **Use case tidak bisa diuji murni.** Test `Login` dan `GetAnnouncement` yang
   saya tulis mengimpor `domain/repositories/*.dart` saja. Kalau kontraknya ada
   di `data`, file test itu ikut menarik lapisan data — dan di project nyata,
   lapisan data menarik `dio`, `flutter_secure_storage`, `firebase_messaging`.
   Test domain jadi butuh binding platform hanya untuk bisa dikompilasi.
   Perhatikan bahwa test saya berjalan **tanpa** `TestWidgetsFlutterBinding`
   dan tanpa satu pun plugin Firebase, dan itu bukan kebetulan.

2. **Tidak ada yang bisa di-substitusi.** Liskov Substitution baru punya makna
   kalau ada abstraksi yang bisa digantikan. `FakeAnnouncementRepository` di
   `test/use_case_test.dart` bisa berdiri menggantikan implementasi sungguhan
   justru karena kontraknya milik domain.

3. **Keputusan teknis bocor ke aturan bisnis.** Aturan "login berhasil hanya
   bila sesi tersimpan" adalah aturan bisnis. Kalau kontraknya di `data`, aturan
   itu cenderung ikut pindah ke sana — dan `Login` menyusut jadi pass-through.

Ada satu keberatan yang masuk akal: "bukankah ini dependency inversion yang
palsu, karena implementasinya toh tetap harus diimpor di suatu tempat?" Benar —
dan tempat itu adalah **composition root** (`di/providers.dart`), yang memang
satu-satunya file yang boleh melihat kedua sisi. Itulah gunanya memusatkan
wiring: penyimpangan dari aturan dependensi terjadi di satu tempat yang sudah
diniatkan untuk itu, bukan tersebar.

## 2. Kapan use case benar-benar dibutuhkan, dan kapan repository langsung ke notifier sudah cukup?

Saya memakai satu pertanyaan: **apakah ada kalimat aturan bisnis yang bisa
ditulis di use case itu, yang tidak bisa ditulis di repository?**

Kalau ya → use case dibutuhkan. Kalau tidak → use case itu hanya lapisan
penerusan, dan saya membuangnya.

Contoh yang **butuh** use case, dari project ini:

- `Login` — "login dianggap berhasil hanya bila sesi benar-benar tersimpan."
  Kalimat itu tidak bisa tinggal di `AuthRepository` (tidak tahu penyimpanan)
  maupun di `SessionRepository` (tidak tahu kredensial). Ia hidup di antara
  keduanya.
- `GetAnnouncement` — "id kosong tidak boleh menghasilkan permintaan jaringan
  sama sekali." Payload notifikasi datang dari luar dan bisa kosong; aturan itu
  milik domain. Test-nya bahkan memverifikasi `repo.callCount == 0`.
- `RestoreSession` — "pengguna dianggap masuk hanya bila sesi **lengkap**
  tersimpan." Aturan ini harus berlaku untuk penyimpanan apa pun.
- `Logout` — "keluar berarti sesi dihapus **dan** composition root diberi tahu
  untuk mereset state pengembangan."

Contoh yang **tidak** butuh: `GetProfile`. Saya awalnya membuatnya, lalu
menghapusnya sendiri. Isinya hanya:

```dart
Future<...> call() => _repository.fetch();
```

Tidak ada satu pun aturan yang bisa saya tulis di sana. Codelab secara eksplisit
menandai pola ini sebagai over-engineering, dan setelah menulisnya saya setuju.
`ProfileNotifier` memanggil `ProfileRepository` langsung, dengan komentar di
kode yang menjelaskan mengapa.

Batasnya berguna untuk memutuskan di masa depan: begitu muncul aturan "cache
profil selama 5 menit" atau "gabungkan profil server dengan data lokal", saat
itu `GetProfile` layak dibuat kembali — dan itu perubahan kecil, karena
presentation sudah berbicara lewat provider.

## 3. Apa biaya over-engineering bagi tim kecil, dan kapan biayanya sepadan?

Biaya yang saya rasakan langsung di minggu ini, bukan teoretis:

**Biaya 1 — jumlah file meledak, dan biaya navigasi dibayar setiap hari.**
Sebelum refactor, 14 file di `lib/`. Sesudah, 43 file. Untuk mencari "di mana
`Profile` didefinisikan", saya sekarang harus tahu dulu bahwa ia entity, jadi
tempatnya di `domain/entities/`. Bagi yang baru bergabung, 43 file bernama mirip
(`*_repository.dart`, `*_repository_impl.dart`, `*_model.dart`, `*_providers.dart`)
adalah ongkos orientasi yang nyata.

**Biaya 2 — perubahan kecil menyentuh banyak file.** Menambah satu field ke
`Profile` berarti menyentuh entity, model, dan paling tidak satu test. Dengan
satu kelas, satu file. Kalau CRUD seperti ini yang mendominasi pekerjaan tim,
ongkos itu dibayar terus-menerus tanpa pernah kembali.

**Biaya 3 — abstraksi yang salah lebih mahal daripada kode jelek.** Ini yang
paling saya rasakan. Saya membuat `GetProfile`, `ProfileRepository` interface,
dan `ProfileRepositoryImpl` — lalu menemukan bahwa dua dari tiga itu tidak
menambah apa pun. Yang menyelamatkan bukan arsitekturnya, melainkan kebiasaan
grep pemakai sebelum mempertahankan sesuatu: 8 anggota publik di project ini
ternyata tidak dipakai siapa pun. Abstraksi tanpa pemakai adalah utang, dan ia
tidak muncul di `flutter analyze`.

**Kapan biayanya sepadan — berdasarkan bukti dari minggu ini:**

Argumen terkuatnya bukan kerapian, tetapi **kemampuan menemukan bug**. Bug
"pesan sesi berakhir tetap tampil setelah login ulang" adalah bug nyata yang ada
sejak Minggu 6 dan tidak pernah terdeteksi. Ia bisa ditemukan minggu ini karena
satu hal: logika profil sekarang bisa diuji dan diamati terpisah dari
penyimpanan dan jaringan. Pada struktur lama, memverifikasi "pengguna berganti"
mengharuskan menjalankan aplikasi dan menebak dari layar.

Jadi bagi saya batasnya kira-kira begini: **sepadan** bila ada lebih dari satu
implementasi nyata atau rencana untuk itu (secure storage vs memori untuk test),
bila ada lebih dari satu sumber data untuk digabung, bila domain perlu diuji
tanpa platform, atau bila tim lebih dari satu orang yang mengerjakan fitur
berbeda. **Tidak sepadan** bila fiturnya CRUD satu-langkah, satu sumber data,
satu pengembang, dan tidak ada rencana uji domain — di situ repository konkret
langsung ke notifier sudah cukup, dan saya akan menulis alasan itu di README
alih-alih membuat lapisan yang tidak dipakai.

## 4. Bagian mana dari usulan AI yang saya tolak atau sederhanakan, dan mengapa?

Empat penolakan, semuanya tercatat di `docs/ai-challenge.md`:

**a. `AsyncNotifier<Result<T>>` kustom → ditolak.** AI mengusulkan tipe hasil
kustom yang membungkus sukses/gagal untuk setiap provider. Masalahnya, Riverpod
sudah punya `AsyncValue` dengan `loading`/`error`/`data`. Menambah `Result<T>`
berarti ada **dua** representasi kegagalan yang harus dijaga sinkron, dan
`state.when(...)` kehilangan gunanya karena `error` tidak akan pernah terisi.
Saya pakai `AsyncValue.guard` dan melempar `Failure`. Ini juga alasan `Failure`
saya buat `implements Exception` dan meng-override `toString()` — supaya bisa
masuk ke `guard` dan tampil benar di `SnackBar`.

**b. `ApiException` → diganti `sealed class Failure`.** Alasan utamanya bukan
gaya: `sealed` membuat `switch` atas `Failure` diperiksa tuntas compiler.
Menambah `NotFoundFailure` langsung menandai cabang yang belum ditangani —
itulah yang saya alami saat menambahkan jalur 404 pengumuman. `ApiException`
tidak memberi jaminan itu. Ditambah `asFailure()` sebagai jaring: kalau ada error
yang bukan `Failure` (mis. bug), UI menampilkan pesan umum, bukan detail internal.

**c. Method simulasi di kontrak produksi → dipisah.** AI memasukkan
`killRefreshToken` dan `expireAccessToken` ke kontrak repository. Konsekuensinya,
setiap implementasi nyata — Firebase Auth, backend kampus — terpaksa
menyediakan method simulasi yang tidak pernah dipakai di produksi. Itu
pelanggaran Interface Segregation, dan juga Liskov: implementasi nyata tidak
bisa menggantikan implementasi tiruan tanpa "merusak" kontrak. Saya buat kontrak
terpisah `AuthSimulation`, diimplementasikan kelas yang sama.

**d. `GetProfile` → dihapus.** Sudah dibahas di bagian 2.

**Yang saya sederhanakan:** AI menaruh wiring DI di provider tiap fitur (persis
seperti contoh codelab). Saya pindahkan ke satu `di/providers.dart`. Bukan karena
saran itu salah — pola codelab memang begitu, dan untuk proyek contoh ia cukup.
Tetapi dengan wiring tersebar, pertanyaan "apa saja dependensi aplikasi ini"
tidak punya jawaban di satu tempat, dan mengganti satu implementasi berarti
memburu beberapa file. Hasilnya bisa diperiksa: nol instansiasi kelas konkret di
luar `di/`.

**Yang saya terima tanpa perubahan** justru bagian terpentingnya: pemisahan tiga
layer, aturan dependensi, kontrak di domain, mapping hanya di model, dan
pengujian domain dengan repository palsu. Saya juga menambahkan dua hal yang
tidak disebut AI, keduanya karena menemukan **duplikasi** saat refactor:
`core/validators.dart` (aturan email/sandi ada di dua tempat) dan `core/format.dart`
(dua implementasi pemotongan token yang berbeda, 4 vs 6 karakter).

## Catatan penutup

Hal yang paling saya bawa dari minggu ini bukan strukturnya, melainkan
kebiasaan memverifikasi dengan alat, bukan dengan membaca. Tiga grep sterilitas
di README bukan formalitas — grep itu yang membuktikan klaim arsitekturnya.
Demikian pula tabel "usulan vs keputusan": nilainya ada pada kolom alasan, bukan
pada kolom keputusan.
