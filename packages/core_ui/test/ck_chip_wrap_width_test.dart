import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Regression: inside a [Wrap] a [CkChip] must size to its label, not
/// fill the row. `Container(alignment:)` wrapped the child in an `Align`, which
/// expands to the Wrap's bounded max width and stacked the chips as bars.
void main() {
  testWidgets('CkChip in a Wrap stays narrower than the row', (tester) async {
    const rowWidth = 360.0;
    await tester.pumpWidget(
      MaterialApp(
        theme: CkTheme.light,
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: rowWidth,
              child: Wrap(
                spacing: 8,
                children: [
                  CkChip(label: 'Hoy', selected: true, onTap: () {}),
                  CkChip(label: 'Esta semana', onTap: () {}),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    final hoy = tester.getSize(find.widgetWithText(CkChip, 'Hoy'));
    final semana = tester.getSize(find.widgetWithText(CkChip, 'Esta semana'));
    expect(hoy.width, lessThan(rowWidth / 2));
    expect(semana.width, lessThan(rowWidth / 2));
    expect(hoy.height, greaterThanOrEqualTo(40));
    // Both fit on one row, so they share a vertical position.
    expect(
      tester.getTopLeft(find.widgetWithText(CkChip, 'Hoy')).dy,
      tester.getTopLeft(find.widgetWithText(CkChip, 'Esta semana')).dy,
    );
  });
}
