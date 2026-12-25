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

  testWidgets('a screen reader can press each of two suffix buttons', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final pressed = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        theme: CkTheme.light,
        home: Scaffold(
          body: CkInput(
            label: 'Monto',
            suffix: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final name in ['Bajar', 'Subir'])
                  Semantics(
                    button: true,
                    label: name,
                    onTap: () => pressed.add(name),
                    excludeSemantics: true,
                    child: const Icon(CkIcons.add),
                  ),
              ],
            ),
          ),
        ),
      ),
    );

    tester.semantics.tap(find.semantics.byLabel('Bajar'));
    tester.semantics.tap(find.semantics.byLabel('Subir'));

    expect(pressed, ['Bajar', 'Subir']);
    handle.dispose();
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
