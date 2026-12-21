import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Regression: with TalkBack on, `uiautomator dump` showed the map exposing
/// `content-desc="flutter_map"` and `content-desc="Attributions"` — a library
/// name and an English word read aloud to a blind user of a Spanish-only app.
/// Both came from flutter_map's own `RichAttributionWidget`, whose tooltips are
/// hardcoded, so the attribution is ours now.
void main() {
  Widget host() => const MaterialApp(
    home: Scaffold(body: Stack(children: [CkMapAttribution()])),
  );

  testWidgets(
    'credits OpenStreetMap contributors (OSM required wording) now that '
    'every map is keyless OSM tiles — no more CARTO credit',
    (tester) async {
      await tester.pumpWidget(host());

      expect(find.text('© OpenStreetMap contributors'), findsOneWidget);
      expect(find.textContaining('CARTO'), findsNothing);
    },
  );

  testWidgets('announces itself in Spanish, not as a library name', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(host());

    expect(find.bySemanticsLabel('Créditos del mapa'), findsOneWidget);
    expect(find.bySemanticsLabel('flutter_map'), findsNothing);
    expect(find.bySemanticsLabel('Attributions'), findsNothing);
    handle.dispose();
  });

  testWidgets('survives a scaled-up system font', (tester) async {
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(textScaler: TextScaler.linear(2)),
        child: host(),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });
}
