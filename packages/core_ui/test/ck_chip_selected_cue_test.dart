import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> pump(WidgetTester tester, Widget chips) => tester.pumpWidget(
    MaterialApp(
      theme: CkTheme.light,
      home: Scaffold(body: Center(child: chips)),
    ),
  );

  Finder iconIn(String label, IconData icon) => find.descendant(
    of: find.widgetWithText(CkChip, label),
    matching: find.byIcon(icon),
  );

  testWidgets('a selected chip shows a check, an unselected chip does not', (
    tester,
  ) async {
    await pump(
      tester,
      Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          CkChip(label: 'Hoy', selected: true, onTap: () {}),
          CkChip(label: 'Mañana', onTap: () {}),
        ],
      ),
    );

    expect(iconIn('Hoy', CkIcons.check), findsOneWidget);
    expect(iconIn('Mañana', CkIcons.check), findsNothing);
  });

  testWidgets('the check takes the place of the chip icon when selected', (
    tester,
  ) async {
    await pump(
      tester,
      Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          CkChip(
            label: 'Cerca',
            icon: CkIcons.location,
            selected: true,
            onTap: () {},
          ),
          CkChip(label: 'Lejos', icon: CkIcons.location, onTap: () {}),
        ],
      ),
    );

    expect(iconIn('Cerca', CkIcons.check), findsOneWidget);
    expect(iconIn('Cerca', CkIcons.location), findsNothing);
    expect(iconIn('Lejos', CkIcons.location), findsOneWidget);
    final selected = tester.getSize(find.widgetWithText(CkChip, 'Cerca'));
    final unselected = tester.getSize(find.widgetWithText(CkChip, 'Lejos'));
    expect(selected.width, moreOrLessEquals(unselected.width, epsilon: 1));
  });
}
