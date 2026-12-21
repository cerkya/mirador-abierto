import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mirador/src/paraderos/geo.dart';
import 'package:mirador/src/paraderos/paradero.dart';

import 'fakes.dart';

Uint8List body(Object json) =>
    Uint8List.fromList(utf8.encode(jsonEncode(json)));

void main() {
  group('parseParaderos', () {
    test('reads generado and every stop with its type and address', () async {
      final index = await sampleIndex();
      expect(index.generado, DateTime.utc(2026, 11, 29, 7));
      expect(index.paraderos, hasLength(7));
      final portal = index.paraderos.first;
      expect(portal.id, 'troncal-02000');
      expect(portal.nombre, 'Portal Norte – Unicervantes');
      expect(portal.tipo, ParaderoTipo.troncal);
      expect(portal.punto, const GeoPoint(4.754623, -74.046045));
      expect(portal.direccion, 'CL 173');
      expect(index.paraderos[4].direccion, isNull);
      expect(index.paraderos[3].tipo, ParaderoTipo.zonal);
    });

    test('an unknown type is kept as otro', () async {
      final index = await parseParaderos(
        body({
          'generado': '2026-11-29T07:00:00.000Z',
          'paraderos': [stopJson('cable-1', 'Cable', 'cable', 4.5, -74.1)],
        }),
      );
      expect(index.paraderos.single.tipo, ParaderoTipo.otro);
    });

    test('skips entries it cannot place and keeps the rest', () async {
      final index = await parseParaderos(
        body({
          'generado': '2026-11-29T07:00:00.000Z',
          'paraderos': [
            stopJson('zonal-1', 'Bueno', 'zonal', 4.5, -74.1),
            {
              'id': 'zonal-2',
              'nombre': 'Sin lat',
              'tipo': 'zonal',
              'lon': -74.1,
            },
            {
              'id': 'zonal-3',
              'nombre': 'Texto',
              'tipo': 'zonal',
              'lat': 'x',
              'lon': 1,
            },
            {'nombre': 'Sin id', 'tipo': 'zonal', 'lat': 4.5, 'lon': -74.1},
            {'id': 'zonal-5', 'tipo': 'zonal', 'lat': 4.5, 'lon': -74.1},
            'basura',
            stopJson('zonal-6', 'Fuera', 'zonal', 95, -74.1),
          ],
        }),
      );
      expect(index.paraderos.map((p) => p.id), ['zonal-1']);
    });

    test('a missing or odd generado is null, not an error', () async {
      final index = await parseParaderos(body({'paraderos': <Object>[]}));
      expect(index.generado, isNull);
      expect(index.paraderos, isEmpty);
    });

    test('bytes that are not the file throw a FormatException', () async {
      expect(
        () => parseParaderos(Uint8List.fromList(utf8.encode('<html>'))),
        throwsFormatException,
      );
      expect(() => parseParaderos(body([1, 2])), throwsFormatException);
      expect(
        () => parseParaderos(body({'generado': 'x'})),
        throwsFormatException,
      );
    });
  });

  group('nearest', () {
    late ParaderosIndex index;
    setUp(() async => index = await sampleIndex());

    test('orders by distance and carries metres and walking minutes', () {
      final near = index.nearest(avChile, count: 3);
      expect(near.map((c) => c.paradero.id), [
        'troncal-07103',
        'zonal-100A01',
        'troncal-04000',
      ]);
      expect(near[0].metros, lessThan(1));
      expect(near[1].metros, closeTo(45, 10));
      expect(near[0].metros, lessThan(near[1].metros));
      expect(near[1].metros, lessThan(near[2].metros));
      expect(near[1].minutosCaminando, 1);
      expect(near[2].minutosCaminando, walkingMinutes(near[2].metros));
    });

    test('returns every stop when there are fewer than count', () {
      expect(index.nearest(avChile, count: 20), hasLength(7));
    });

    test('can leave one stop out, for a search that starts at a station', () {
      final near = index.nearest(avChile, count: 2, excludeId: 'troncal-07103');
      expect(near.first.paradero.id, 'zonal-100A01');
      expect(near.map((c) => c.paradero.id), isNot(contains('troncal-07103')));
    });

    test('ties and a far origin still give a stable order', () {
      final near = index.nearest(const GeoPoint(0, 0), count: 7);
      final metros = near.map((c) => c.metros).toList();
      expect([...metros]..sort(), metros);
    });

    test('an empty file has no nearest stop', () async {
      final empty = await parseParaderos(
        body({'generado': '2026-11-29T07:00:00.000Z', 'paraderos': <Object>[]}),
      );
      expect(empty.nearest(avChile), isEmpty);
    });
  });

  group('searchStations', () {
    late ParaderosIndex index;
    setUp(() async => index = await sampleIndex());

    test('finds a station by part of its name, ignoring case and accents', () {
      expect(index.searchStations('portal norte').map((p) => p.id), [
        'troncal-02000',
      ]);
      expect(index.searchStations('UNICERVANTES').map((p) => p.id), [
        'troncal-02000',
      ]);
      expect(index.searchStations('portál').map((p) => p.id), [
        'troncal-04000',
        'troncal-02000',
      ]);
    });

    test('every word must match, in any order', () {
      expect(index.searchStations('norte portal').map((p) => p.id), [
        'troncal-02000',
      ]);
      expect(index.searchStations('portal sur'), isEmpty);
    });

    test('only stations are offered, never the zonal stops', () {
      expect(index.searchStations('San Bernardo'), isEmpty);
      expect(index.searchStations('Cra. 30'), isEmpty);
    });

    test('matches the address too, names first', () {
      expect(index.searchStations('CL 72').map((p) => p.id), ['troncal-07103']);
      expect(index.searchStations('chile').map((p) => p.id), ['troncal-07103']);
    });

    test('names that start with the text come before the rest', () {
      expect(index.searchStations('portal').first.id, 'troncal-04000');
    });

    test('blank text finds nothing and the limit is respected', () {
      expect(index.searchStations('   '), isEmpty);
      expect(index.searchStations('o', limit: 2), hasLength(2));
    });
  });
}
