import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('suffix renders inside the field and stays tappable', (
    tester,
  ) async {
    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: CkTheme.light,
        home: Scaffold(
          body: CkInput(
            label: 'Monto',
            suffix: IconButton(
              onPressed: () => taps++,
              icon: const Icon(CkIcons.add),
            ),
          ),
        ),
      ),
    );

    final suffix = find.descendant(
      of: find.byType(CkInput),
      matching: find.byIcon(CkIcons.add),
    );
    expect(suffix, findsOneWidget);
    await tester.tap(suffix);
    expect(taps, 1);
  });

  testWidgets('no suffix by default', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: CkTheme.light,
        home: const Scaffold(body: CkInput(label: 'Monto')),
      ),
    );

    expect(
      tester.widget<TextField>(find.byType(TextField)).decoration!.suffixIcon,
      isNull,
    );
  });
}
