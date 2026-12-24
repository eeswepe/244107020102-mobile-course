import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/failures.dart';
import '../../../../di/providers.dart';
import '../../domain/entities/profile.dart';

/// Status beranda: profil plus jumlah refresh sesi sebagai bukti.
///
/// Ini **state presentasi**, bukan entity domain: [sessionRefreshes] hanya
/// bermakna untuk layar bukti, dan tidak pernah dikirim ke mana pun.
class ProfileState {
  const ProfileState({required this.profile, required this.sessionRefreshes});

  final Profile profile;
  final int sessionRefreshes;
}

/// Memuat profil dan mencatat berapa kali sesi di-refresh selama pemuatan.
class ProfileNotifier extends AsyncNotifier<ProfileState> {
  @override
  Future<ProfileState> build() async {
    // Ikut berubah setiap identitas pengguna berganti. Tanpa ini, pesan
    // "sesi berakhir" dari sesi sebelumnya tetap tertinggal di layar setelah
    // pengguna login lagi — bug yang ditemukan saat refactor.
    ref.watch(sessionRevisionProvider);

    final counter = ref.watch(sessionRefreshCounterProvider);
    counter.reset();

    // Tanpa sesi, `/profile` pasti dijawab 401 dan pengguna hanya melihat
    // pesan error yang menyesatkan. Lebih baik berhenti di sini.
    final loggedIn = await ref.watch(restoreSessionProvider).call();
    if (!loggedIn) throw const AuthFailure('Belum masuk.');

    // Langsung ke repository, tanpa use case.
    //
    // Tidak ada aturan bisnis yang bisa dinyatakan untuk "ambil profil":
    // use case-nya hanya akan meneruskan panggilan. Codelab menandai pola itu
    // sebagai over-engineering, jadi ia sengaja tidak dibuat. Bandingkan
    // dengan `Login`, yang memang menggabungkan dua repository.
    final result = await ref.watch(profileRepositoryProvider).fetch();

    final failure = result.failure;
    if (failure != null) throw failure;

    return ProfileState(
      profile: result.profile!,
      sessionRefreshes: counter.value,
    );
  }

  /// Menandai access token saat ini kedaluwarsa di sisi server, lalu memuat
  /// ulang profil. Request pertama dijawab 401, interceptor menukar refresh
  /// token, request kedua berhasil.
  Future<void> simulateExpiredAccessToken() async {
    await ref.read(devHarnessProvider).expireCurrentAccessToken();
    ref.invalidateSelf();
    await future;
  }

  /// Mensimulasikan refresh token yang ikut mati (misalnya dicabut server).
  Future<void> simulateDeadRefreshToken() async {
    final harness = ref.read(devHarnessProvider);
    await harness.expireCurrentAccessToken();
    harness.killRefreshToken();
    ref.invalidateSelf();
    await future;
  }
}

final profileProvider = AsyncNotifierProvider<ProfileNotifier, ProfileState>(
  ProfileNotifier.new,
  retry: (retryCount, error) => null,
);
