import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../features/announcements/data/datasources/announcement_cache.dart';
import '../features/announcements/data/repositories/announcement_repository_impl.dart';
import '../features/announcements/domain/repositories/announcement_repository.dart';
import '../features/announcements/domain/usecases/get_announcement.dart';
import '../features/announcements/domain/usecases/search_announcements.dart';
import '../features/assistant/data/repositories/ai_key_store.dart';
import '../features/assistant/data/repositories/assistant_repository_impl.dart';
import '../features/assistant/domain/repositories/assistant_repository.dart';
import '../features/assistant/domain/usecases/ask_assistant.dart';
import '../features/auth/data/datasources/mock_auth_api.dart';
import '../features/auth/data/repositories/auth_repository_impl.dart';
import '../features/auth/data/repositories/secure_session_repository.dart';
import '../features/auth/domain/repositories/auth_repository.dart';
import '../features/auth/domain/repositories/auth_simulation.dart';
import '../features/auth/domain/repositories/session_repository.dart';
import '../features/auth/domain/usecases/login.dart';
import '../features/auth/domain/usecases/logout.dart';
import '../features/auth/domain/usecases/restore_session.dart';
import '../features/notifications/data/repositories/fcm_notification_repository.dart';
import '../features/notifications/domain/repositories/notification_repository.dart';
import '../features/profile/data/repositories/profile_repository_impl.dart';
import '../features/profile/domain/repositories/profile_repository.dart';
import '../shared/network/api_client.dart';
import '../shared/network/mock_campus_api.dart';

/// Composition root: **satu-satunya** tempat kelas konkret diinstansiasi.
///
/// Sebelum refactor, wiring tersebar di `providers/auth_provider.dart`,
/// `providers/profile_provider.dart`, dan `providers/push_provider.dart`.
/// Akibatnya tidak ada satu tempat untuk melihat "apa yang dipakai aplikasi
/// ini", dan mengganti satu implementasi berarti menyentuh beberapa file.
///
/// Aturan yang dipegang di sini:
/// - provider `Provider<Abstraksi>` selalu mengembalikan **kontrak domain**;
/// - hanya file ini yang mengimpor kelas `*Impl`/`*RepositoryImpl`;
/// - presentation tidak pernah mengimpor file ini untuk hal selain membaca
///   provider (tidak ada kelas konkret yang bocor ke widget).

/// Sinyal bahwa sesi tidak bisa dipulihkan lagi (refresh token mati).
///
/// Interceptor tidak boleh mengimpor provider presentation, jadi ia hanya
/// mengirim sinyal. `AuthNotifier` yang mendengarkan sinyal ini dan
/// memindahkan status login ke `false`.
class SessionExpirySignal {
  final _controller = StreamController<void>.broadcast();

  Stream<void> get stream => _controller.stream;

  void trigger() => _controller.add(null);

  void dispose() => _controller.close();
}

/// Nomor revisi sesi.
///
/// Naik setiap kali identitas pengguna berubah: login berhasil, logout, atau
/// sesi kedaluwarsa. Provider yang datanya **milik pengguna tertentu**
/// mengawasi nilai ini.
///
/// Ini memperbaiki bug yang ditemukan saat refactor: `profileProvider`
/// menyimpan pesan error "sesi berakhir" dari pengguna sebelumnya, dan pesan
/// itu tetap tampil setelah pengguna login lagi karena provider tidak pernah
/// dimuat ulang. Bug yang sama ada di project Minggu 6.
class SessionRevision extends Notifier<int> {
  @override
  int build() => 0;

  void bump() => state = state + 1;
}

final sessionRevisionProvider = NotifierProvider<SessionRevision, int>(
  SessionRevision.new,
);

/// Penghitung berapa kali sesi berhasil di-refresh.
///
/// Dipakai sebagai bukti di layar bahwa jalur 401 -> refresh -> retry benar
/// benar dilewati. Nilainya berasal dari interceptor, bukan dari server
/// tiruan, sehingga angkanya tetap bermakna pada aplikasi sungguhan
/// (mis. dikirim ke telemetri).
class SessionRefreshCounter {
  int value = 0;

  void reset() => value = 0;

  void increment() => value++;
}

final sessionExpirySignalProvider = Provider<SessionExpirySignal>((ref) {
  final signal = SessionExpirySignal();
  ref.onDispose(signal.dispose);
  return signal;
});

final sessionRefreshCounterProvider = Provider<SessionRefreshCounter>(
  (ref) => SessionRefreshCounter(),
);

// ---------------------------------------------------------------------------
// Lapisan data
// ---------------------------------------------------------------------------

final secureStorageProvider = Provider<FlutterSecureStorage>(
  (ref) => const FlutterSecureStorage(),
);

final sessionRepositoryProvider = Provider<SessionRepository>(
  (ref) => SecureSessionRepository(storage: ref.watch(secureStorageProvider)),
);

final mockAuthApiProvider = Provider<MockAuthApi>((ref) => MockAuthApi());

/// Bertipe konkret agar [authSimulationProvider] bisa mengambil kontrak
/// simulasi tanpa `as`; sebagai [AuthRepository] ia tetap memenuhi kontrak
/// domain karena `AuthRepositoryImpl implements AuthRepository`.
final authRepositoryImplProvider = Provider<AuthRepositoryImpl>(
  (ref) => AuthRepositoryImpl(api: ref.watch(mockAuthApiProvider)),
);

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => ref.watch(authRepositoryImplProvider),
);

