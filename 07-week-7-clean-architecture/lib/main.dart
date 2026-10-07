import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'messaging/push_service.dart';
import 'pages/announcement_page.dart';
import 'pages/home_page.dart';
import 'pages/login_page.dart';
import 'providers/auth_provider.dart';
import 'providers/push_provider.dart';
import 'routes.dart';

/// Menjembatani perubahan status login Riverpod ke GoRouter.
///
/// GoRouter butuh `Listenable` untuk mengevaluasi ulang `redirect`; tanpa ini
/// pengguna yang logout akan tetap melihat halaman lama sampai ada navigasi.
class _AuthRefreshNotifier extends ChangeNotifier {
  _AuthRefreshNotifier(Ref ref) {
    _subscription = ref.listen<AsyncValue<bool>>(
      authStateProvider,
      (previous, next) {
        if (previous?.value != next.value) notifyListeners();
      },
    );
  }

  late final ProviderSubscription<AsyncValue<bool>> _subscription;

  @override
  void dispose() {
    _subscription.close();
    super.dispose();
  }
}

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = _AuthRefreshNotifier(ref);
  ref.onDispose(refresh.dispose);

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
        path: AppRoutes.announcement,
        builder: (context, state) => AnnouncementPage(
          id: state.pathParameters['id'] ?? '',
        ),
      ),
    ],
  );

  // Handler klik notifikasi didaftarkan setelah router siap, agar
  // getInitialMessage() (state terminated) bisa langsung mengarahkan rute.
  final push = ref.watch(pushServiceProvider);
  push.listenForeground(router.go);

  // Klik banner lokal (foreground) diteruskan lewat stream ini.
  final subscription = push.deepLinks.listen(router.go);
  ref.onDispose(subscription.cancel);

  return router;
});

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();

  // Handler background harus didaftarkan sebelum runApp agar pesan saat
  // aplikasi terminated tidak hilang.
  FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

  runApp(const ProviderScope(child: CampusNotifyApp()));
}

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
    await ref.read(pushServiceProvider).handleTerminated(router.go);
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
