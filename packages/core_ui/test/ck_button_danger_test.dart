import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// D-01/D-02: the danger variant's label used a fixed `CkColors.error`, which
/// stayed the light-mode tone even when the theme (and the variant's own
/// `errorBg`) went dark.
void main() {
  group('CkButton danger variant (D-01/D-02)', () {
    testWidgets('label uses the theme-aware accentError in dark mode', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: CkTheme.dark,
          home: Scaffold(
            body: CkButton(
              label: 'Eliminar',
              variant: CkButtonVariant.danger,
              onPressed: () {},
            ),
          ),
        ),
      );

      final label = tester.widget<Text>(find.text('Eliminar'));
      expect(label.style?.color, CkScheme.dark.accentError);
    });

    testWidgets('label keeps the fixed error tone in light mode', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: CkTheme.light,
          home: Scaffold(
            body: CkButton(
              label: 'Eliminar',
              variant: CkButtonVariant.danger,
              onPressed: () {},
            ),
          ),
        ),
      );

      final label = tester.widget<Text>(find.text('Eliminar'));
      expect(label.style?.color, CkScheme.light.accentError);
    });
  });
}