/// Kontrak terpisah untuk tombol demo "matikan refresh token".
///
/// Dipisah dari [AuthRepository] supaya implementasi produksi tidak dipaksa
/// menyediakan metode simulasi (pelanggaran Interface Segregation).
final authSimulationProvider = Provider<AuthSimulation>(
  (ref) => ref.watch(authRepositoryImplProvider),
);

/// Server kampus tiruan; pada aplikasi nyata provider ini dihapus dan
/// [dioProvider] memakai koneksi HTTPS langsung.
final mockCampusApiProvider = Provider<MockCampusApi>((ref) => MockCampusApi());

final dioProvider = Provider<Dio>((ref) {
  final dio = buildApiClient(
    sessions: ref.watch(sessionRepositoryProvider),
    auth: ref.watch(authRepositoryProvider),
    adapter: ref.watch(mockCampusApiProvider),
    onSessionExpired: () => ref.read(sessionExpirySignalProvider).trigger(),
    onSessionRefreshed: () =>
        ref.read(sessionRefreshCounterProvider).increment(),
  );
  ref.onDispose(dio.close);
  return dio;
});

final announcementCacheProvider = Provider<AnnouncementCache>(
  (ref) => AnnouncementCache(),
);

final announcementRepositoryProvider = Provider<AnnouncementRepository>(
  (ref) => AnnouncementRepositoryImpl(
    ref.watch(dioProvider),
    cache: ref.watch(announcementCacheProvider),
  ),
);

final profileRepositoryProvider = Provider<ProfileRepository>(
  (ref) => ProfileRepositoryImpl(ref.watch(dioProvider)),
);

final notificationRepositoryProvider = Provider<NotificationRepository>((ref) {
  final repository = FcmNotificationRepository();
  ref.onDispose(repository.dispose);
  return repository;
});

/// Dio khusus AI, **tanpa** interceptor sesi kampus.
///
/// Endpoint AI memakai API key sendiri; 401 di sini berarti key salah, bukan
/// access token kampus kedaluwarsa. Memakai Dio yang sama akan membuat
/// interceptor mencoba refresh token kampus untuk request AI — efek samping
/// yang tidak diinginkan.
final aiDioProvider = Provider<Dio>((ref) {
  final dio = Dio(
    BaseOptions(
      baseUrl: 'https://example-campus-api.test',
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 20),
      headers: {'Accept': 'application/json'},
    ),
  );
  dio.httpClientAdapter = ref.watch(mockCampusApiProvider);
  ref.onDispose(dio.close);
  return dio;
});

final aiKeyStoreProvider = Provider<AiKeyStore>(
  (ref) => AiKeyStore(ref.watch(secureStorageProvider)),
);

final assistantRepositoryProvider = Provider<AssistantRepository>(
  (ref) => AssistantRepositoryImpl(
    ref.watch(aiDioProvider),
    ref.watch(aiKeyStoreProvider),
  ),
);

// ---------------------------------------------------------------------------
// Alat bantu pengembangan
// ---------------------------------------------------------------------------

/// Aksi yang hanya ada selama pengembangan, dikumpulkan di satu tempat.
///
/// Tombol "kedaluwarsakan access token" dan "matikan refresh token" perlu
/// menyentuh server tiruan, sedangkan presentation tidak boleh menyentuh
/// lapisan data langsung. Kelas ini menjadi satu-satunya jembatan, dan ia
/// ikut terhapus saat backend sungguhan dipakai.
class DevHarness {
  const DevHarness(this._ref);

  final Ref _ref;

  /// Menandai access token yang sedang tersimpan sebagai kedaluwarsa di sisi
  /// server tiruan, sehingga request berikutnya dijawab 401.
  Future<void> expireCurrentAccessToken() async {
    final session = await _ref.read(sessionRepositoryProvider).read();
    _ref.read(mockCampusApiProvider).expireAccessToken(session?.access);
  }

  /// Membuat refresh token selalu ditolak, seolah dicabut server.
  void killRefreshToken() =>
      _ref.read(authSimulationProvider).killRefreshToken();

  void resetServerState() => _ref.read(mockCampusApiProvider).reset();
}

final devHarnessProvider = Provider<DevHarness>((ref) => DevHarness(ref));

// ---------------------------------------------------------------------------
// Use case (domain)
// ---------------------------------------------------------------------------

final loginProvider = Provider<Login>(
  (ref) => Login(
    ref.watch(authRepositoryProvider),
    ref.watch(sessionRepositoryProvider),
  ),
);

final logoutProvider = Provider<Logout>(
  (ref) => Logout(
    ref.watch(sessionRepositoryProvider),
    // Server tiruan tidak menyimpan status, tetapi penghitung 401-nya perlu
    // direset agar angka di layar tidak menumpuk antar sesi.
    onCleared: () => ref.read(mockCampusApiProvider).reset(),
  ),
);

final restoreSessionProvider = Provider<RestoreSession>(
  (ref) => RestoreSession(ref.watch(sessionRepositoryProvider)),
);

final getAnnouncementProvider = Provider<GetAnnouncement>(
  (ref) => GetAnnouncement(ref.watch(announcementRepositoryProvider)),
);

final searchAnnouncementsProvider = Provider<SearchAnnouncements>(
  (ref) => const SearchAnnouncements(),
);

final askAssistantProvider = Provider<AskAssistant>(
  (ref) => AskAssistant(ref.watch(assistantRepositoryProvider)),
);
