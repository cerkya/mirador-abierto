import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mirador/src/mercado/precio_models.dart';
import 'package:mirador/src/mercado/sparkline.dart';
import 'package:mirador/src/settings/settings_cubit.dart';
import 'package:mirador/src/settings/settings_store.dart';
import 'package:mirador/src/ui/mirador_tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../shell/fakes.dart';
import '../support/mirador_test_app.dart';
import 'fake_mercado_api.dart';

Precio conHistoria(Precio base, List<num> puntos) => Precio(
  producto: base.producto,
  presentacion: base.presentacion,
  cantidad: base.cantidad,
  precioExtra: base.precioExtra,
  precioPrimera: base.precioPrimera,
  libraExtra: base.libraExtra,
  libraPrimera: base.libraPrimera,
  variacion: base.variacion,
  historia: [
    for (var i = 0; i < puntos.length; i++)
      PuntoPrecio(fecha: DateTime(2026, 9, 7 + 7 * i), libraPrimera: puntos[i]),
  ],
);

void main() {
  group('historia in the bulletin', () {
    test('reads the weekly points of an item, oldest first', () {
      final precio = Precio.fromJson({
        'producto': 'TOMATE MILANO',
        'historia': [
          {'fecha': '2026-11-13', 'libraPrimera': 2250},
          {'fecha': '2026-11-27', 'libraPrimera': 2000},
        ],
      });
      expect(precio.historia, [
        PuntoPrecio(fecha: DateTime(2026, 11, 13), libraPrimera: 2250),
        PuntoPrecio(fecha: DateTime(2026, 11, 27), libraPrimera: 2000),
      ]);
    });

    test('an item without historia has no points and no sparkline', () {
      final precio = Precio.fromJson({'producto': 'PAPA'});
      expect(precio.historia, isEmpty);
    });

    test('skips points that cannot be read', () {
      final precio = Precio.fromJson({
        'historia': [
          {'fecha': 'no', 'libraPrimera': 1},
          {'fecha': '2026-11-27', 'libraPrimera': null},
          {'fecha': '2026-11-27', 'libraPrimera': 5},
        ],
      });
      expect(precio.historia.map((p) => p.libraPrimera), [5]);
    });
  });

  group('chart scale', () {
    test('is fixed at plus or minus 15 percent around the series midpoint', () {
      expect(chartLevels([1000, 1150, 850, 1000]), [0.5, 1.0, 0.0, 0.5]);
      expect(chartLevels([950, 1050]), [
        closeTo(0.5 - 50 / 300, 1e-9),
        closeTo(0.5 + 50 / 300, 1e-9),
      ]);
    });

    test('widens to fit a series that moves more than 15 percent', () {
      final niveles = chartLevels([1000, 2000, 100]);
      expect(niveles.every((n) => n >= 0 && n <= 1), isTrue);
      expect(niveles[1], greaterThan(niveles[0]));
      expect(niveles[2], lessThan(niveles[0]));
    });

    test('uses the same scale for a calm and a volatile product', () {
      expect(chartLevels([100, 107.5]), [
        closeTo(chartLevels([5000, 5375])[0], 1e-9),
        closeTo(chartLevels([5000, 5375])[1], 1e-9),
      ]);
    });

    test('has no line with fewer than two points', () {
      expect(chartLevels([1000]), isEmpty);
      expect(chartLevels([]), isEmpty);
    });
  });

  group('change tag', () {
    test('reads the last two points, not the bulletin variacion', () {
      expect(conHistoria(tomate, [2000, 2100]).cambio, Variacion.sube);
      expect(conHistoria(papa, [2100, 2000]).cambio, Variacion.baja);
      expect(conHistoria(tomate, [3000, 2000, 2000]).cambio, Variacion.estable);
    });

    test('falls back to the bulletin variacion with fewer than two points', () {
      expect(tomate.cambio, Variacion.baja);
      expect(conHistoria(papa, [900]).cambio, Variacion.sube);
    });
  });

  group('on screen', () {
    Future<void> pump(WidgetTester tester, Boletin boletin) async {
      tester.view.physicalSize = const Size(360, 3000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({});
      final settings = SettingsCubit(
        SettingsStore(await SharedPreferences.getInstance()),
      );
      await settings.load();
      final api = FakeMercadoApi()..onBoletin = () async => boletin;
      await tester.pumpWidget(
        miradorTestApp(
          settings: settings,
          speaker: FakeSpeaker(),
          features: fakeFeatures(
            mercado: api,
            now: () => DateTime(2026, 11, 30, 15),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('tab-Mercado')));
      await tester.pumpAndSettle();
    }

    testWidgets('rows no longer carry a sparkline', (tester) async {
      await pump(
        tester,
        Boletin(
          fecha: DateTime(2026, 11, 27),
          items: [
            conHistoria(tomate, [2250, 2100, 2000]),
            papa,
            huevo,
          ],
        ),
      );
      expect(
        find.byKey(const ValueKey('sparkline-TOMATE MILANO')),
        findsNothing,
      );
      expect(find.byKey(const ValueKey('precio-chart')), findsOneWidget);
    });

    testWidgets('the tag follows the last two points, in words and glyph', (
      tester,
    ) async {
      await pump(
        tester,
        Boletin(
          fecha: DateTime(2026, 11, 27),
          items: [
            conHistoria(tomate, [1900, 2000]),
            papa,
            huevo,
          ],
        ),
      );
      expect(find.text('▲ Subió'), findsNWidgets(2));
      expect(find.text('▼ Bajó'), findsNothing);
      final context = tester.element(find.text('= Igual'));
      expect(
        tester.widget<Text>(find.text('= Igual')).style?.color,
        isNot(context.mirador.statusRed),
      );
    });
  });
}
