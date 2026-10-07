import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:week5_offline_notes/data/local/note.dart';
import 'package:week5_offline_notes/widgets/note_tile.dart';

Widget _wrap(Widget child) {
  return MaterialApp(home: Scaffold(body: child));
}

void main() {
  testWidgets('NoteTile menampilkan badge belum tersinkron saat dirty',
      (tester) async {
    await tester.pumpWidget(
      _wrap(
        NoteTile(
          note: Note(
            id: 1,
            title: 'Belanja',
            updatedAt: DateTime(2026, 9, 18, 10, 30),
            dirty: true,
          ),
          onTap: () {},
        ),
      ),
    );

    expect(find.text('Belanja'), findsOneWidget);
    expect(find.text('belum tersinkron'), findsOneWidget);
    expect(find.byIcon(Icons.cloud_off), findsOneWidget);
  });

  testWidgets('NoteTile tanpa badge saat catatan sudah tersinkron',
      (tester) async {
    await tester.pumpWidget(
      _wrap(
        NoteTile(
          note: Note(
            id: 2,
            title: 'Rapat',
            updatedAt: DateTime(2026, 9, 18, 11),
          ),
          onTap: () {},
        ),
      ),
    );

    expect(find.text('belum tersinkron'), findsNothing);
    expect(find.byIcon(Icons.check), findsOneWidget);
  });

  testWidgets('NoteTile meneruskan aksi tap ke pemanggil', (tester) async {
    var tapped = 0;
    await tester.pumpWidget(
      _wrap(
        NoteTile(
          note: Note(
            id: 3,
            title: 'Tap',
            updatedAt: DateTime(2026, 9, 18, 11),
          ),
          onTap: () => tapped++,
        ),
      ),
    );

    await tester.tap(find.text('Tap'));
    await tester.pump();

    expect(tapped, 1);
  });
}
