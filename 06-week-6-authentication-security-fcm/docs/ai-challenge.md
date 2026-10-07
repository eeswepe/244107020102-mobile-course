# AI Challenge

## Tujuan

Membuat draf `PushService` untuk Campus Notification App, lalu membuktikan
perilakunya di perangkat. Bug FCM yang paling mahal (token basi, klik nyasar,
banner ganda) tidak terlihat dari membaca kode, jadi seluruh draf AI di sini
diperiksa dan diuji ulang.

## Prompt

```text
Aplikasi Flutter Campus Notification App.
Stack: firebase_messaging, flutter_local_notifications,
flutter_secure_storage, go_router, Riverpod.
Buatkan PushService dengan:
- requestPermission + getToken + onTokenRefresh (kirim ke POST /devices)
- onMessage (tampilkan local notification manual)
- onMessageOpenedApp + getInitialMessage (navigasi ke data.route)
- subscribe/unsubscribe topic pengumuman-kampus
- background handler top-level dengan @pragma('vm:entry-point')
Tandai bagian yang BERBEDA untuk Android 13+ vs iOS,
dan bagian yang tidak boleh mengakses BuildContext.
```

## Ringkasan Jawaban AI

Draf AI membagi `PushService` menjadi tujuh bagian: `init()`,
`requestPermission()`, `getToken()` + `onTokenRefresh`, `onMessage`,
`onMessageOpenedApp` + `getInitialMessage`, `subscribeTopic`, dan background
handler. Bagian yang menurut AI tidak boleh mengakses `BuildContext`: seluruh
tujuh bagian, dengan alasan yang berbeda-beda (dipanggil sebelum `runApp`,
callback plugin, atau isolate terpisah).

Perbedaan Android 13+ vs iOS menurut AI:

| Aspek | Android 13+ | iOS |
| --- | --- | --- |
| Permission | dialog runtime `POST_NOTIFICATIONS` | dialog alert/badge/sound |
| Manifest | butuh `<uses-permission>` | butuh capability Push + APNs key |
| Foreground | banner tidak otomatis, tampilkan manual | bisa diatur `setForegroundPresentationOptions` |
| Token | langsung siap | tunggu APNs token dulu |
| Background | data-only perlu handler manual | butuh `content-available: 1` |
| Channel | wajib membuat channel | tidak ada konsep channel |

## Verifikasi Klaim AI

### 1. Handler background wajib top-level — terbukti benar

Dokumentasi `onBackgroundMessage` di `lib/src/messaging.dart` paket
`firebase_messaging` 16.7.0:

> This provided handler must be a top-level function and cannot be anonymous
> otherwise an `ArgumentError` will be thrown.

Kode saya sudah memakai fungsi top-level dan mendaftarkannya sebelum `runApp`.
Tidak ada perubahan yang diperlukan.

### 2. `@pragma('vm:entry-point')` — terbukti benar

Contoh resmi paket (baris 46–47 `example/lib/main.dart`) memuat anotasi itu
beserta komentarnya:

> Be sure to annotate the handler with `@pragma('vm:entry-point')` above the
> function declaration.

### 3. `Firebase.initializeApp()` di dalam background handler — AI benar, dan
ini kesalahan saya

Contoh resmi memanggilnya di baris 49 dengan komentar:

> make sure you call `initializeApp` before using other Firebase services

Draf pertama saya **tidak** memanggilnya, dengan asumsi init di `main()`
sudah cukup. Itu salah: handler berjalan di isolate terpisah yang tidak
mewarisi hasil `initializeApp()` dari isolate utama. Sudah diperbaiki.

### 4. Klaim "init local notification di isolate handler" — tidak diverifikasi

AI menulis bahwa plugin local notification perlu diinisialisasi ulang di
dalam isolate background karena "plugin tidak share state". Saya **tidak
memverifikasi** ini, dan handler saya sengaja kosong (tidak menampilkan
notifikasi), sehingga klaim tersebut tidak berpengaruh pada kode ini. Dicatat
sebagai batas verifikasi.

### 5. Klaim iOS (APNs token, `content-available`) — tidak diuji

Seluruh pengujian dilakukan di emulator Android. Klaim khusus iOS tidak
diverifikasi sama sekali dan tidak dijadikan dasar keputusan apa pun.

