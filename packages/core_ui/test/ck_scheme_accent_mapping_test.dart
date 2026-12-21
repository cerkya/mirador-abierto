import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// The token-drift sweep (audit D-11) replaced raw `CkColors.blue/purple/
/// success/warning/error` in the feature packages with `context.ck.accent*`,
/// on the premise that light uses the AA tone and dark swaps in the `*Dark`
/// variant. Every migrated call site relies on that mapping, so it is pinned
/// here through the real theme and `context.ck` (not by reading the scheme
/// constants directly).
void main() {
  Future<CkScheme> schemeFor(WidgetTester tester, ThemeData theme) async {
    late CkScheme scheme;
    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        home: Builder(
          builder: (context) {
            scheme = context.ck;
            return const SizedBox.shrink();
          },
        ),
      ),
    );
    return scheme;
  }

  testWidgets('light: accents are the AA tones of design system v11', (
    tester,
  ) async {
    final ck = await schemeFor(tester, CkTheme.light);
    expect(ck.accentBlue, CkColors.blue800);
    expect(ck.accentPurple, CkColors.purple);
    expect(ck.accentSuccess, CkColors.success700);
    expect(ck.accentWarning, CkColors.warning);
    expect(ck.accentError, CkColors.error700);
  });

  testWidgets('dark: each accent is its *Dark variant', (tester) async {
    final ck = await schemeFor(tester, CkTheme.dark);
    expect(ck.accentBlue, CkColors.blueDark);
    expect(ck.accentPurple, CkColors.purpleAccentDark);
    expect(ck.accentSuccess, CkColors.successDark);
    expect(ck.accentWarning, CkColors.warningDark);
    expect(ck.accentError, CkColors.errorDark);
  });

  test('every dark accent differs from its light one', () {
    // A dark value that silently equals the light one is the drift this
    // mapping exists to remove.
    expect(CkScheme.dark.accentBlue, isNot(CkScheme.light.accentBlue));
    expect(CkScheme.dark.accentPurple, isNot(CkScheme.light.accentPurple));
    expect(CkScheme.dark.accentSuccess, isNot(CkScheme.light.accentSuccess));
    expect(CkScheme.dark.accentWarning, isNot(CkScheme.light.accentWarning));
    expect(CkScheme.dark.accentError, isNot(CkScheme.light.accentError));
  });
}
