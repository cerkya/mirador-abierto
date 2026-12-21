import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart' show SemanticsNode;
import 'package:flutter_test/flutter_test.dart';

/// Regression: a screen reader must announce a button's label ONCE.
///
/// Found on device with `uiautomator dump` while TalkBack was on — the tree
/// exposed `content-desc="Publicar lo que necesito\nPublicar lo que necesito"`.
/// A `Semantics(label:)` whose child also renders that same text MERGES the two
/// instead of replacing, so every CkButton in the app read double.
void main() {
  Future<SemanticsNode> pumpButton(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: CkTheme.light,
        home: Scaffold(
          body: Center(
            child: CkButton(label: 'Publicar', onPressed: () {}),
          ),
        ),
      ),
    );
    return tester.getSemantics(find.byType(CkButton));
  }

  testWidgets('announces its label exactly once', (tester) async {
    final handle = tester.ensureSemantics();
    final node = await pumpButton(tester);

    expect(node.label, 'Publicar');
    expect(
      'Publicar'.allMatches(node.label).length,
      1,
      reason: 'the label must not be merged with the child Text',
    );
    handle.dispose();
  });

  testWidgets('is still exposed as an enabled, tappable button', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await pumpButton(tester);

    // Guards the fix: `excludeSemantics` must drop only the child's duplicate
    // text, never the button role or its tap action.
    expect(
      tester.getSemantics(find.byType(CkButton)),
      isSemantics(
        label: 'Publicar',
        isButton: true,
        isEnabled: true,
        hasEnabledState: true,
        hasTapAction: true,
      ),
    );
    handle.dispose();
  });

  // Regression: found on device at Android's `font_scale 1.5`, where a wide
  // label rendered as "Personaliza tus ca…". The pill had a hardcoded height,
  // so a scaled label had nowhere to go but the ellipsis.
  group('scaled system font', () {
    Widget host(double scale) => MediaQuery(
      data: MediaQueryData(textScaler: TextScaler.linear(scale)),
      child: MaterialApp(
        theme: CkTheme.light,
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 320,
              child: CkButton(
                label: 'Personaliza tus categorías',
                fullWidth: true,
                onPressed: () {},
              ),
            ),
          ),
        ),
      ),
    );

    for (final scale in const [1.3, 1.5, 2.0]) {
      testWidgets('does not overflow at textScale $scale', (tester) async {
        await tester.pumpWidget(host(scale));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('grows instead of truncating the label', (tester) async {
      await tester.pumpWidget(host(1));
      await tester.pumpAndSettle();
      // The pill itself, not the Center that lays it out.
      final pill = find.descendant(
        of: find.byType(CkButton),
        matching: find.byType(InkWell),
      );
      final base = tester.getSize(pill).height;

      await tester.pumpWidget(host(1.8));
      await tester.pumpAndSettle();
      final scaled = tester.getSize(pill).height;

      expect(
        scaled,
        greaterThan(base),
        reason: 'a fixed-height pill can only ellipsize a scaled label',
      );
    });
  });
}
