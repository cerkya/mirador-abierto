import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// screens with `AppBar(backgroundColor: Colors.transparent)` (login,
/// /datos, reset, verify…) got WHITE status-bar icons on a white page. The
/// AppBar estimates its overlay from its own background, and transparent is
/// ARGB 0 — it reads as black. The overlay must follow the theme instead.
void main() {
  Future<SystemUiOverlayStyle> overlayFor(
    WidgetTester tester,
    ThemeData theme,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        home: Scaffold(appBar: AppBar(backgroundColor: Colors.transparent)),
      ),
    );
    return tester
        .widget<AnnotatedRegion<SystemUiOverlayStyle>>(
          find.byType(AnnotatedRegion<SystemUiOverlayStyle>).first,
        )
        .value;
  }

  testWidgets('light theme: transparent AppBar gets dark status-bar icons', (
    tester,
  ) async {
    final style = await overlayFor(tester, CkTheme.light);
    expect(style.statusBarIconBrightness, Brightness.dark);
    expect(style.statusBarBrightness, Brightness.light); // iOS
  });

  testWidgets('dark theme: transparent AppBar gets light status-bar icons', (
    tester,
  ) async {
    final style = await overlayFor(tester, CkTheme.dark);
    expect(style.statusBarIconBrightness, Brightness.light);
    expect(style.statusBarBrightness, Brightness.dark); // iOS
  });
}
