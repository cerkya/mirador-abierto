import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final cases = <String, (ThemeData, CkScheme)>{
    'light': (CkTheme.light, CkScheme.light),
    'dark': (CkTheme.dark, CkScheme.dark),
  };

  for (final entry in cases.entries) {
    final (theme, scheme) = entry.value;

    test('${entry.key}: scaffold and app bar sit on the surface colour', () {
      expect(theme.scaffoldBackgroundColor, scheme.surface);
      expect(theme.appBarTheme.backgroundColor, scheme.surface);
      expect(theme.colorScheme.surface, scheme.surface);
    });

    test('${entry.key}: cards keep their outline on the surface page', () {
      final shape = theme.cardTheme.shape! as RoundedRectangleBorder;
      expect(shape.side.color, scheme.border);
      expect(shape.side.width, greaterThan(0));
    });

    testWidgets('${entry.key}: CkCard keeps its border on the page', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: const Scaffold(body: CkCard(child: Text('x'))),
        ),
      );
      final box = tester.widget<DecoratedBox>(
        find
            .descendant(
              of: find.byType(CkCard),
              matching: find.byType(DecoratedBox),
            )
            .first,
      );
      final decoration = box.decoration as BoxDecoration;
      expect((decoration.border! as Border).top.color, scheme.border);
    });
  }
}
