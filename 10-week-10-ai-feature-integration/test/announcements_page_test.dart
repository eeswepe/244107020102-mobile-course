import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:campus_notify/features/announcements/domain/entities/announcement.dart';
import 'package:campus_notify/features/announcements/presentation/pages/announcements_page.dart';
import 'package:campus_notify/features/announcements/presentation/providers/announcement_providers.dart';

Announcement _item(String id, String title, DateTime publishedAt) =>
    Announcement(
      id: id,
      title: title,
      body: 'isi $title',
      publishedAt: publishedAt,
    );

Widget _app(List<Announcement> items) {
  return ProviderScope(
    overrides: [
      // Widget test tidak butuh HTTP maupun server tiruan: provider daftar
      // diganti dengan data yang sudah diketahui.
      announcementsProvider.overrideWith((ref) async => items),
    ],
    child: MaterialApp(
      home: const AnnouncementsPage(),
      // Navigasi ke detail diuji manual; di test ini cukup rute pengganti.
    ),
  );
}

void main() {
  final items = <Announcement>[
    _item('1', 'Jadwal kuliah berubah', DateTime(2026, 9, 27)),
    _item('2', 'JADWAL ujian tengah semester', DateTime(2026, 10, 5)),
    _item('3', 'Pendaftaran KRS', DateTime(2026, 8, 25)),
  ];

  testWidgets('menampilkan daftar awal dan jumlahnya', (tester) async {
    await tester.pumpWidget(_app(items));
    await tester.pumpAndSettle();

    expect(find.text('3 pengumuman'), findsOneWidget);
    expect(find.text('Jadwal kuliah berubah'), findsOneWidget);
    expect(find.text('Pendaftaran KRS'), findsOneWidget);
  });

  testWidgets('mengetik query menyaring daftar tanpa membedakan kapitalisasi', (
    tester,
  ) async {
    await tester.pumpWidget(_app(items));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'JADWAL');
    await tester.pumpAndSettle();

    expect(find.text('2 pengumuman cocok dengan "JADWAL"'), findsOneWidget);
    expect(find.text('Jadwal kuliah berubah'), findsOneWidget);
    expect(find.text('JADWAL ujian tengah semester'), findsOneWidget);
    expect(find.text('Pendaftaran KRS'), findsNothing);
  });

  testWidgets('query tanpa hasil menampilkan empty state dan tombol hapus', (
    tester,
  ) async {
    await tester.pumpWidget(_app(items));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'zzz-tak-ada');
    await tester.pumpAndSettle();

    expect(
      find.text('Tidak ada pengumuman yang cocok dengan "zzz-tak-ada".'),
      findsOneWidget,
    );
    expect(find.text('Jadwal kuliah berubah'), findsNothing);
    expect(find.text('Hapus pencarian'), findsOneWidget);
  });

  testWidgets('tombol Hapus pencarian mengembalikan daftar penuh', (
    tester,
  ) async {
    await tester.pumpWidget(_app(items));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'zzz-tak-ada');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hapus pencarian'));
    await tester.pumpAndSettle();

    expect(find.text('3 pengumuman'), findsOneWidget);
    expect(find.text('Pendaftaran KRS'), findsOneWidget);
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller?.text,
      isEmpty,
    );
  });

  testWidgets('memilih urutan Terlama membalik urutan tanggal', (tester) async {
    await tester.pumpWidget(_app(items));
    await tester.pumpAndSettle();

    // Urutan bawaan (newest): 5 Okt, 27 Sep, 25 Agu.
    final newestTitles = tester
        .widgetList<Text>(find.byType(Text))
        .map((text) => text.data)
        .whereType<String>()
        .toList();
    expect(
      newestTitles.indexOf('JADWAL ujian tengah semester'),
      lessThan(newestTitles.indexOf('Pendaftaran KRS')),
    );

    await tester.tap(find.text('Terlama'));
    await tester.pumpAndSettle();

    final oldestTitles = tester
        .widgetList<Text>(find.byType(Text))
        .map((text) => text.data)
        .whereType<String>()
        .toList();
    expect(
      oldestTitles.indexOf('Pendaftaran KRS'),
      lessThan(oldestTitles.indexOf('JADWAL ujian tengah semester')),
    );
  });

  testWidgets('tidak overflow di layar 360dp', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_app(items));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Terbaru'), findsOneWidget);
    expect(find.text('Judul A–Z'), findsOneWidget);
  });

  testWidgets('empty state berbeda saat daftar memang kosong', (tester) async {
    await tester.pumpWidget(_app(const <Announcement>[]));
    await tester.pumpAndSettle();

    expect(find.text('Belum ada pengumuman.'), findsOneWidget);
    expect(find.text('Hapus pencarian'), findsNothing);
  });
}
