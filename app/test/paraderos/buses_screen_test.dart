import 'dart:async';

import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mirador/src/paraderos/buses_api.dart';
import 'package:mirador/src/paraderos/buses_map.dart';
import 'package:mirador/src/paraderos/buses_models.dart';
import 'package:mirador/src/paraderos/geo.dart';
import 'package:mirador/src/paraderos/llegadas_models.dart';
import 'package:mirador/src/paraderos/paradero.dart';
import 'package:mirador/src/paraderos/paraderos_feature.dart';
import 'package:mirador/src/paraderos/proximo_bus.dart';
import 'package:mirador/src/paraderos/salidas_models.dart';
import 'package:mirador/src/settings/settings_cubit.dart';
import 'package:mirador/src/settings/settings_store.dart';
import 'package:mirador/src/ui/mirador_header.dart';
import 'package:mirador/src/ui/mirador_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../shell/fakes.dart';
import '../support/mirador_test_app.dart';
import 'fakes.dart';
import 'llegadas_fakes.dart';
import 'salidas_fakes.dart';

class _FakeBusesApi implements BusesApi {
  _FakeBusesApi(this.onFetch);

  Future<List<BusEnCamino>> Function(String id, String ruta) onFetch;
  final asked = <(String, String)>[];

  @override
  Future<List<BusEnCamino>> fetch(String paraderoId, String ruta) {
    asked.add((paraderoId, ruta));
    return onFetch(paraderoId, ruta);
  }
}

final _dosBuses = [
  BusEnCamino(lat: 4.6560, lon: -74.0700, paradas: 1, actualizado: ahora),
  BusEnCamino(lat: 4.6420, lon: -74.0750, paradas: 4, actualizado: ahora),
];

const _parada = Paradero(
  id: 'troncal-07103',
  nombre: 'Av. Chile',
  tipo: ParaderoTipo.troncal,
  punto: avChile,
);

Widget _host(BusesRuta buses, {double scale = 1, bool dark = false}) =>
    MaterialApp(
      theme: dark ? MiradorTheme.dark : MiradorTheme.light,
      home: MediaQuery(
        data: MediaQueryData(
          size: const Size(360, 800),
          textScaler: TextScaler.linear(scale),
        ),
        child: Scaffold(
          body: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.all(miradorGutter),
              child: BusesMapa(
                parada: _parada,
                buses: buses,
                onOcultar: () {},
                tileProvider: FakeTileProvider(),
              ),
            ),
          ),
        ),
      ),
    );

