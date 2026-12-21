import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Brand refresh: the primary CTA is a solid deep blue, no gradient,
/// no purple glow.
void main() {
  for (final theme in [CkTheme.light, CkTheme.dark]) {
    testWidgets('primary CkButton is solid blue700 (${theme.brightness})', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: Scaffold(
            body: CkButton(label: 'Continuar', onPressed: () {}),
          ),
        ),
      );

      final decorations = tester
          .widgetList<DecoratedBox>(
            find.descendant(
              of: find.byType(CkButton),
              matching: find.byType(DecoratedBox),
            ),
          )
          .map((b) => b.decoration)
          .whereType<BoxDecoration>()
          .toList();
      expect(decorations.any((d) => d.gradient != null), isFalse);
      expect(decorations.any((d) => d.boxShadow != null), isFalse);
      expect(decorations.any((d) => d.color == CkColors.blue700), isTrue);
      expect(
        tester.widget<Text>(find.text('Continuar')).style?.color,
        Colors.white,
      );
    });
  }
}
