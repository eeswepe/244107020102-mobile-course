import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'features/notifications/data/repositories/fcm_notification_repository.dart';

/// Bootstrap aplikasi.
///
/// Sengaja tetap setipis mungkin: inisialisasi platform dan pemasangan
/// handler background. Penyusunan halaman ada di `app.dart`, dan seluruh
/// wiring dependensi ada di `di/providers.dart`.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();

  // Handler background harus didaftarkan sebelum runApp agar pesan saat
  // aplikasi terminated tidak hilang.
  FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

  runApp(const ProviderScope(child: CampusNotifyApp()));
}
