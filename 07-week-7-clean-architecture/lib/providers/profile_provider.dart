import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/api_errors.dart';
import '../data/auth_repository.dart';
import 'auth_provider.dart';

/// Data profil yang dikembalikan server kampus tiruan.
class Profile {
  const Profile({required this.name, required this.email, required this.nim});

  final String name;
  final String email;
  final String nim;

  factory Profile.fromJson(Map<String, dynamic> json) {
    return Profile(
      name: json['name'] as String? ?? '',
      email: json['email'] as String? ?? '',
      nim: json['nim'] as String? ?? '',
    );
  }
}

/// Hasil satu pemanggilan `/profile`, termasuk bukti bahwa jalur refresh
/// benar-benar terpakai.
class ProfileResult {
  const ProfileResult({
    required this.profile,
    required this.unauthorizedHits,
  });

  final Profile profile;

  /// Berapa kali server menjawab 401 selama pemanggilan ini.
  final int unauthorizedHits;
}

class ProfileNotifier extends AsyncNotifier<ProfileResult> {
  @override
  Future<ProfileResult> build() async {
    final dio = ref.watch(dioProvider);
    final api = ref.watch(mockCampusApiProvider);
    api.unauthorizedCount = 0;

    final response = await dio.get<Map<String, dynamic>>('/profile');
    return ProfileResult(
      profile: Profile.fromJson(response.data ?? const {}),
      unauthorizedHits: api.unauthorizedCount,
    );
  }

  /// Menandai access token saat ini sebagai kedaluwarsa di sisi server,
  /// lalu memuat ulang profil. Request pertama akan dijawab 401, interceptor
  /// menukar refresh token, dan request kedua berhasil.
  Future<void> simulateExpiredAccessToken() async {
    final store = ref.read(tokenStoreProvider);
    ref.read(mockCampusApiProvider).expireAccessToken(await store.readAccess());
    ref.invalidateSelf();
    await future;
  }

  /// Mensimulasikan refresh token yang ikut mati (misalnya dicabut server).
  Future<void> simulateDeadRefreshToken() async {
    final store = ref.read(tokenStoreProvider);
    ref.read(mockCampusApiProvider).expireAccessToken(await store.readAccess());
    ref.read(authRepositoryProvider).killRefreshToken();
    ref.invalidateSelf();
    await future;
  }
}

final profileProvider = AsyncNotifierProvider<ProfileNotifier, ProfileResult>(
  ProfileNotifier.new,
  retry: (retryCount, error) => null,
);

/// Pesan ramah untuk kegagalan pemuatan profil.
final profileErrorProvider = Provider.family<String, Object>((ref, error) {
  return friendlyApiError(error);
});

/// Dipakai layar untuk memastikan kegagalan auth dikenali sebagai
/// [AuthException] dan bukan error tak terduga.
bool isAuthFailure(Object error) => error is AuthException;
