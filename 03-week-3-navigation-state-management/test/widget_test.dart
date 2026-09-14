import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:week3_navigation_state_management/main.dart';

void main() {
  testWidgets('menambah dan menyelesaikan tugas', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: MyApp()));
    expect(find.text('Belum ada tugas'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.add));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Kerjakan PR minggu 3');
    await tester.tap(find.text('Tambah'));
    await tester.pumpAndSettle();

    expect(find.text('Kerjakan PR minggu 3'), findsOneWidget);
    await tester.tap(find.byType(Checkbox));
    await tester.pumpAndSettle();
    expect(find.byType(Checkbox), findsOneWidget);
  });

  testWidgets('detail dapat dibuka dari deep link', (tester) async {
    final router = createAppRouter();
    router.go('/detail/7');
    await tester.pumpWidget(ProviderScope(child: MyApp(routerConfig: router)));
    await tester.pumpAndSettle();
    expect(find.text('Anda membuka item dengan id: 7'), findsOneWidget);
    router.dispose();
  });
}
