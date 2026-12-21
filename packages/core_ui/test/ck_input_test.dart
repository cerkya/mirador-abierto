import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// WCAG 2.2 contrast ratio between two colors, using the same relative
/// luminance Flutter exposes via `Color.computeLuminance()`.
double _contrastRatio(Color a, Color b) {
  final l1 = a.computeLuminance();
  final l2 = b.computeLuminance();
  final lighter = l1 > l2 ? l1 : l2;
  final darker = l1 > l2 ? l2 : l1;
  return (lighter + 0.05) / (darker + 0.05);
}

void main() {
  group('CkInput error state under dark theme (D-01/D-02)', () {
    testWidgets(
      'error label and error text use the theme-aware accentError token, '
      'clearing AA contrast against the dark surface',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: CkTheme.dark,
            home: const Scaffold(
              body: CkInput(label: 'Correo', error: 'Correo inválido'),
            ),
          ),
        );
        await tester.pump();

        final labelStyle = tester
            .firstWidget<AnimatedDefaultTextStyle>(
              find.ancestor(
                of: find.text('Correo').first,
                matching: find.byType(AnimatedDefaultTextStyle),
              ),
            )
            .style;
        expect(labelStyle.color, CkScheme.dark.accentError);
        expect(
          _contrastRatio(labelStyle.color!, CkScheme.dark.surface),
          greaterThanOrEqualTo(4.5),
        );

        // The InputDecorator can keep more than one copy of the error text
        // mounted mid-transition — take the first, they all share the style.
        final errorTextWidget = tester
            .widgetList<Text>(find.text('Correo inválido'))
            .first;
        expect(errorTextWidget.style?.color, CkScheme.dark.accentError);
        expect(
          _contrastRatio(errorTextWidget.style!.color!, CkScheme.dark.surface),
          greaterThanOrEqualTo(4.5),
        );
      },
    );

    testWidgets('light theme keeps the existing fixed error tone', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: CkTheme.light,
          home: const Scaffold(
            body: CkInput(label: 'Correo', error: 'Correo inválido'),
          ),
        ),
      );
      await tester.pump();

      final errorTextWidget = tester
          .widgetList<Text>(find.text('Correo inválido'))
          .first;
      expect(errorTextWidget.style?.color, CkScheme.light.accentError);
    });
  });
}
