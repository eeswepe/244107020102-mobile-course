import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../di/providers.dart';
import '../../domain/entities/session.dart';

/// Status login aplikasi.
///
/// `true` berarti sesi lengkap tersedia di penyimpanan. Keputusan itu sendiri
/// diambil oleh use case [RestoreSession] — notifier ini hanya menyimpan
/// hasilnya untuk UI.
class AuthNotifier extends AsyncNotifier<bool> {
  @override
  Future<bool> build() async {
    // Interceptor tidak boleh mengimpor provider presentation, jadi ia
    // mengirim sinyal. Di sini sinyal itu diterjemahkan menjadi status login.
    final signal = ref.watch(sessionExpirySignalProvider);
    final subscription = signal.stream.listen((_) {
      // Sesi hilang: provider milik pengguna harus berhenti menyajikan data
      // lama sebelum pengguna login lagi.
      ref.read(sessionRevisionProvider.notifier).bump();
      // Selama build() masih berjalan, `state` belum boleh ditulis.
      if (!state.isLoading) state = const AsyncData(false);
    });
    ref.onDispose(subscription.cancel);

    return ref.watch(restoreSessionProvider).call();
  }

  Future<void> login(String email, String password) async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      final result = await ref.read(loginProvider).call(
            email: email,
            password: password,
          );
      // Failure adalah Exception, sehingga `guard` menangkapnya dan UI
      // menerima pesan yang sudah ramah pengguna.
      final failure = result.failure;
      if (failure != null) throw failure;
      return true;
    });

    // Sesi baru berarti identitas pengguna berubah: provider seperti
    // `profileProvider` harus memuat ulang, bukan menampilkan sisa data atau
    // error dari sesi sebelumnya.
    if (state.value ?? false) {
      ref.read(sessionRevisionProvider.notifier).bump();
    }
  }

  Future<void> logout() async {
    await ref.read(logoutProvider).call();
    state = const AsyncData(false);
    ref.read(sessionRevisionProvider.notifier).bump();
  }
}

final authStateProvider = AsyncNotifierProvider<AuthNotifier, bool>(
  AuthNotifier.new,
  retry: (retryCount, error) => null,
);

/// Sesi yang tersimpan, untuk kartu bukti di beranda.
///
/// Sebelum refactor, widget memanggil `TokenStore.readAccess()` langsung dari
/// `build()`. Sekarang widget membaca provider ini, dan provider membaca
/// **kontrak** [SessionRepository] dari domain.
final currentSessionProvider = FutureProvider<Session?>((ref) async {
  // Ikut menyegar saat login/logout supaya kartu tidak menampilkan sesi lama.
  await ref.watch(authStateProvider.future);
  return ref.watch(sessionRepositoryProvider).read();
});
