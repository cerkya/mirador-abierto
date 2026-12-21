import 'dart:ui' show Tristate;

import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// D-08: three raw Material `Switch`es on screens that otherwise follow iOS
/// conventions. `CkSwitch` is the one adaptive, token-coloured switch.
void main() {
  Widget host({
    required bool value,
    ValueChanged<bool>? onChanged,
    TargetPlatform platform = TargetPlatform.android,
    ThemeData? theme,
    String? semanticLabel,
  }) => MaterialApp(
    theme: (theme ?? CkTheme.light).copyWith(platform: platform),
    home: Scaffold(
      body: Center(
        child: CkSwitch(
          value: value,
          onChanged: onChanged,
          semanticLabel: semanticLabel,
        ),
      ),
    ),
  );

  testWidgets('tapping reports the flipped value', (tester) async {
    bool? changed;
    await tester.pumpWidget(host(value: false, onChanged: (v) => changed = v));
    await tester.tap(find.byType(Switch));
    expect(changed, isTrue);
  });

  testWidgets('a null onChanged disables it', (tester) async {
    await tester.pumpWidget(host(value: true));
    expect(tester.widget<Switch>(find.byType(Switch)).onChanged, isNull);
  });

  testWidgets('is adaptive: a disabled iOS switch dims like a native one', (
    tester,
  ) async {
    double opacity() => tester
        .widgetList<Opacity>(
          find.descendant(
            of: find.byType(Switch),
            matching: find.byType(Opacity),
          ),
        )
        .single
        .opacity;

    await tester.pumpWidget(host(value: true));
    await tester.pumpAndSettle();
    expect(opacity(), 1.0);

    await tester.pumpWidget(host(value: true, platform: TargetPlatform.iOS));
    await tester.pumpAndSettle();
    expect(opacity(), 0.5);
  });

  testWidgets('wears the brand tokens in light and dark', (tester) async {
    for (final theme in [CkTheme.light, CkTheme.dark]) {
      await tester.pumpWidget(
        host(value: true, onChanged: (_) {}, theme: theme),
      );
      await tester.pumpAndSettle();
      final ck = tester.element(find.byType(Switch)).ck;
      final sw = tester.widget<Switch>(find.byType(Switch));
      expect(
        sw.trackColor?.resolve({WidgetState.selected}),
        CkSwitch.selectedTrack,
      );
      expect(sw.trackColor?.resolve({}), ck.controlBorder);
    }
  });

  testWidgets('exposes toggled state and an optional label to semantics', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      host(value: true, onChanged: (_) {}, semanticLabel: 'Promociones'),
    );
    final data = tester.getSemantics(find.byType(CkSwitch)).getSemanticsData();
    expect(data.label, 'Promociones');
    expect(data.flagsCollection.isToggled, Tristate.isTrue);
    expect(data.flagsCollection.isEnabled, Tristate.isTrue);
    handle.dispose();
  });
}
