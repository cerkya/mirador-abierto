import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mirador/src/hoy/hoy_copy.dart';
import 'package:mirador/src/hoy/hoy_http.dart';
import 'package:mirador/src/hoy/stored_catalog.dart';
import 'package:mirador/src/hoy/wifi.dart';
import 'package:mirador/src/paraderos/geo.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes.dart';
import 'hoy_fixtures.dart';

const _aqui = GeoPoint(4.6665, -74.0750);

Map<String, Object?> puntoJson(
  String id,
  double lat,
  double lon, {
  String? direccion,
  String? fuente,
}) => {
  'id': id,
  'nombre': 'Punto $id',
  'lat': lat,
  'lon': lon,
  'direccion': ?direccion,
  'fuente': ?fuente,
};

void main() {
  group('nearest points', () {
    test('lists the three closest within 2 km, nearest first', () {
      final near = wifiDeEjemplo().nearest(_aqui);
      expect(near.map((c) => c.punto.id), ['41', '42', '43']);
      expect(near.first.metros, lessThan(5));
    });

    test('leaves out points beyond 2 km', () {
      final near = wifiDeEjemplo().nearest(_aqui, count: 10);
      expect(near.map((c) => c.punto.id), isNot(contains('99')));
      expect(near.every((c) => c.metros <= wifiNearMeters), isTrue);
    });

    test('is empty when nothing is within 2 km', () {
      expect(
        wifiDeEjemplo().nearest(const GeoPoint(6.2442, -75.5812)),
        isEmpty,
      );
    });
  });

  group('reading the file', () {
    test('reads the points and the optional address', () async {
      final index = await parseWifi(
        bytesOf({
          'generado': '2026-11-30T07:00:00.000Z',
          'puntos': [
            puntoJson(
              '41',
              4.658123,
              -74.071988,
              direccion: 'Calle 63 # 45-10',
            ),
            puntoJson('42', 4.66, -74.07),
          ],
        }),
      );
      expect(index.generado, DateTime.utc(2026, 11, 30, 7));
      expect(index.puntos.length, 2);
      expect(index.puntos.first.direccion, 'Calle 63 # 45-10');
      expect(index.puntos.last.direccion, isNull);
    });

    test('reads who published each point', () async {
      final index = await parseWifi(
        bytesOf({
          'puntos': [
            puntoJson('p1', 4.81, -75.69, fuente: 'Alcaldía de Pereira'),
            puntoJson('42', 4.66, -74.07, fuente: '  '),
            puntoJson('43', 4.66, -74.07),
          ],
        }),
      );
      expect(index.puntos.map((p) => p.fuente), [
        'Alcaldía de Pereira',
        null,
        null,
      ]);
    });

    test('skips entries it cannot place', () async {
      final index = await parseWifi(
        bytesOf({
          'puntos': [
            puntoJson('41', 4.65, -74.07),
            {'id': '', 'nombre': 'x', 'lat': 1, 'lon': 1},
            {'id': '5', 'nombre': 'x', 'lat': 'a', 'lon': 1},
            {'id': '6', 'nombre': 'x', 'lat': 100, 'lon': 1},
          ],
        }),
      );
      expect(index.puntos.length, 1);
    });

    test('throws when it is not the file', () {
      expect(parseWifi(bytesOf({'puntos': 3})), throwsFormatException);
    });
  });

  group('the source line', () {
    WifiCerca cerca(String id, String? fuente) => WifiCerca(
      WifiPunto(
        id: id,
        nombre: id,
        punto: const GeoPoint(4.8, -75.7),
        fuente: fuente,
      ),
      100,
    );

    test('names each publisher of the shown points once', () {
      expect(
        wifiFuenteDe([
          cerca('a', 'Alcaldía de Pereira'),
          cerca('b', 'Gobernación de Risaralda'),
          cerca('c', 'Alcaldía de Pereira'),
        ]),
        'Fuente: Alcaldía de Pereira y Gobernación de Risaralda (datos abiertos)',
      );
    });

    test(
      'keeps the Bogotá credit when a point does not say who published it',
      () {
        expect(wifiFuenteDe([cerca('a', null)]), wifiSource);
      },
    );

    test('before a search it credits the open data in general', () {
      expect(wifiFuenteDe(const []), wifiSourceGeneral);
    });
  });

  group('the copy on the phone', () {
    late Directory directory;
    late SharedPreferences preferences;
    late DateTime now;
    late List<String?> etags;
    late Future<HoyFileResponse> Function(String? etag) answer;

    StoredCatalog<WifiIndex> build() => StoredCatalog<WifiIndex>(
      name: 'wifi',
      fetch: ({String? etag}) {
        etags.add(etag);
        return answer(etag);
      },
      directory: directory,
      preferences: preferences,
      parse: parseWifi,
      now: () => now,
    );

    final body = bytesOf({
      'puntos': [puntoJson('41', 4.65, -74.07)],
    });

    setUp(() async {
      directory = Directory.systemTemp.createTempSync('wifi_catalog');
      SharedPreferences.setMockInitialValues({});
      preferences = await SharedPreferences.getInstance();
      now = DateTime.utc(2026, 11, 30, 12);
      etags = [];
      answer = (_) async => HoyFileDownloaded(body, etag: '"v1"');
    });

    tearDown(() => directory.deleteSync(recursive: true));

    test('downloads, keeps the file and the ETag', () async {
      final catalog = build();
      expect(await catalog.stored(), isNull);
      final refresh = await catalog.refresh();
      expect(refresh.status, CatalogRefresh.updated);
      expect(refresh.value!.puntos.length, 1);
      expect(etags, [null]);
      expect(preferences.getString('mirador.wifi.etag'), '"v1"');
      expect((await build().stored())!.puntos.length, 1);
    });

    test('sends If-None-Match and keeps the copy on a 304', () async {
      await build().refresh();
      now = now.add(const Duration(hours: 25));
      answer = (_) async => const HoyFileNotModified();
      final catalog = build();
      expect(await catalog.stored(), isNotNull);
      final refresh = await catalog.refresh();
      expect(refresh.status, CatalogRefresh.unchanged);
      expect(etags.last, '"v1"');
      expect((await build().stored())!.puntos.length, 1);
    });

    test('checks at most once a day', () async {
      final catalog = build();
      await catalog.refresh();
      expect(await catalog.stored(), isNotNull);
      expect((await catalog.refresh()).status, CatalogRefresh.skipped);
      expect(etags.length, 1);
    });

    test('keeps the last copy when the phone is offline', () async {
      await build().refresh();
      now = now.add(const Duration(days: 2));
      answer = (_) async => throw const HoyOffline();
      final catalog = build();
      expect(await catalog.stored(), isNotNull);
      expect((await catalog.refresh()).status, CatalogRefresh.unreachable);
      expect((await build().stored())!.puntos.length, 1);
    });

    test('reports a server error and keeps nothing bad', () async {
      answer = (_) async => throw const HoyServerError();
      final catalog = build();
      expect((await catalog.refresh()).status, CatalogRefresh.failed);
      expect(await build().stored(), isNull);
    });

    test('does not keep a file that does not parse', () async {
      answer = (_) async => HoyFileDownloaded(bytesOf({'puntos': 3}));
      final catalog = build();
      expect((await catalog.refresh()).status, CatalogRefresh.failed);
      expect(await build().stored(), isNull);
    });
  });
}
