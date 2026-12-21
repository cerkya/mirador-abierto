import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// `CkTheme` sets Material's `actionIconTheme` so the automatic back/close/
/// drawer/end-drawer buttons Material builds on its own (e.g. the leading
/// icon `Navigator.pop` wires up, or a dialog's close affordance) render a
/// `CkIcons` glyph instead of Material's own default icon glyph. Without
/// this, `CkTopBar`'s own explicit `Icon(CkIcons.arrowBack)` is covered, but
/// any Material-built chrome that falls back to the theme default is not.
void main() {
  group('CkTheme.actionIconTheme', () {
    for (final MapEntry(key: name, value: theme) in {
      'light': CkTheme.light,
      'dark': CkTheme.dark,
    }.entries) {
      testWidgets(
        '$name theme wires the back button builder to CkIcons.arrowBack',
        (tester) async {
          final actionIconTheme = theme.actionIconTheme;
          expect(
            actionIconTheme,
            isNotNull,
            reason: 'CkTheme.$name must set actionIconTheme',
          );
          expect(actionIconTheme!.backButtonIconBuilder, isNotNull);

          Widget? built;
          await tester.pumpWidget(
            MaterialApp(
              theme: theme,
              home: Builder(
                builder: (context) {
                  built = actionIconTheme.backButtonIconBuilder!(context);
                  return const SizedBox.shrink();
                },
              ),
            ),
          );

          expect(built, isA<Icon>());
          expect((built! as Icon).icon, CkIcons.arrowBack);
        },
      );

      testWidgets(
        '$name theme wires the close button builder to CkIcons.close',
        (tester) async {
          final actionIconTheme = theme.actionIconTheme;
          expect(actionIconTheme, isNotNull);
          expect(actionIconTheme!.closeButtonIconBuilder, isNotNull);

          Widget? built;
          await tester.pumpWidget(
            MaterialApp(
              theme: theme,
              home: Builder(
                builder: (context) {
                  built = actionIconTheme.closeButtonIconBuilder!(context);
                  return const SizedBox.shrink();
                },
              ),
            ),
          );

          expect(built, isA<Icon>());
          expect((built! as Icon).icon, CkIcons.close);
        },
      );

      testWidgets(
        '$name theme wires the drawer and end-drawer button builders to '
        'CkIcons.menu',
        (tester) async {
          final actionIconTheme = theme.actionIconTheme;
          expect(actionIconTheme, isNotNull);
          expect(actionIconTheme!.drawerButtonIconBuilder, isNotNull);
          expect(actionIconTheme.endDrawerButtonIconBuilder, isNotNull);

          Widget? drawerBuilt;
          Widget? endDrawerBuilt;
          await tester.pumpWidget(
            MaterialApp(
              theme: theme,
              home: Builder(
                builder: (context) {
                  drawerBuilt = actionIconTheme.drawerButtonIconBuilder!(
                    context,
                  );
                  endDrawerBuilt = actionIconTheme.endDrawerButtonIconBuilder!(
                    context,
                  );
                  return const SizedBox.shrink();
                },
              ),
            ),
          );

          expect(drawerBuilt, isA<Icon>());
          expect((drawerBuilt! as Icon).icon, CkIcons.menu);
          expect(endDrawerBuilt, isA<Icon>());
          expect((endDrawerBuilt! as Icon).icon, CkIcons.menu);
        },
      );
    }
  });
}
