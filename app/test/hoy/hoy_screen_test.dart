import 'dart:convert';

import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mirador/src/hoy/hoy_apis.dart';
import 'package:mirador/src/hoy/hoy_copy.dart';
import 'package:mirador/src/hoy/hoy_http.dart';
import 'package:mirador/src/hoy/pico_y_placa.dart';
import 'package:mirador/src/hoy/stored_catalog.dart';
import 'package:mirador/src/hoy/wifi.dart';
import 'package:mirador/src/paraderos/geo.dart';
import 'package:mirador/src/settings/settings.dart';

import '../paraderos/fakes.dart' show FakeDeviceLocation;
import 'aire_test.dart' show estacionJson;
import 'fakes.dart';
import 'hoy_fixtures.dart';
import 'hoy_harness.dart';

void main() {
  late HoyHarness h;

  setUp(() {
    h = HoyHarness();
  });

  testWidgets('the Hoy tab keeps its heading and the date', (tester) async {
    await h.pump(tester);
    expect(find.byKey(const ValueKey('screen-hoy')), findsOneWidget);
    expect(
      find.ancestor(
        of: find.text(hoyTitle),
        matching: find.byWidgetPredicate(
          (w) => w is Semantics && (w.properties.header ?? false),
        ),
      ),
      findsOneWidget,
    );
  });

  testWidgets('opening Hoy never asks for the location', (tester) async {
    await h.pump(tester, movilidad: {Movilidad.bus, Movilidad.carro});
    expect(h.location!.requests, 0);
    expect(h.location!.reads, 0);
  });

  testWidgets('wifi: lists the three nearest with address and distance', (
    tester,
  ) async {
    await h.pump(tester);
    await tapWifi(tester);
    await reveal(tester, find.text('Parque de los Novios'));
    expect(find.text('Calle 63 # 45-10'), findsOneWidget);
    expect(find.text('Biblioteca'), findsOneWidget);
    expect(find.text('Colegio'), findsOneWidget);
    expect(find.text('Salón comunal'), findsNothing);
    expect(find.text('Plaza lejana'), findsNothing);
    await reveal(tester, find.text(wifiSource));
  });

  testWidgets('wifi: nothing within 2 km says so', (tester) async {
    h.location = FakeDeviceLocation(position: const GeoPoint(6.2442, -75.5812));
    await h.pump(tester);
    await tapWifi(tester);
    await reveal(tester, find.text(wifiNoneMessage));
  });

  testWidgets('wifi: with no list and no network it asks to retry', (
    tester,
  ) async {
    h.wifi = FakeWifiCatalog(
      onRefresh: () async => (status: CatalogRefresh.unreachable, value: null),
    );
    await h.pump(tester);
    await reveal(tester, find.text(wifiOfflineMessage));
    h.wifi!.onRefresh = () async =>
        (status: CatalogRefresh.updated, value: wifiDeEjemplo());
    await tapText(tester, 'Intentar otra vez');
    await reveal(tester, buscarWifi());
  });

  testWidgets('the buttons and choices are at least 44 dp tall', (
    tester,
  ) async {
    h.store = MemoryPicoYPlacaStore(vehiculo: Vehiculo.particular, digito: 6);
    await h.pump(tester, movilidad: {Movilidad.carro, Movilidad.pie});
    await reveal(tester, find.text('Ver el aire cerca de ti'));
    expect(
      tester
          .getSize(find.widgetWithText(CkButton, 'Ver el aire cerca de ti'))
          .height,
      greaterThanOrEqualTo(44),
    );
    await reveal(tester, buscarWifi());
    expect(
      tester
          .getSize(
            find.ancestor(of: buscarWifi(), matching: find.byType(InkWell)),
          )
          .height,
      greaterThanOrEqualTo(44),
    );
    for (final label in ['Carro particular', 'Taxi']) {
      await reveal(tester, find.text(label));
      final caja = find.ancestor(
        of: find.text(label),
        matching: find.byType(Container),
      );
      expect(tester.getSize(caja.first).height, greaterThanOrEqualTo(44));
    }
  });

  testWidgets('Escuchar reads the air, wifi and, for a car, pico y placa', (
    tester,
  ) async {
    await h.pump(tester, movilidad: {Movilidad.carro});
    await tester.tap(find.bySemanticsLabel('Escuchar esta pantalla'));
    await tester.pumpAndSettle();
    final text = h.speaker.spoken.single;
    expect(text, startsWith('Hoy.'));
    expect(text, contains(aireTitle));
    expect(text, contains(wifiTitle));
    expect(text, contains('Pico y placa.'));
  });

  testWidgets('Escuchar leaves pico y placa out for someone on the bus', (
    tester,
  ) async {
    await h.pump(tester);
    await tester.tap(find.bySemanticsLabel('Escuchar esta pantalla'));
    await tester.pumpAndSettle();
    final text = h.speaker.spoken.single;
    expect(text, startsWith('Hoy.'));
    expect(text, isNot(contains('Pico y placa.')));
  });

  testWidgets('no request carries a parameter, a location or a digit', (
    tester,
  ) async {
    final requests = <http.Request>[];
    final client = MockClient((request) async {
      requests.add(request);
      return switch (request.url.path) {
        '/v1/aire' => http.Response(
          jsonEncode({
            'estaciones': [estacionJson()],
          }),
          200,
        ),
        '/v1/wifi' => http.Response(
          jsonEncode({
            'puntos': [
              {
                'id': '41',
                'nombre': 'Parque de los Novios',
                'lat': 4.6665,
                'lon': -74.075,
              },
            ],
          }),
          200,
        ),
        _ => http.Response(jsonEncode(reglasJson()), 200),
      };
    });
    final wifiApi = HttpWifiApi(client: client);
    final catalog = FakeWifiCatalog(
      onRefresh: () async {
        final response = await wifiApi.fetch() as HoyFileDownloaded;
        return (
          status: CatalogRefresh.updated,
          value: await parseWifi(response.bytes),
        );
      },
    );
    h.location = FakeDeviceLocation(
      position: const GeoPoint(4.62505, -74.161333),
    );
    await h.pump(
      tester,
      movilidad: {Movilidad.carro, Movilidad.pie},
      aireApi: HttpAireApi(client: client),
      wifiCatalog: catalog,
      picoApi: HttpPicoYPlacaApi(client: client),
    );
    await tapText(tester, 'Ver el aire cerca de ti');
    await reveal(tester, find.textContaining('Estación Kennedy'));
    await tapWifi(tester);
    await reveal(tester, find.byKey(const ValueKey('pico-digito-7')));
    await tester.tap(find.byKey(const ValueKey('pico-digito-7')));
    await tester.pumpAndSettle();
    expect(requests.map((r) => r.url.path).toSet(), {
      '/v1/aire',
      '/v1/wifi',
      '/v1/pico-y-placa',
    });
    for (final r in requests) {
      expect(r.url.hasQuery, isFalse, reason: '${r.url}');
      expect(r.url.host, 'api-mirador.cerkya.com');
      expect(r.method, 'GET');
      expect(r.bodyBytes, isEmpty);
      expect(
        r.headers.keys.map((k) => k.toLowerCase()),
        isNot(contains('cookie')),
      );
    }
  });

  testWidgets('the other tabs keep their own screens', (tester) async {
    await h.pump(tester);
    await tester.tap(find.byKey(const ValueKey('tab-Moverme')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('screen-moverme')), findsOneWidget);
    expect(find.byKey(const ValueKey('screen-hoy')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('tab-Ajustes')));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Escuchar esta pantalla'));
    await tester.pumpAndSettle();
    expect(h.speaker.spoken.last, startsWith('Ajustes. '));
  });

  testWidgets('the wifi block fits a 360 dp phone at Máxima', (tester) async {
    await loadFonts(tester);
    await h.pump(tester, saved: {'mirador.text_size': 'max'});
    await tapWifi(tester);
    for (final target in [
      find.text('WiFi gratis'),
      find.text('Parque de los Novios'),
      find.text('Calle 63 # 45-10'),
      find.text('Colegio'),
      find.text(wifiStraightLine),
      find.text(wifiSource),
    ]) {
      await reveal(tester, target);
      expect(tester.takeException(), isNull);
    }
    for (final texto in find.byType(Text).evaluate()) {
      if (texto.findAncestorWidgetOfExactType<CkButton>() != null) continue;
      final r = texto.renderObject! as RenderParagraph;
      expect(r.didExceedMaxLines, isFalse);
    }
  });
}
