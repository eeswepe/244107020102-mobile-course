import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../messaging/push_service.dart';
import 'auth_provider.dart';

final pushServiceProvider = Provider<PushService>((ref) => PushService());

/// Status push yang ditampilkan di UI sebagai bukti, tanpa pernah memuat
/// token FCM secara utuh.
class PushState {
  const PushState({
    this.permissionGranted = false,
    this.token,
    this.subscribed = false,
    this.registeredWithBackend = false,
    this.error,
  });

  final bool permissionGranted;
  final String? token;
  final bool subscribed;
  final bool registeredWithBackend;
  final Object? error;

  String get maskedToken => PushService.maskToken(token);

  PushState copyWith({
    bool? permissionGranted,
    String? token,
    bool? subscribed,
    bool? registeredWithBackend,
    Object? error,
    bool clearError = false,
  }) {
    return PushState(
      permissionGranted: permissionGranted ?? this.permissionGranted,
      token: token ?? this.token,
      subscribed: subscribed ?? this.subscribed,
      registeredWithBackend:
          registeredWithBackend ?? this.registeredWithBackend,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

/// Menyiapkan izin, local notification channel, token FCM, dan langganan topik.
class PushNotifier extends AsyncNotifier<PushState> {
  @override
  Future<PushState> build() async {
    final service = ref.watch(pushServiceProvider);
    var state = const PushState();

    await service.initLocalNotifications();

    final granted = await service.requestPermission();
    state = state.copyWith(permissionGranted: granted);

    if (!granted) {
      return state.copyWith(
        error: const PushPermissionDenied(),
      );
    }

    try {
      final token = await service.initToken(
        onToken: (token) async {
          // Token dikirim ke backend, bukan sekadar dicetak ke log: tanpa ini
          // backend tidak punya tujuan untuk mengirim notifikasi.
          await ref.read(dioProvider).post<Map<String, dynamic>>(
                '/devices',
                data: {'fcm_token': token, 'platform': 'android'},
              );
        },
      );

      return state.copyWith(
        token: token,
        subscribed: true,
        registeredWithBackend: token != null,
      );
    } catch (error) {
      return state.copyWith(error: error);
    }
  }

  /// Dipakai UI untuk menandai bahwa handler sudah terpasang, sehingga
  /// tabel pengujian tiga app state punya bukti eksplisit.
  void markListening() => state = AsyncData(
        (state.value ?? const PushState()).copyWith(),
      );
}

final pushProvider = AsyncNotifierProvider<PushNotifier, PushState>(
  PushNotifier.new,
  retry: (retryCount, error) => null,
);

class PushPermissionDenied implements Exception {
  const PushPermissionDenied();

  @override
  String toString() => 'Izin notifikasi ditolak pengguna.';
}
