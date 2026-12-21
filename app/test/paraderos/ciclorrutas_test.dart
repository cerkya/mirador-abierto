import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:latlong2/latlong.dart';
import 'package:mirador/src/hoy/hoy_http.dart';
import 'package:mirador/src/hoy/stored_catalog.dart';
import 'package:mirador/src/paraderos/ciclorrutas_api.dart';
import 'package:mirador/src/paraderos/ciclorrutas_archivo.dart';
import 'package:mirador/src/paraderos/ciclorrutas_layer.dart';
import 'package:mirador/src/paraderos/geo.dart';
import 'package:mirador/src/paraderos/paraderos_map.dart';
import 'package:mirador/src/settings/settings.dart';
import 'package:mirador/src/settings/settings_cubit.dart';
import 'package:mirador/src/settings/settings_store.dart';
import 'package:mirador/src/ui/mirador_theme.dart';
import 'package:mirador/src/ui/mirador_tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes.dart';

const _origen = GeoPoint(4.6110, -74.0600);

const _archivo = '''
{
  "generado": "2026-12-14T07:00:00.000Z",
  "ciclorrutas": [
    {"id": "cerca", "coordenadas": [[-74.0601, 4.6108], [-74.0597, 4.6113]]},
    {"id": "lejos", "coordenadas": [[-74.0974, 4.6841], [-74.0974, 4.6845]]},
    {"id": "corta", "coordenadas": [[-74.06, 4.611]]},
    {"id": "rota", "coordenadas": [[-74.06, 4.611], ["x", 4.612]]}
  ]
}
''';

Uint8List _bytes(String text) => Uint8List.fromList(utf8.encode(text));

typedef _Refresh = ({CatalogRefresh status, RedCiclorrutas? value});

class _Catalog implements Catalog<RedCiclorrutas> {
  _Catalog({this.copia, required this.alRefrescar});

  RedCiclorrutas? copia;
  final Future<_Refresh> Function() alRefrescar;
  int lecturas = 0;
  int refrescos = 0;

  @override
  Future<RedCiclorrutas?> stored() async {
    lecturas++;
    return copia;
  }

  @override
  Future<_Refresh> refresh() {
    refrescos++;
    return alRefrescar();
  }
}

