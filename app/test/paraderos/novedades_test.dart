import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mirador/src/paraderos/device_location.dart';
import 'package:mirador/src/paraderos/geo.dart';
import 'package:mirador/src/paraderos/novedades_api.dart';
import 'package:mirador/src/paraderos/novedades_block.dart';
import 'package:mirador/src/paraderos/novedades_models.dart';
import 'package:mirador/src/paraderos/paraderos_cubit.dart';
import 'package:mirador/src/paraderos/paraderos_feature.dart';
import 'package:mirador/src/paraderos/paraderos_state.dart';
import 'package:mirador/src/settings/settings_cubit.dart';
import 'package:mirador/src/settings/settings_store.dart';
import 'package:mirador/src/ui/mirador_header.dart';
import 'package:mirador/src/ui/mirador_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../shell/fakes.dart';
import '../support/mirador_test_app.dart';
import 'fakes.dart';
import 'novedades_fakes.dart';
import 'salidas_fakes.dart';

const _cuerpo = '''
{
  "generado": "2026-11-30T12:00:00.000Z",
  "novedades": [
    {
      "titulo": "Desvío de la ruta D20",
      "efecto": "DETOUR",
      "rutas": ["D20"],
      "desde": "2026-11-30T11:00:00.000Z"
    },
    {
      "titulo": "Estación Calle 72 cerrada",
      "detalle": "Por obras, usa la estación Calle 76.",
      "efecto": "NO_SERVICE",
      "rutas": [],
      "desde": "2026-11-30T10:00:00.000Z",
      "hasta": "2026-11-30T23:00:00.000Z"
    },
    { "efecto": "DETOUR", "rutas": [] },
    "no es una novedad"
  ]
}''';

Widget _host(List<Novedad> novedades, {double scale = 1, bool dark = false}) =>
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
              child: NovedadesBlock(novedades: novedades),
            ),
          ),
        ),
      ),
    );

