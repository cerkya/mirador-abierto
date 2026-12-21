import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Regression: a [CkButton] must never grow taller than its own pill.
///
/// The outer `Center` had a `widthFactor` but NO `heightFactor`. `Align`
/// shrink-wraps an axis only when a factor is given OR the incoming constraint
/// on that axis is UNBOUNDED. Under a LOOSE-but-bounded height — exactly what
/// `Scaffold.bottomNavigationBar` hands down, and what a bare `Row` forwards to
/// its cross axis — the button silently expanded to the full available height,
/// eating the screen: measured 588px of bottom bar and 0px of body on the
/// listings inquiry screen.
void main() {
  const lgPillHeight = 52.0; // CkButtonSize.lg design height
  const tapTarget = 48.0; // guaranteed minimum hit area

  group('CkButton under a loose height constraint', () {
    testWidgets('shrink-wraps inside a bounded-loose box', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: CkTheme.light,
          home: Scaffold(
            body: Center(
              child: ConstrainedBox(
                // Loose: min 0, max 500 — bounded, so Align will NOT
                // shrink-wrap unless a heightFactor says so.
                constraints: const BoxConstraints(
                  maxWidth: 300,
                  maxHeight: 500,
                ),
                child: CkButton(
                  label: 'Enviar',
                  fullWidth: true,
                  onPressed: () {},
                ),
              ),
            ),
          ),
        ),
      );

      final size = tester.getSize(find.byType(CkButton));
      expect(
        size.height,
        lessThanOrEqualTo(80),
        reason:
            'expected ~$lgPillHeight, got ${size.height} — the button filled '
            'the loose 500px box',
      );
    });

    testWidgets('does not eat the body from a bottomNavigationBar', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: CkTheme.light,
          home: Scaffold(
            body: const Center(child: Text('body')),
            // An exact structural mirror of the listings inquiry `_ActionBar`
            // with its `Column(mainAxisSize.min)` workaround REMOVED: a
            // decorated Container whose only child is a bare Row of Expanded
            // full-width buttons. This is what several screens wrap
            // defensively; the wrapper must no longer be needed.
            bottomNavigationBar: Container(
              key: const Key('bar'),
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              decoration: const BoxDecoration(color: Colors.white),
              child: Row(
                children: [
                  Expanded(
                    child: CkButton(
                      label: 'Rechazar',
                      variant: CkButtonVariant.secondary,
                      fullWidth: true,
                      onPressed: () {},
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: CkButton(
                      label: 'Aceptar',
                      fullWidth: true,
                      onPressed: () {},
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      final barHeight = tester.getSize(find.byKey(const Key('bar'))).height;
      final bodyHeight = tester
          .getSize(
            find
                .ancestor(of: find.text('body'), matching: find.byType(Center))
                .first,
          )
          .height;

      expect(
        barHeight,
        lessThanOrEqualTo(120),
        reason: 'bottom bar was $barHeight px tall',
      );
      expect(
        bodyHeight,
        greaterThan(300),
        reason: 'body collapsed to $bodyHeight px',
      );
    });

    testWidgets('survives being the DIRECT child of a bottom bar Container', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: CkTheme.light,
          home: Scaffold(
            body: const Center(child: Text('body')),
            // The shape of `solicitar_view.dart`'s confirmation bar: a padded,
            // decorated Container with the button as its ONLY child and no
            // shrink-wrapping layer at all.
            bottomNavigationBar: Container(
              key: const Key('bar'),
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
              decoration: const BoxDecoration(color: Colors.white),
              child: CkButton(
                label: 'Ir a mi actividad',
                fullWidth: true,
                onPressed: () {},
              ),
            ),
          ),
        ),
      );

      final barHeight = tester.getSize(find.byKey(const Key('bar'))).height;
      expect(
        barHeight,
        lessThanOrEqualTo(120),
        reason: 'bottom bar was $barHeight px tall',
      );
    });
  });

  group('CkButton keeps its existing contracts', () {
    testWidgets('still guarantees a 48dp tap target at size sm', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: CkTheme.light,
          home: Scaffold(
            body: Center(
              child: CkButton(
                label: 'Ver',
                size: CkButtonSize.sm,
                onPressed: () {},
              ),
            ),
          ),
        ),
      );

      expect(tester.getSize(find.byType(CkButton)).height, tapTarget);
    });

    testWidgets('still fills a TIGHT height constraint', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: CkTheme.light,
          home: Scaffold(
            body: Center(
              child: SizedBox(
                height: 90,
                child: CkButton(
                  label: 'Enviar',
                  fullWidth: true,
                  onPressed: () {},
                ),
              ),
            ),
          ),
        ),
      );

      expect(tester.getSize(find.byType(CkButton)).height, 90);
    });

    testWidgets('fullWidth still spans the available width', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: CkTheme.light,
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 320,
                child: CkButton(
                  label: 'Enviar',
                  fullWidth: true,
                  onPressed: () {},
                ),
              ),
            ),
          ),
        ),
      );

      expect(tester.getSize(find.byType(CkButton)).width, 320);
    });

    testWidgets('non-fullWidth still hugs its label', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: CkTheme.light,
          home: Scaffold(
            body: Center(
              child: CkButton(label: 'Ver', onPressed: () {}),
            ),
          ),
        ),
      );

      expect(tester.getSize(find.byType(CkButton)).width, lessThan(400));
    });
  });
}
