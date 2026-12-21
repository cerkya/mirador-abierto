import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';

/// Regression for the Carto "API KEY REQUIRED" watermark: every map in the
/// app now points at OpenStreetMap's keyless standard tile server through
/// this ONE shared builder, so the provider is a single edit.
void main() {
  test('shared template has no cartocdn and orders z/x/y placeholders', () {
    final url = CkMapTiles.urlTemplate;

    expect(url.toLowerCase().contains('cartocdn'), isFalse);
    final zIndex = url.indexOf('{z}');
    final xIndex = url.indexOf('{x}');
    final yIndex = url.indexOf('{y}');
    expect(zIndex, greaterThanOrEqualTo(0));
    expect(xIndex, greaterThan(zIndex));
    expect(yIndex, greaterThan(xIndex));
  });

  test('built layer uses the shared template with no load-balancing '
      'subdomains (OSM policy)', () {
    final layer = CkMapTiles.layer();

    expect(layer.urlTemplate, CkMapTiles.urlTemplate);
    expect(layer.subdomains, isEmpty);
    expect(layer.maxNativeZoom, 19);
  });

  test('user agent constant identifies the app, as OSM policy requires', () {
    expect(CkMapTiles.userAgentPackageName, 'com.cerkya.app');
  });

  test('identifies the default app in the tile request user agent', () {
    final layer = CkMapTiles.layer();

    expect(
      layer.tileProvider.headers['User-Agent'],
      contains('com.cerkya.app'),
    );
  });

  test('lets another app identify itself in the tile request user agent', () {
    final layer = CkMapTiles.layer(userAgentPackageName: 'com.cerkya.mirador');

    expect(
      layer.tileProvider.headers['User-Agent'],
      contains('com.cerkya.mirador'),
    );
  });

  test('forwards an injected tile provider for tests, keeping the seam '
      'RequestDetailView.debugMapTileProvider relies on', () {
    final provider = NetworkTileProvider();

    final layer = CkMapTiles.layer(tileProvider: provider);

    expect(layer.tileProvider, same(provider));
  });

  test('defaults to a real network provider when none is injected', () {
    final layer = CkMapTiles.layer();

    expect(layer.tileProvider, isA<NetworkTileProvider>());
  });

  toneTests();
}

double _out(List<double> m, int row, double r, double g, double b) =>
    (m[row * 5] * r + m[row * 5 + 1] * g + m[row * 5 + 2] * b + m[row * 5 + 4])
        .clamp(0, 255)
        .toDouble();

void toneTests() {
  test('the light tone is grey: a white map stays near white and every '
      'channel comes out equal', () {
    const m = CkMapTiles.lightTone;
    final white = _out(m, 0, 255, 255, 255);
    expect(white, greaterThan(240));
    expect(_out(m, 0, 30, 140, 60), _out(m, 1, 30, 140, 60));
    expect(_out(m, 1, 30, 140, 60), _out(m, 2, 30, 140, 60));
    expect(_out(m, 0, 0, 0, 0), lessThan(white));
  });

  test('the dark tone inverts to grey: a white map turns dark and dark '
      'roads turn light', () {
    const m = CkMapTiles.darkTone;
    expect(_out(m, 0, 255, 255, 255), lessThan(60));
    expect(_out(m, 0, 0, 0, 0), greaterThan(180));
    expect(_out(m, 0, 230, 120, 80), _out(m, 2, 230, 120, 80));
  });

  test('the built layer tones its tiles', () {
    expect(CkMapTiles.layer().tileBuilder, isNotNull);
  });

  testWidgets('tiles follow the app theme', (tester) async {
    Future<ColorFilter> filterIn(ThemeData theme) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: Builder(
            builder: (context) => CkMapTiles.tone(context, const SizedBox()),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return tester
          .widget<ColorFiltered>(find.byType(ColorFiltered))
          .colorFilter;
    }

    expect(
      await filterIn(CkTheme.light),
      const ColorFilter.matrix(CkMapTiles.lightTone),
    );
    expect(
      await filterIn(CkTheme.dark),
      const ColorFilter.matrix(CkMapTiles.darkTone),
    );
  });

  testWidgets('the map background takes the tone of the land, so gaps '
      'between tiles never show a light line in dark mode', (tester) async {
    Future<Color> backgroundIn(ThemeData theme) async {
      late Color color;
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: Builder(
            builder: (context) {
              color = CkMapTiles.background(context);
              return const SizedBox();
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      return color;
    }

    final light = await backgroundIn(CkTheme.light);
    final dark = await backgroundIn(CkTheme.dark);
    int grey(Color c) => (c.r * 255).round();

    expect(grey(light), _out(CkMapTiles.lightTone, 0, 242, 239, 233).round());
    expect(grey(dark), _out(CkMapTiles.darkTone, 0, 242, 239, 233).round());
    expect(grey(dark), lessThan(60));
    expect(dark.a, 1);
  });
}