void main() {
  group('parseNovedades', () {
    test('reads every news item it can and skips the rest', () {
      final novedades = parseNovedades(_cuerpo);
      expect(novedades, [
        Novedad(
          titulo: 'Desvío de la ruta D20',
          efecto: 'DETOUR',
          rutas: const ['D20'],
          desde: DateTime.parse('2026-11-30T11:00:00.000Z').toLocal(),
        ),
        Novedad(
          titulo: 'Estación Calle 72 cerrada',
          detalle: 'Por obras, usa la estación Calle 76.',
          efecto: 'NO_SERVICE',
          rutas: const [],
          desde: DateTime.parse('2026-11-30T10:00:00.000Z').toLocal(),
          hasta: DateTime.parse('2026-11-30T23:00:00.000Z').toLocal(),
        ),
      ]);
    });

    test('throws on anything that is not a news answer', () {
      for (final body in ['[]', '{}', '{"novedades": {}}', 'no json']) {
        expect(() => parseNovedades(body), throwsFormatException);
      }
    });
  });

  group('HttpNovedadesApi', () {
    test('asks only for the stop id and reads the answer', () async {
      final pedidas = <Uri>[];
      final api = HttpNovedadesApi(
        baseUrl: 'https://api.test',
        client: MockClient((request) async {
          pedidas.add(request.url);
          return http.Response.bytes(utf8.encode(_cuerpo), 200);
        }),
      );
      expect(await api.fetch('troncal-09122'), hasLength(2));
      expect(pedidas, [
        Uri.parse('https://api.test/v1/paraderos/troncal-09122/novedades'),
      ]);
    });

    test(
      'answers no news when the server fails or cannot be reached',
      () async {
        for (final respuesta in <Future<http.Response> Function()>[
          () async => http.Response('{"error":"novedades_unavailable"}', 503),
          () async => http.Response('{"error":"paradero_no_encontrado"}', 404),
          () async => http.Response('no json', 200),
          () async => throw const SocketException('sin red'),
          () async => throw http.ClientException('cortado'),
        ]) {
          final api = HttpNovedadesApi(client: MockClient((_) => respuesta()));
          expect(await api.fetch('troncal-09122'), isEmpty);
        }
      },
    );
  });

  group('ParaderosCubit news', () {
    late FakeNovedadesApi api;
    late ParaderosCubit cubit;

    Future<void> build(
      Future<List<Novedad>> Function(String id) onFetch, {
      FakeDeviceLocation? location,
      String? ultima,
      DateTime Function()? now,
    }) async {
      api = FakeNovedadesApi(onFetch);
      cubit = ParaderosCubit(
        FakeParaderosCatalog(index: await sampleIndex()),
        location ?? FakeDeviceLocation(),
        novedades: api,
        ultima: MemoryUltimaParadaStore(ultima),
        now: now,
      );
    }

    tearDown(() => cubit.close());

    test('asks once for the nearest stop and keeps its news', () async {
      await build((id) async => const [cierre]);
      await cubit.useMyLocation();
      await pumpEventQueue();
      expect(api.asked, ['troncal-07103']);
      expect(cubit.state.novedadesCerca, [cierre]);
      cubit
        ..verEnVivo()
        ..pausarEnVivo();
      await cubit.retrySalidas();
      expect(api.asked, ['troncal-07103']);
      expect(cubit.state.novedadesCerca, [cierre]);
    });

    test(
      'showing the saved stop and then the same nearest stop asks once',
      () async {
        await build(
          (id) async => const [cierre],
          location: FakeDeviceLocation(checked: LocationAccess.granted),
          ultima: 'troncal-07103',
        );
        await cubit.start();
        await pumpEventQueue();
        expect(api.asked, ['troncal-07103']);
        expect(cubit.state.novedadesCerca, [cierre]);
      },
    );

    test(
      'asks again for the same stop once its news are a minute old',
      () async {
        var reloj = ahora;
        await build((id) async => const [cierre], now: () => reloj);
        await cubit.useMyLocation();
        await pumpEventQueue();
        reloj = ahora.add(const Duration(seconds: 59));
        await cubit.useMyLocation();
        await pumpEventQueue();
        expect(api.asked, ['troncal-07103']);
        reloj = ahora.add(const Duration(minutes: 2));
        await cubit.useMyLocation();
        await pumpEventQueue();
        expect(api.asked, ['troncal-07103', 'troncal-07103']);
        expect(cubit.state.novedadesCerca, [cierre]);
      },
    );

    test('drops a late answer for a stop no longer shown', () async {
      final tarde = Completer<List<Novedad>>();
      await build(
        (id) => id == 'troncal-07103' ? tarde.future : Future.value(const []),
      );
      await cubit.useMyLocation();
      final portal = cubit.index!.paraderos.firstWhere(
        (p) => p.id == 'troncal-02000',
      );
      await cubit.pickStation(portal);
      await pumpEventQueue();
      tarde.complete(const [cierre]);
      await pumpEventQueue();
      expect(api.asked, ['troncal-07103', 'zonal-300A01']);
      expect(cubit.state.results.first.paradero.id, 'zonal-300A01');
      expect(cubit.state.novedadesCerca, isEmpty);
      expect(cubit.state.novedades?.paraderoId, 'zonal-300A01');
    });

    test('a failure leaves no news', () async {
      await build((id) async => throw const SocketException('sin red'));
      await cubit.useMyLocation();
      await pumpEventQueue();
      expect(cubit.state.novedadesCerca, isEmpty);
    });
  });

  group('NovedadesBlock', () {
    testWidgets('shows each title and the routes it touches', (tester) async {
      await tester.pumpWidget(_host(const [desvio, cierre]));
      expect(find.text(novedadesTitulo), findsOneWidget);
      expect(find.text('Desvío de la ruta D20'), findsOneWidget);
      expect(find.text('Estación Calle 72 cerrada'), findsOneWidget);
      expect(find.text('C15'), findsOneWidget);
      expect(find.text('D20'), findsOneWidget);
      expect(find.text(cierre.detalle!), findsNothing);
    });

    testWidgets('a tap shows the detail and another hides it', (tester) async {
      await tester.pumpWidget(_host(const [cierre]));
      await tester.tap(find.text('Estación Calle 72 cerrada'));
      await tester.pumpAndSettle();
      expect(find.text(cierre.detalle!), findsOneWidget);
      await tester.tap(find.text('Estación Calle 72 cerrada'));
      await tester.pumpAndSettle();
      expect(find.text(cierre.detalle!), findsNothing);
    });

    testWidgets('the card tells a screen reader whether it is open', (
      tester,
    ) async {
      await tester.pumpWidget(_host(const [cierre]));
      final titulo = find.text('Estación Calle 72 cerrada');
      expect(
        tester.getSemantics(titulo),
        isSemantics(isButton: true, hasExpandedState: true, isExpanded: false),
      );
      await tester.tap(titulo);
      await tester.pumpAndSettle();
      expect(
        tester.getSemantics(titulo),
        isSemantics(isButton: true, hasExpandedState: true, isExpanded: true),
      );
    });

    testWidgets('an item without detail offers nothing to open', (
      tester,
    ) async {
      await tester.pumpWidget(_host(const [desvio]));
      expect(find.text(novedadesVerMas), findsNothing);
    });

    testWidgets('fits at text scale 1.3 in light and dark', (tester) async {
      tester.view
        ..physicalSize = const Size(360, 800)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      const larga = Novedad(
        titulo:
            'Cierre total de la estación Calle 72 por obras de mantenimiento '
            'de la plataforma y del puente peatonal',
        detalle: 'Usa la estación Calle 76 o la Calle 63 mientras tanto.',
        efecto: 'NO_SERVICE',
        rutas: ['B10', 'B11', 'B13', 'B16', 'C15', 'D20', 'H15', 'J72', 'K23'],
      );
      for (final dark in [false, true]) {
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(
          _host(const [larga, desvio], scale: 1.3, dark: dark),
        );
        await tester.tap(find.textContaining('Cierre total'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text(larga.detalle!), findsOneWidget);
      }
    });
  });

  group('Moverme screen', () {
    late FakeNovedadesApi api;

    Future<void> pumpResults(
      WidgetTester tester,
      Future<List<Novedad>> Function(String id) onFetch,
    ) async {
      api = FakeNovedadesApi(onFetch);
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
                  novedades: api,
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
      final button = find.widgetWithText(CkButton, usarMiUbicacion);
      await tester.ensureVisible(button);
      await tester.pumpAndSettle();
      await tester.tap(button);
      await tester.pumpAndSettle();
    }

    testWidgets('shows the nearest stop news once asked', (tester) async {
      await pumpResults(tester, (id) async => const [cierre]);
      expect(api.asked, ['troncal-07103']);
      expect(
        find.text('Estación Calle 72 cerrada', skipOffstage: false),
        findsOneWidget,
      );
      expect(find.text(novedadesTitulo, skipOffstage: false), findsOneWidget);
    });

    testWidgets('shows nothing when there is no news', (tester) async {
      await pumpResults(tester, (id) async => const []);
      expect(find.text(novedadesTitulo, skipOffstage: false), findsNothing);
    });

    testWidgets('shows nothing when the request fails', (tester) async {
      await pumpResults(tester, (id) async => throw const HttpException('x'));
      expect(find.text(novedadesTitulo, skipOffstage: false), findsNothing);
    });
  });
}