_Refresh _r(CatalogRefresh status, [RedCiclorrutas? value]) =>
    (status: status, value: value);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('HttpCiclorrutasApi', () {
    test(
      'asks for the fixed path with no query, no body and no location',
      () async {
        final requests = <http.Request>[];
        final api = HttpCiclorrutasApi(
          client: MockClient((request) async {
            requests.add(request);
            return http.Response.bytes(
              _bytes(_archivo),
              200,
              headers: {'etag': 'W/"abc"'},
            );
          }),
        );
        final first = await api.fetch();
        final again = await api.fetch(etag: 'W/"abc"');

        expect(requests, hasLength(2));
        for (final request in requests) {
          expect(request.method, 'GET');
          expect(
            request.url.toString(),
            'https://api-mirador.cerkya.com/v1/ciclorrutas',
          );
          expect(request.url.hasQuery, isFalse);
          expect(request.bodyBytes, isEmpty);
        }
        expect(requests.first.headers.containsKey('If-None-Match'), isFalse);
        expect(requests.last.headers['If-None-Match'], 'W/"abc"');
        expect((first as HoyFileDownloaded).etag, 'W/"abc"');
        expect(again, isA<HoyFileDownloaded>());
      },
    );

    test('a 304 is not modified', () async {
      final api = HttpCiclorrutasApi(
        client: MockClient((_) async => http.Response('', 304)),
      );
      expect(await api.fetch(etag: 'W/"abc"'), isA<HoyFileNotModified>());
    });
  });

  group('parseCiclorrutas', () {
    test(
      'reads lon,lat pairs and leaves out lanes that are not a line',
      () async {
        final red = await parseCiclorrutas(_bytes(_archivo));
        expect(red.generado, DateTime.utc(2026, 12, 14, 7));
        expect([for (final l in red.lineas) l.id], ['cerca', 'lejos']);
        expect(red.lineas.first.puntos, [
          const GeoPoint(4.6108, -74.0601),
          const GeoPoint(4.6113, -74.0597),
        ]);
      },
    );

    test('anything that is not the lanes file throws', () async {
      for (final body in ['not json', '{"lugares": []}', '[]']) {
        await expectLater(
          parseCiclorrutas(_bytes(body)),
          throwsFormatException,
        );
      }
    });

    test('cuts the network to the lanes that touch an area', () async {
      final red = await parseCiclorrutas(_bytes(_archivo));
      final dentro = red.en(
        sur: 4.60,
        oeste: -74.07,
        norte: 4.62,
        este: -74.05,
      );
      expect([for (final l in dentro) l.id], ['cerca']);
      expect(red.en(sur: 0, oeste: 0, norte: 1, este: 1), isEmpty);
    });
  });

  group('ArchivoCiclorrutas', () {
    test('offline start uses the stored copy', () async {
      final guardada = await parseCiclorrutas(_bytes(_archivo));
      final catalog = _Catalog(
        copia: guardada,
        alRefrescar: () async => _r(CatalogRefresh.unreachable),
      );
      final archivo = ArchivoCiclorrutas(catalog);
      await archivo.cargar();
      expect(archivo.red.value, same(guardada));
      await Future<void>.delayed(Duration.zero);
      expect(catalog.refrescos, 1);
      expect(archivo.red.value, same(guardada));
      archivo.dejarDeSeguir();
    });

    test(
      'a new download replaces the stored copy without waiting for it',
      () async {
        final guardada = await parseCiclorrutas(_bytes(_archivo));
        final nueva = RedCiclorrutas(lineas: const []);
        final listo = Completer<_Refresh>();
        final archivo = ArchivoCiclorrutas(
          _Catalog(copia: guardada, alRefrescar: () => listo.future),
        );
        await archivo.cargar();
        expect(archivo.red.value, same(guardada));
        listo.complete(_r(CatalogRefresh.updated, nueva));
        await Future<void>.delayed(Duration.zero);
        expect(archivo.red.value, same(nueva));
        archivo.dejarDeSeguir();
      },
    );

    test(
      'with nothing stored a failed check is retried on the next call',
      () async {
        var veces = 0;
        final nueva = RedCiclorrutas(lineas: const []);
        final catalog = _Catalog(
          alRefrescar: () async => ++veces == 1
              ? _r(CatalogRefresh.unreachable)
              : _r(CatalogRefresh.updated, nueva),
        );
        final archivo = ArchivoCiclorrutas(catalog);
        await archivo.cargar();
        await Future<void>.delayed(Duration.zero);
        expect(archivo.red.value, isNull);
        await archivo.cargar();
        await Future<void>.delayed(Duration.zero);
        expect(archivo.red.value, same(nueva));
        expect(catalog.refrescos, 2);
        await archivo.cargar();
        expect(catalog.refrescos, 2);
        archivo.dejarDeSeguir();
      },
    );

    test(
      'a second launch with no connection reads the file kept on the phone',
      () async {
        final dir = Directory.systemTemp.createTempSync('ciclorrutas');
        addTearDown(() => dir.deleteSync(recursive: true));
        SharedPreferences.setMockInitialValues({});
        final preferences = await SharedPreferences.getInstance();
        StoredCatalog<RedCiclorrutas> catalog(HttpCiclorrutasApi api) =>
            StoredCatalog<RedCiclorrutas>(
              name: 'ciclorrutas',
              fetch: api.fetch,
              directory: dir,
              preferences: preferences,
              parse: parseCiclorrutas,
            );

        final online = ArchivoCiclorrutas(
          catalog(
            HttpCiclorrutasApi(
              client: MockClient(
                (_) async => http.Response.bytes(_bytes(_archivo), 200),
              ),
            ),
          ),
        );
        await online.cargar();
        for (var i = 0; i < 20 && online.red.value == null; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 10));
        }
        expect(online.red.value?.lineas, hasLength(2));
        online.dejarDeSeguir();

        await preferences.clear();
        final offline = ArchivoCiclorrutas(
          catalog(
            HttpCiclorrutasApi(
              client: MockClient(
                (_) async => throw const SocketException('offline'),
              ),
            ),
          ),
        );
        await offline.cargar();
        expect(offline.red.value?.lineas, hasLength(2));
        offline.dejarDeSeguir();
      },
    );
  });

  group('ParaderosMap bike lanes', () {
    late _Catalog catalog;

    Future<void> pump(
      WidgetTester tester, {
      required Set<Movilidad> movilidad,
      bool scope = true,
      ThemeData? theme,
      double scale = 1,
      bool guardada = true,
    }) async {
      SharedPreferences.setMockInitialValues({
        'mirador.movilidad': [for (final m in movilidad) m.name],
      });
      final settings = SettingsCubit(
        SettingsStore(await SharedPreferences.getInstance()),
      );
      await settings.load();
      final red = await tester.runAsync(
        () => parseCiclorrutas(_bytes(_archivo)),
      );
      catalog = _Catalog(
        copia: guardada ? red : null,
        alRefrescar: () async => _r(CatalogRefresh.failed),
      );
      final archivo = ArchivoCiclorrutas(catalog);
      addTearDown(archivo.dejarDeSeguir);
      final map = ParaderosMap(
        origin: _origen,
        stops: const [],
        originLabel: null,
        tileProvider: FakeTileProvider(),
      );
      await tester.pumpWidget(
        BlocProvider.value(
          value: settings,
          child: MaterialApp(
            theme: theme ?? MiradorTheme.light,
            home: MediaQuery(
              data: MediaQueryData(textScaler: TextScaler.linear(scale)),
              child: Scaffold(
                body: scope
                    ? CiclorrutasScope(archivo: archivo, child: map)
                    : map,
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
    }

    List<Polyline> drawn(WidgetTester tester) => [
      for (final layer in tester.widgetList<PolylineLayer>(
        find.byType(PolylineLayer),
      ))
        ...layer.polylines,
    ];

    testWidgets(
      'with bike mode on it draws the stored lanes of the visible area only',
      (tester) async {
        await pump(tester, movilidad: {Movilidad.bici});
        final lineas = drawn(tester);
        expect(lineas, hasLength(1));
        expect(lineas.single.points, [
          const LatLng(4.6108, -74.0601),
          const LatLng(4.6113, -74.0597),
        ]);
        expect(lineas.single.color, MiradorTokens.light.statusGreen);
        expect(find.textContaining('Ciclorrutas IDU'), findsOneWidget);
        expect(catalog.lecturas, 1);
        expect(catalog.refrescos, 1);
      },
    );

    testWidgets('with bike mode off it reads and downloads nothing', (
      tester,
    ) async {
      await pump(tester, movilidad: {Movilidad.bus});
      expect(catalog.lecturas, 0);
      expect(catalog.refrescos, 0);
      expect(drawn(tester), isEmpty);
      expect(find.textContaining('Ciclorrutas IDU'), findsNothing);
    });

    testWidgets('without the lanes file the map stays as it was', (
      tester,
    ) async {
      await pump(tester, movilidad: {Movilidad.bici}, scope: false);
      expect(catalog.lecturas, 0);
      expect(drawn(tester), isEmpty);
    });

    testWidgets('with no stored copy and a failed download it is silent', (
      tester,
    ) async {
      await pump(tester, movilidad: {Movilidad.bici}, guardada: false);
      expect(catalog.refrescos, 1);
      expect(drawn(tester), isEmpty);
      expect(tester.takeException(), isNull);
      expect(find.byType(SnackBar), findsNothing);
      expect(find.byType(ParaderosMap), findsOneWidget);
    });

    testWidgets('draws in the dark theme colour at text scale 1.3', (
      tester,
    ) async {
      await pump(
        tester,
        movilidad: {Movilidad.bici, Movilidad.pie},
        theme: MiradorTheme.dark,
        scale: 1.3,
      );
      expect(tester.takeException(), isNull);
      expect(drawn(tester).single.color, MiradorTokens.dark.statusGreen);
      expect(find.textContaining('Ciclorrutas IDU'), findsOneWidget);
    });
  });
}
