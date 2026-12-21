import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> openQuejas(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('tab-Revisar')));
  await tester.pumpAndSettle();
  await tester.tap(
    find.descendant(
      of: find.byKey(const ValueKey('revisar-modos')),
      matching: find.text('Quejas'),
    ),
  );
  await tester.pumpAndSettle();
}
