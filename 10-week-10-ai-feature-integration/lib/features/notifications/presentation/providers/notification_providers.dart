import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../di/providers.dart';
import '../../domain/entities/push_status.dart';

/// Menyiapkan izin, local notification channel, token FCM, dan langganan topik.
///
/// Seluruh detail Firebase berada di `data/repositories/`
/// (`FcmNotificationRepository`). Notifier ini hanya memanggil kontrak dan
/// menyimpan hasilnya — sebelum refactor ia mencampur keduanya.
class PushNotifier extends AsyncNotifier<PushStatus> {
  @override
  Future<PushStatus> build() {
    final notifications = ref.watch(notificationRepositoryProvider);

    return notifications.initialise(
      onTokenRegistered: (token) async {
        // Token dikirim ke backend, bukan sekadar dicetak ke log: tanpa ini
        // backend tidak punya tujuan untuk mengirim notifikasi.
        await ref
            .read(dioProvider)
            .post<Map<String, dynamic>>(
              '/devices',
              data: {'fcm_token': token, 'platform': 'android'},
            );
      },
    );
  }
}

final pushProvider = AsyncNotifierProvider<PushNotifier, PushStatus>(
  PushNotifier.new,
  retry: (retryCount, error) => null,
);