void main() {
  late _FakeBusesApi buses;
  late FakeLlegadasApi llegadas;

  Future<void> pumpResults(
    WidgetTester tester, {
    Future<List<BusEnCamino>> Function(String id, String ruta)? onBuses,
    Future<List<Llegada>> Function(String id)? onLlegadas,
    bool conBuses = true,
    List<RutaSalidas>? rutas,
  }) async {
    buses = _FakeBusesApi(onBuses ?? (id, ruta) async => _dosBuses);
    llegadas = FakeLlegadasApi(
      onLlegadas ?? (id) async => [llegada('C15', 'Portal Suba', 9)],
    );
    SharedPreferences.setMockInitialValues({});
    final settings = SettingsCubit(
      SettingsStore(await SharedPreferences.getInstance()),
    );
    await settings.load();
    final location = FakeDeviceLocation(
      position: GeoPoint(avChile.latitude + 0.0036, avChile.longitude),
    );
    final catalog = FakeParaderosCatalog(index: await sampleIndex());
    await tester.pumpWidget(
      miradorTestApp(
        settings: settings,
        speaker: FakeSpeaker(),
        features: [
          for (final feature in fakeFeatures(
            paraderos: catalog,
            location: location,
          ))
            if (feature is ParaderosFeature)
              ParaderosFeature(
                catalog: catalog,
                location: location,
                salidas: FakeSalidasApi(
                  (id) async => switch (id) {
                    'troncal-07103' =>
                      rutas ??
                          [
                            ruta('B28', 'Portal Norte', [a(15, 3), a(15, 8)]),
                          ],
                    _ => const <RutaSalidas>[],
                  },
                ),
                llegadas: llegadas,
                buses: conBuses ? buses : null,
                now: () => ahora,
                tileProvider: FakeTileProvider(),
              )
            else
              feature,
        ],
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('tab-Moverme')));
    await tester.pumpAndSettle();
    final button = find.widgetWithText(CkButton, 'Usar mi ubicación');
    await tester.ensureVisible(button);
    await tester.pumpAndSettle();
    await tester.tap(button);
    await tester.pumpAndSettle();
  }

  Finder verDondeVa() => find.widgetWithText(CkButton, busesVerDondeVa);

  Future<void> abrirMapa(WidgetTester tester) async {
    await tester.ensureVisible(verDondeVa());
    await tester.pumpAndSettle();
    await tester.tap(verDondeVa());
    await tester.pumpAndSettle();
  }

  testWidgets('«Ver dónde va» shows only with live data', (tester) async {
    await pumpResults(tester, onLlegadas: (id) async => const []);
    expect(verDondeVa(), findsNothing);
    expect(find.text('En vivo', skipOffstage: false), findsNothing);
  });

  testWidgets('«Ver dónde va» needs the buses service', (tester) async {
    await pumpResults(tester, conBuses: false);
    expect(find.text('En vivo', skipOffstage: false), findsOneWidget);
    expect(verDondeVa(), findsNothing);
  });

  testWidgets('opens a map with the route\'s buses and the stop', (
    tester,
  ) async {
    await pumpResults(tester);
    expect(verDondeVa(), findsOneWidget);
    expect(buses.asked, isEmpty);
    await abrirMapa(tester);
    expect(buses.asked, [('troncal-07103', 'C15')]);
    expect(find.text('¿Dónde va el C15?'), findsOneWidget);
    expect(find.byKey(const ValueKey('buses-parada')), findsOneWidget);
    expect(find.byKey(const ValueKey('bus-0')), findsOneWidget);
    expect(find.byKey(const ValueKey('bus-1')), findsOneWidget);
    expect(
      find.text(
        'Vemos 2 buses C15 en camino. El más cercano está a 1 parada. '
        'Se actualiza cada 30 segundos.',
      ),
      findsOneWidget,
    );
    final ocultar = find.widgetWithText(CkButton, busesOcultar);
    await tester.scrollUntilVisible(
      ocultar,
      100,
      scrollable: find
          .descendant(
            of: find.byKey(const ValueKey('screen-moverme')),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.pumpAndSettle();
    await tester.tap(ocultar);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('buses-mapa')), findsNothing);
    final antes = buses.asked.length;
    await tester.pump(llegadasCada * 2);
    expect(buses.asked, hasLength(antes));
  });

  group('on a 360 x 800 phone with five rows under «Después»', () {
    final cinco = [
      ruta('B28', 'Portal Norte', [a(15, 8), a(15, 14), a(15, 20)]),
      ruta('G11', 'Usme', [a(15, 10), a(15, 16), a(15, 22)]),
    ];
    Finder mapa() => find.byKey(const ValueKey('buses-mapa'));
    Finder ocultar() => find.widgetWithText(CkButton, busesOcultar);

    Future<void> telefono(WidgetTester tester) async {
      tester.view.physicalSize = const Size(720, 1600);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
    }

    testWidgets('the map opens right under the button, which becomes '
        '«Ocultar mapa»', (tester) async {
      await telefono(tester);
      await pumpResults(tester, rutas: cinco);
      await abrirMapa(tester);
      final tarjeta = tester.getRect(mapa());
      final despues = tester.getRect(find.text('Después'));
      final tabs = tester.getRect(find.byKey(const ValueKey('tab-Moverme')));
      expect(tarjeta.top, lessThan(despues.top));
      expect(tarjeta.top + 120, lessThan(tabs.top));
      expect(verDondeVa(), findsNothing);
      expect(ocultar(), findsOneWidget);
      expect(
        tarjeta.top,
        greaterThanOrEqualTo(tester.getRect(ocultar()).bottom),
      );
      await tester.tap(ocultar());
      await tester.pumpAndSettle();
      expect(mapa(), findsNothing);
      expect(verDondeVa(), findsOneWidget);
    });

    testWidgets('a tap on a timetable route closes the map and stops asking', (
      tester,
    ) async {
      await telefono(tester);
      await pumpResults(tester, rutas: cinco);
      await abrirMapa(tester);
      final chip = find.byKey(const ValueKey('chip-G11-Usme'));
      await tester.ensureVisible(chip);
      await tester.pumpAndSettle();
      await tester.tap(chip);
      await tester.pumpAndSettle();
      expect(mapa(), findsNothing);
      expect(ocultar(), findsNothing);
      final antes = buses.asked.length;
      await tester.pump(llegadasCada * 2);
      expect(buses.asked, hasLength(antes));
    });

    testWidgets('a tap on a route while the live arrival is gone closes '
        'the map, so it never stays open out of sight', (tester) async {
      await telefono(tester);
      var vivas = [llegada('C15', 'Portal Suba', 9)];
      await pumpResults(tester, rutas: cinco, onLlegadas: (id) async => vivas);
      await abrirMapa(tester);
      vivas = [];
      await tester.pump(llegadasCada);
      await tester.pumpAndSettle();
      final chip = find.byKey(const ValueKey('chip-G11-Usme'));
      await tester.ensureVisible(chip);
      await tester.pumpAndSettle();
      await tester.tap(chip);
      await tester.pumpAndSettle();
      vivas = [llegada('C15', 'Portal Suba', 9)];
      await tester.pump(llegadasCada);
      await tester.pumpAndSettle();
      expect(mapa(), findsNothing);
      final antes = buses.asked.length;
      await tester.pump(llegadasCada * 2);
      expect(buses.asked, hasLength(antes));
    });

    testWidgets('when the live arrival goes, the open map keeps its own '
        '«Ocultar mapa»', (tester) async {
      await telefono(tester);
      var vivas = [llegada('C15', 'Portal Suba', 9)];
      await pumpResults(tester, rutas: cinco, onLlegadas: (id) async => vivas);
      await abrirMapa(tester);
      vivas = [];
      await tester.pump(llegadasCada);
      await tester.pumpAndSettle();
      expect(find.text('En vivo', skipOffstage: false), findsNothing);
      expect(mapa(), findsOneWidget);
      expect(find.descendant(of: mapa(), matching: ocultar()), findsOneWidget);
    });
  });

  group('under a live arrival, «Después»', () {
    Finder enPanel(DateTime hora) => find.descendant(
      of: find.byType(ProximoBusPanel),
      matching: find.text(horaCorta(hora), skipOffstage: false),
      skipOffstage: false,
    );

    testWidgets('keeps the next departure of the live route when the live '
        'bus is late and its own departure is already past the walk', (
      tester,
    ) async {
      await pumpResults(
        tester,
        rutas: [
          ruta('C15', 'Portal Suba', [a(15, 4), a(15, 16), a(15, 28)]),
          ruta('B28', 'Portal Norte', [a(15, 8)]),
        ],
      );
      expect(find.text('En vivo', skipOffstage: false), findsWidgets);
      expect(enPanel(a(15, 16)), findsOneWidget);
      expect(enPanel(a(15, 28)), findsOneWidget);
    });

    testWidgets('leaves out the departure a late live bus replaces while it '
        'is still listed', (tester) async {
      await pumpResults(
        tester,
        rutas: [
          ruta('C15', 'Portal Suba', [a(15, 6), a(15, 18)]),
          ruta('B28', 'Portal Norte', [a(15, 8)]),
        ],
      );
      expect(find.text('En vivo', skipOffstage: false), findsWidgets);
      expect(enPanel(a(15, 6)), findsNothing);
      expect(enPanel(a(15, 18)), findsOneWidget);
    });
  });

  testWidgets('refreshes every 30 s and stops in the background', (
    tester,
  ) async {
    await pumpResults(tester);
    await abrirMapa(tester);
    await tester.pump(llegadasCada);
    expect(buses.asked, hasLength(2));
    for (final s in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(s);
    }
    await tester.pump();
    await tester.pump(llegadasCada * 4);
    expect(buses.asked, hasLength(2));
    for (final s in [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(s);
    }
    await tester.pump();
    expect(buses.asked, hasLength(3));
  });

  testWidgets('a page over the screen stops the refresh until it closes', (
    tester,
  ) async {
    await pumpResults(tester);
    await abrirMapa(tester);
    final navigator = tester.state<NavigatorState>(
      find.byType(Navigator).first,
    );
    unawaited(
      navigator.push(MaterialPageRoute<void>(builder: (_) => const Scaffold())),
    );
    await tester.pumpAndSettle();
    final antes = buses.asked.length;
    await tester.pump(llegadasCada * 4);
    expect(buses.asked, hasLength(antes));
    navigator.pop();
    await tester.pumpAndSettle();
    expect(buses.asked, hasLength(antes + 1));
  });

  testWidgets('with no buses it says so in plain words', (tester) async {
    await pumpResults(tester, onBuses: (id, ruta) async => const []);
    await abrirMapa(tester);
    expect(find.text(busesSinBuses('C15')), findsOneWidget);
    expect(find.byKey(const ValueKey('bus-0')), findsNothing);
  });

  testWidgets('a failure says so in plain words and does not crash', (
    tester,
  ) async {
    await pumpResults(
      tester,
      onBuses: (id, ruta) async => throw const BusesUnavailable(),
    );
    await abrirMapa(tester);
    expect(tester.takeException(), isNull);
    expect(find.text(busesFalla), findsOneWidget);
    expect(find.byKey(const ValueKey('bus-0')), findsNothing);
  });

  for (final dark in [false, true]) {
    testWidgets('fits at text scale 1.3 in ${dark ? 'dark' : 'light'} mode', (
      tester,
    ) async {
      for (final estado in [
        BusesRuta('troncal-07103', 'C15', BusesEstado.listo, _dosBuses),
        const BusesRuta('troncal-07103', 'C15', BusesEstado.listo, []),
        const BusesRuta('troncal-07103', 'C15', BusesEstado.falla, []),
        const BusesRuta('troncal-07103', 'C15', BusesEstado.cargando, []),
      ]) {
        await tester.pumpWidget(_host(estado, scale: 1.3, dark: dark));
        await tester.pump();
        expect(tester.takeException(), isNull);
        expect(find.text('¿Dónde va el C15?'), findsOneWidget);
        expect(find.widgetWithText(CkButton, busesOcultar), findsOneWidget);
      }
    });

    testWidgets('the live panel with «Ver dónde va» fits at text scale 1.3 in '
        '${dark ? 'dark' : 'light'} mode', (tester) async {
      String? pedida;
      await tester.pumpWidget(
        MaterialApp(
          theme: dark ? MiradorTheme.dark : MiradorTheme.light,
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(360, 800),
              textScaler: TextScaler.linear(1.3),
            ),
            child: Scaffold(
              body: SingleChildScrollView(
                child: Padding(
                  padding: const EdgeInsets.all(miradorGutter),
                  child: ProximoBusPanel(
                    buses: const [],
                    ahora: ahora,
                    enVivo: BusEnVivo(
                      llegada: llegada('C15', 'Portal Suba', 4),
                      parada: _parada,
                      minutosCaminando: 3,
                    ),
                    onVerDondeVa: (ruta) => pedida = ruta,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      await tester.tap(find.widgetWithText(CkButton, busesVerDondeVa));
      expect(pedida, 'C15');
    });
  }
}
