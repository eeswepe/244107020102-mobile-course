import 'dart:io';

import 'package:campus_notify/app/campus_app.dart';
import 'package:campus_notify/features/auth/data/sources/token_store.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path_provider/path_provider.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

// Alur utama Campus Notify di emulator: login (invalid lalu valid) ->
// feed pengumuman -> detail -> kembali -> logout.
// `tool/run_app_test.py` menangkap layar setiap baris SCREENSHOT:<nama>.

/// Tunggu kondisi asinkron (sesi, latensi feed) tanpa delay tetap.
Future<void> waitFor(WidgetTester tester, Finder finder) async {
  for (var i = 0; i < 150 && finder.evaluate().isEmpty; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  expect(finder, findsWidgets);
}

/// Tutup keyboard dulu agar tombol tidak tertutup, lalu tekan.
Future<void> tapVisible(WidgetTester tester, Finder finder) async {
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pumpAndSettle();
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
}

/// Beri waktu skrip host mengambil screenshot dari emulator.
Future<void> screenshot(WidgetTester tester, String name) async {
  await tester.pumpAndSettle();
  debugPrint('SCREENSHOT:$name');
  await tester.runAsync(() => Future<void>.delayed(const Duration(seconds: 2)));
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('data sesi native terlindungi dan logout menghapus sesi', (
    tester,
  ) async {
    final store = TokenStore();
    const storage = FlutterSecureStorage();
    const syntheticAccess = 'week15-encryption-probe-access';
    const syntheticRefresh = 'week15-encryption-probe-refresh';
    await store.clear();
    try {
      await storage.write(key: 'access_token', value: 'week15-old-access');
      await storage.write(key: 'refresh_token', value: 'week15-old-refresh');
      expect(await store.readSession(), isNull);
      expect(await storage.read(key: 'access_token'), isNull);
      expect(await storage.read(key: 'refresh_token'), isNull);

      await store.save(access: syntheticAccess, refresh: syntheticRefresh);
      final restored = await TokenStore().readSession();
      expect(restored?.access == syntheticAccess, isTrue);
      expect(restored?.refresh == syntheticRefresh, isTrue);

      final support = await getApplicationSupportDirectory();
      final prefs = Directory('${support.parent.path}/shared_prefs');
      final contents =
          await tester.runAsync(() async {
            final deadline = DateTime.now().add(const Duration(seconds: 5));
            while (DateTime.now().isBefore(deadline)) {
              final entries = await prefs
                  .list()
                  .where((entry) => entry is File)
                  .toList();
              final values = <String>[];
              for (final entry in entries.cast<File>()) {
                if (await entry.exists()) {
                  values.add(await entry.readAsString());
                }
              }
              if (values.any((xml) => xml.contains('campus_session_v2'))) {
                return values;
              }
              await Future<void>.delayed(const Duration(milliseconds: 50));
            }
            return <String>[];
          }) ??
          [];
      expect(
        contents,
        isNotEmpty,
        reason: 'Storage sesi belum tertulis ke disk',
      );
      expect(contents.any((xml) => xml.contains(syntheticAccess)), isFalse);
      expect(contents.any((xml) => xml.contains(syntheticRefresh)), isFalse);
    } finally {
      await store.clear();
    }
    expect(await TokenStore().readSession(), isNull);
    debugPrint('SECURITY: native storage and logout passed');
  }, skip: !Platform.isAndroid);

  testWidgets('login, buka pengumuman, kembali, lalu logout', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: CampusApp()));
    final login = find.byKey(const Key('login-submit-button'));
    final logout = find.byTooltip('Keluar');
    for (var i = 0; i < 100; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      if (login.evaluate().isNotEmpty || logout.evaluate().isNotEmpty) break;
    }
    // Sesi dari run sebelumnya tersimpan di secure storage: mulai dari login.
    if (logout.evaluate().isNotEmpty) {
      await tester.tap(logout);
      await waitFor(tester, login);
    }

    // Input invalid ditolak di form.
    await tester.enterText(find.byKey(const Key('login-email-field')), 'demo@');
    await tester.enterText(
      find.byKey(const Key('login-password-field')),
      '123',
    );
    await tapVisible(tester, login);
    await tester.pumpAndSettle();
    expect(find.text('Masukkan email yang valid'), findsOneWidget);
    expect(find.text('Minimal 6 karakter'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('login-email-field')), '');
    await tester.enterText(find.byKey(const Key('login-password-field')), '');
    FocusManager.instance.primaryFocus?.unfocus();
    await screenshot(tester, 'login_invalid');

    // Input valid masuk ke beranda.
    await tester.enterText(
      find.byKey(const Key('login-email-field')),
      'demo@kampus.test',
    );
    await tester.enterText(
      find.byKey(const Key('login-password-field')),
      '123456',
    );
    await tapVisible(tester, login);
    await waitFor(tester, logout);

    final tile = find.byKey(const ValueKey('announcement-tile-3'));
    final feed = find.descendant(
      of: find.byType(CustomScrollView),
      matching: find.byType(Scrollable),
    );
    await waitFor(tester, feed);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(tile, 300, scrollable: feed.first);
    await Scrollable.ensureVisible(tester.element(tile), alignment: 0.4);
    await tester.pumpAndSettle();
    expect(find.text('Jadwal kuliah berubah'), findsWidgets);
    await screenshot(tester, 'home_feed');

    await tester.tap(tile);
    await waitFor(tester, find.textContaining('Ruang A2'));
    expect(find.text('Pengumuman #3'), findsOneWidget);
    await screenshot(tester, 'announcement_detail');

    await tester.tap(find.byIcon(Icons.arrow_back));
    await waitFor(tester, tile);

    await tester.tap(logout);
    await waitFor(tester, login);
    expect(find.text('Pengumuman kampus'), findsOneWidget);
    expect(await TokenStore().readSession(), isNull);
    await screenshot(tester, 'logout');
  });
}
