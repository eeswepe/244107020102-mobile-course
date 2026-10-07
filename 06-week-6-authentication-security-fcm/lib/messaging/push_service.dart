import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../routes.dart';

/// Topik broadcast kampus.
///
/// Topik dipakai untuk siaran ke banyak penerima (semua mahasiswa, satu kelas,
/// satu UKM). Untuk pesan personal seperti nilai atau tagihan, selalu gunakan
/// token perangkat, bukan topik.
const kAnnouncementTopic = 'pengumuman-kampus';

/// Handler background **wajib** fungsi top-level, bukan method kelas.
///
/// Handler ini berjalan di isolate terpisah, sehingga tidak boleh menyentuh
/// `BuildContext`, Riverpod, atau state UI. Tugasnya hanya mencatat ringan;
/// navigasi dilakukan saat pengguna mengklik notifikasi.
///
/// Anotasi `@pragma('vm:entry-point')` mencegah handler di-tree-shake pada
/// release build.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  // Isolate baru tidak mewarisi hasil initializeApp() dari isolate utama,
  // jadi Firebase harus diinisialisasi ulang di sini sebelum service lain
  // (mis. penyimpanan ringan) dipakai.
  await Firebase.initializeApp();

  // Sengaja tidak ada akses UI di sini.
}

/// Rute yang tertunda dari klik notifikasi saat router belum siap.
String? pendingDeepLink;

/// Membungkus seluruh interaksi dengan FCM dan local notification.
///
/// Token tidak pernah dicetak utuh ke log: hanya bentuk terpotong lewat
/// [maskToken], agar tidak ikut terbawa ke logcat atau crash report.
class PushService {
  PushService({
    FirebaseMessaging? messaging,
    FlutterLocalNotificationsPlugin? localNotifications,
  })  : _messaging = messaging ?? FirebaseMessaging.instance,
        _local = localNotifications ?? FlutterLocalNotificationsPlugin();

  static const _channelId = 'pengumuman';
  static const _channelName = 'Pengumuman Kampus';

  final FirebaseMessaging _messaging;
  final FlutterLocalNotificationsPlugin _local;

  /// Rute dari klik notifikasi lokal (foreground).
  ///
  /// Tanpa stream ini, payload klik hanya tersimpan dan tidak pernah
  /// dieksekusi, sehingga banner bisa diketuk tetapi aplikasi tidak berpindah
  /// halaman.
  final _deepLinkController = StreamController<String>.broadcast();

  Stream<String> get deepLinks => _deepLinkController.stream;

  /// Token terakhir yang dikirim ke backend, dipakai UI sebagai bukti.
  String? lastToken;

  /// Dipanggil setiap token dikirim ke backend (termasuk saat token berubah).
  Future<void> Function(String token)? onTokenRegistered;

  static String maskToken(String? token) {
    if (token == null || token.isEmpty) return '(belum ada token)';
    if (token.length <= 8) return '****';
    return '${token.substring(0, 6)}…${token.substring(token.length - 4)}'
        ' (${token.length} karakter)';
  }

  /// Android 13+ dan iOS wajib meminta izin runtime sebelum notifikasi
  /// bisa tampil.
  Future<bool> requestPermission() async {
    final settings = await _messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
      announcement: false,
      carPlay: false,
      criticalAlert: false,
    );

    return settings.authorizationStatus == AuthorizationStatus.authorized ||
        settings.authorizationStatus == AuthorizationStatus.provisional;
  }

  /// Menyiapkan channel Android dan callback klik banner foreground.
  Future<void> initLocalNotifications() async {
    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    const ios = DarwinInitializationSettings();

    // Channel wajib dibuat eksplisit di Android 8+ agar banner foreground
    // memakai importance yang benar.
    final androidPlugin = _local.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    await androidPlugin?.createNotificationChannel(
      const AndroidNotificationChannel(
        _channelId,
        _channelName,
        description: 'Notifikasi pengumuman kampus',
        importance: Importance.high,
      ),
    );

    await _local.initialize(
      settings: const InitializationSettings(android: android, iOS: ios),
      onDidReceiveNotificationResponse: (response) {
        // Klik banner foreground -> langsung diteruskan ke router lewat
        // stream, bukan hanya disimpan.
        pendingDeepLink = response.payload;
        if (response.payload != null) {
          _deepLinkController.add(response.payload!);
        }
      },
    );
  }

  /// Mengambil token, mengirimnya ke backend, dan **memantau perubahan token**.
  ///
  /// Listener [onTokenRefresh] wajib ada: tanpa itu backend menyimpan token
  /// basi setelah reinstall, clear data, atau rotasi keamanan, dan notifikasi
  /// berhenti sampai ke perangkat.
  Future<String?> initToken({
    required Future<void> Function(String token) onToken,
    bool subscribeToTopic = true,
  }) async {
    final token = await _messaging.getToken();
    if (token != null) {
      lastToken = token;
      await onToken(token);
    }

    _messaging.onTokenRefresh.listen((refreshed) async {
      lastToken = refreshed;
      await onToken(refreshed);
    });

    if (subscribeToTopic) {
      await _messaging.subscribeToTopic(kAnnouncementTopic);
    }

    return token;
  }

  Future<void> unsubscribeFromTopic() =>
      _messaging.unsubscribeFromTopic(kAnnouncementTopic);

  /// Foreground: sistem **tidak** menampilkan banner otomatis, jadi banner
  /// lokal ditampilkan manual. Tanpa ini notifikasi tidak terlihat saat
  /// aplikasi sedang dibuka.
  void listenForeground(void Function(String route) go) {
    FirebaseMessaging.onMessage.listen((message) async {
      final route = routeFromMessage(message.data);

      await _local.show(
        id: message.hashCode,
        title: message.notification?.title ?? 'Pengumuman Kampus',
        body: message.notification?.body ?? '',
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            _channelId,
            _channelName,
            importance: Importance.high,
            priority: Priority.high,
          ),
        ),
        payload: route,
      );
    });

    // Background lalu diklik pengguna.
    FirebaseMessaging.onMessageOpenedApp.listen((message) {
      go(routeFromMessage(message.data));
    });
  }

  /// Terminated: aplikasi dibuka dari notifikasi.
  ///
  /// Dua sumber diperiksa: pesan FCM (`getInitialMessage`) dan notifikasi
  /// lokal yang dibuat aplikasi sendiri saat foreground
  /// (`getNotificationAppLaunchDetails`).
  Future<void> handleTerminated(void Function(String route) go) async {
    final initial = await _messaging.getInitialMessage();
    if (initial != null) {
      go(routeFromMessage(initial.data));
      return;
    }

    final launchDetails = await _local.getNotificationAppLaunchDetails();
    final launchPayload = launchDetails?.notificationResponse?.payload;
    if (launchDetails?.didNotificationLaunchApp == true &&
        launchPayload != null) {
      go(launchPayload);
      return;
    }

    final pending = pendingDeepLink;
    if (pending != null) {
      pendingDeepLink = null;
      go(pending);
    }
  }

  void dispose() {
    _deepLinkController.close();
  }
}
