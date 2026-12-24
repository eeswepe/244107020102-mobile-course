import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'core/routes.dart';
import 'di/providers.dart';
import 'features/announcements/presentation/pages/announcement_page.dart';
import 'features/announcements/presentation/pages/announcements_page.dart';
import 'features/assistant/presentation/pages/assistant_page.dart';
import 'features/auth/presentation/pages/login_page.dart';
import 'features/auth/presentation/providers/auth_providers.dart';
import 'features/profile/presentation/pages/home_page.dart';

/// Menjembatani perubahan status login Riverpod ke GoRouter.
///
/// GoRouter butuh `Listenable` untuk mengevaluasi ulang `redirect`; tanpa ini
/// pengguna yang logout akan tetap melihat halaman lama sampai ada navigasi.
class _AuthRefreshNotifier extends ChangeNotifier {
  _AuthRefreshNotifier(Ref ref) {
    _subscription = ref.listen<AsyncValue<bool>>(authStateProvider, (
      previous,
      next,
    ) {
      if (previous?.value != next.value) notifyListeners();
    });
  }

  late final ProviderSubscription<AsyncValue<bool>> _subscription;

  @override
  void dispose() {
    _subscription.close();
    super.dispose();
  }
}

/// Router aplikasi.
///
/// Router hidup di lapisan presentation karena ia menyusun halaman. Ia
/// bergantung pada [authStateProvider] untuk guard dan pada kontrak
/// notifikasi untuk deep link — bukan pada `PushService` konkret seperti
/// sebelum refactor.
final routerProvider = Provider<GoRouter>((ref) {
  final refresh = _AuthRefreshNotifier(ref);
  ref.onDispose(refresh.dispose);

  final notifications = ref.watch(notificationRepositoryProvider);

  final router = GoRouter(
    initialLocation: AppRoutes.home,
    refreshListenable: refresh,
    redirect: (context, state) {
      final loggedIn = ref.read(authStateProvider).value ?? false;
      final goingToLogin = state.matchedLocation == AppRoutes.login;

      if (!loggedIn && !goingToLogin) return AppRoutes.login;
      if (loggedIn && goingToLogin) return AppRoutes.home;
      return null;
    },
    routes: [
      GoRoute(
        path: AppRoutes.login,
        builder: (context, state) => const LoginPage(),
      ),
      GoRoute(
        path: AppRoutes.home,
        builder: (context, state) => const HomePage(),
      ),
      GoRoute(
        path: AppRoutes.assistant,
        builder: (context, state) => const AssistantPage(),
      ),
      GoRoute(
        path: AppRoutes.announcements,
        builder: (context, state) => const AnnouncementsPage(),
      ),
      GoRoute(
        path: AppRoutes.announcement,
        builder: (context, state) =>
            AnnouncementPage(id: state.pathParameters['id'] ?? ''),
      ),
    ],
  );

  // Listener pesan foreground dan klik notifikasi background.
  notifications.listen(router.go);

  // Klik banner lokal (foreground) diteruskan lewat stream ini.
  final subscription = notifications.deepLinks.listen(router.go);
  ref.onDispose(subscription.cancel);

  return router;
});

class CampusNotifyApp extends ConsumerStatefulWidget {
  const CampusNotifyApp({super.key, this.routerConfig});

  final GoRouter? routerConfig;

  @override
  ConsumerState<CampusNotifyApp> createState() => _CampusNotifyAppState();
}

class _CampusNotifyAppState extends ConsumerState<CampusNotifyApp> {
  @override
  void initState() {
    super.initState();
    // Rute dari notifikasi saat aplikasi terminated hanya bisa dibaca sekali,
    // jadi diproses setelah frame pertama agar router siap menerima `go`.
    WidgetsBinding.instance.addPostFrameCallback((_) => _handleTerminated());
  }

  Future<void> _handleTerminated() async {
    final GoRouter router = widget.routerConfig ?? ref.read(routerProvider);
    await ref.read(notificationRepositoryProvider).handleTerminated(router.go);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'Campus Notify',
      debugShowCheckedModeBanner: false,
      routerConfig: widget.routerConfig ?? ref.watch(routerProvider),
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.indigo),
        useMaterial3: true,
      ),
      darkTheme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.indigo,
          brightness: Brightness.dark,
        ),
        useMaterial3: true,
      ),
    );
  }
}