## Perbaikan Manual atas Draf AI

Tiga hal yang harus saya perbaiki setelah draf AI diterapkan dan diuji:

### a. `pendingDeepLink` di-set tetapi tidak pernah dieksekusi

Draf AI menyimpan payload klik banner foreground ke variabel, lalu membaca
variabel itu di `handleTerminated`. Akibatnya, klik banner **tidak berpindah
halaman sama sekali** saat aplikasi sedang foreground — terbukti saat diuji di
perangkat: banner diketuk, layar tetap di halaman utama.

Perbaikan: payload diteruskan lewat `StreamController.broadcast()` yang
didengarkan router:

```dart
final _deepLinkController = StreamController<String>.broadcast();
Stream<String> get deepLinks => _deepLinkController.stream;
```

dan di `main.dart`:

```dart
final subscription = push.deepLinks.listen(router.go);
ref.onDispose(subscription.cancel);
```

Setelah perbaikan, klik banner foreground membuka `/pengumuman/3` dengan benar.

### b. Deep link dari notifikasi lokal saat terminated tidak tertangani

Draf AI hanya memeriksa `FirebaseMessaging.getInitialMessage()`, yang
mengembalikan pesan FCM. Kalau aplikasi dibuka dari notifikasi lokal buatan
sendiri (kasus foreground yang lalu di-terminate), payload-nya tidak terbaca.
Perbaikan: tambahkan pemeriksaan
`FlutterLocalNotificationsPlugin.getNotificationAppLaunchDetails()`.

### c. Background handler belum menginisialisasi Firebase

Dijelaskan pada poin 3 di atas.

## Keputusan yang Saya Ambil Sendiri

- **Handler background sengaja kosong.** Codelab meminta handler mencatat
  ringan, tetapi menyimpan state dari isolate background menambah jalur
  kegagalan yang tidak bisa saya uji dengan baik. Navigasi tetap dilakukan
  saat klik, sesuai anjuran codelab.
- **Token FCM tidak dikirim ulang saat aplikasi dibuka berulang kali.**
  `initToken` hanya memanggil backend sekali di `build()` dan setiap kali
  `onTokenRefresh` terpicu. Ini menghindari banjir request `POST /devices`
  yang tidak perlu, tetapi berarti rotasi token yang tidak terdeteksi listener
  baru akan terkirim pada pembukaan berikutnya.
- **Deep link disaring daftar rute yang dikenal** (`routeFromMessage`),
  berbeda dari draf AI yang langsung memakai `data['route']` apa adanya.
  Payload dari luar tidak boleh bisa mengarahkan aplikasi ke halaman
  sembarangan.

## Hasil Testing

```text
flutter analyze  -> No issues found!
flutter test     -> All tests passed! (19 test)
```

19 test mencakup `routeFromMessage` (payload kosong, tanpa slash, rute asing,
nilai bukan String), `friendlyApiError` (401, timeout, 500, kebocoran token),
`TokenStore.mask`, `AuthRepository` (validasi login, refresh dicabut), dan
interceptor refresh-once-on-401 termasuk kasus token yang tetap ditolak
sehingga sesi dibersihkan.

Pengujian perangkat (emulator Android 15) membuktikan ketiga app state dan
deep link-nya; tabelnya ada di README.

## Kesimpulan

Draf AI benar pada struktur besar `PushService` dan pada dua detail penting
yang mudah terlewat (`@pragma('vm:entry-point')` dan top-level handler).
Draf itu juga benar bahwa `Firebase.initializeApp()` wajib di dalam handler
background — kesalahan yang sempat saya buat karena menganggap init di
`main()` sudah cukup.

Yang tidak bisa diandalkan dari draf AI adalah bagian yang hanya terlihat saat
dijalankan: rantai eksekusi deep link. Draf AI menyimpan payload tanpa
mengeksekusinya, dan itu menghasilkan bug "banner bisa diketuk tetapi tidak
terjadi apa-apa" yang tidak terdeteksi oleh `flutter analyze` maupun unit test
mana pun. Ketiga perbaikan manual di atas semuanya berasal dari pengujian di
perangkat, bukan dari membaca kode.
