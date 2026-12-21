import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mirador/src/lugares/sitio.dart';
import 'package:mirador/src/paraderos/geo.dart';
import 'package:mirador/src/paraderos/paradero.dart';

import '../paraderos/fakes.dart';

Map<String, Object?> sitioJson(
  String id,
  String nombre,
  String tipo,
  double lat,
  double lon, {
  int? radio,
  List<String>? alias,
}) => {
  'id': id,
  'nombre': nombre,
  'tipo': tipo,
  'lat': lat,
  'lon': lon,
  'radio': ?radio,
  'alias': ?alias,
};

Uint8List sitiosBody(List<Object?> lugares) => Uint8List.fromList(
  utf8.encode(
    jsonEncode({'generado': '2026-12-11T08:00:00.000Z', 'lugares': lugares}),
  ),
);

const _metrosPorGrado = 111195.08;

double _norte(double lat, double metros) => lat + metros / _metrosPorGrado;

void main() {
  late ParaderosIndex paraderos;
  late SitiosIndex sitios;

  setUpAll(() async {
    paraderos = await parseParaderos(
      stopsBody(
        stops: [
          stopJson(
            'troncal-07107',
            'Universidad Nacional',
            'troncal',
            4.637121,
            -74.079326,
            direccion: 'KR 30 - CL 45',
          ),
          stopJson(
            'zonal-912A00',
            'Est. Universidad Nacional',
            'zonal',
            4.635091,
            -74.078832,
            direccion: 'CL 45A - NQS',
          ),
          stopJson(
            'zonal-101A05',
            'Estación U. Nacional',
            'zonal',
            4.634799,
            -74.079762,
            direccion: 'AV. NQS - CL 45',
          ),
          stopJson(
            'zonal-461A05',
            'Estación Corferias',
            'zonal',
            4.633881,
            -74.087839,
            direccion: 'AC 26 - KR 39',
          ),
          stopJson(
            'troncal-14004',
            'Museo del Oro',
            'troncal',
            4.601153,
            -74.072908,
            direccion: 'KR 2',
          ),
          stopJson(
            'zonal-198A00',
            'Fundación Oftalmológica Nacional',
            'zonal',
            4.637421,
            -74.065605,
            direccion: 'AK 13 - CL 50',
          ),
          stopJson(
            'zonal-098A00',
            'Br. Chapinero Central',
            'zonal',
            4.644222,
            -74.064462,
            direccion: 'AK 13 - CL 57',
          ),
          stopJson(
            'zonal-376A00',
            'Br. Chapinero Central',
            'zonal',
            4.641022,
            -74.062612,
            direccion: 'AK 7 - CL 55',
          ),
          stopJson(
            'zonal-052A00',
            'Br. Chapinero Norte',
            'zonal',
            4.651043,
            -74.063639,
            direccion: 'CL 64 - AV. Caracas',
          ),
          stopJson(
            'zonal-330A00',
            'Cementerio Chapinero',
            'zonal',
            4.662573,
            -74.074453,
            direccion: 'AC 68 - KR 28B',
          ),
          stopJson(
            'zonal-896A00',
            'RapiCADE Chapinero',
            'zonal',
            4.64008,
            -74.06342,
            direccion: 'CL 54 - KR 10',
          ),
          stopJson(
            'zonal-BD-031A',
            'Los Rosales',
            'zonal',
            4.660083,
            -74.051381,
            direccion: 'AK 7 - CL 78',
          ),
          stopJson(
            'zonal-918A00',
            'Br. Juan XXIII',
            'zonal',
            4.664716,
            -74.061954,
            direccion: 'CL 76 - KR 20B',
          ),
        ],
      ),
    );
    sitios = await parseSitios(
      sitiosBody([
        sitioJson(
          'osm-r10307846',
          'Universidad Nacional de Colombia',
          'universidad',
          4.637826,
          -74.084724,
          radio: 600,
          alias: ['la nacho', 'unal', 'nacional'],
        ),
        sitioJson(
          'osm-w24265872',
          'Museo de Arte de la Universidad Nacional de Colombia',
          'museo',
          4.634566,
          -74.080844,
          alias: ['Museo de Arte'],
        ),
        sitioJson(
          'osm-n7661777476',
          'Chapinero',
          'barrio',
          4.636585,
          -74.06502,
          alias: ['UPZ Chapinero'],
        ),
        sitioJson(
          'osm-n7604207379',
          'Localidad Chapinero',
          'localidad',
          4.657218,
          -74.046433,
        ),
        sitioJson(
          'osm-n1661279380',
          'Hospital de Chapinero',
          'hospital',
          4.665594,
          -74.063302,
        ),
        sitioJson(
          'osm-n5173588245',
          'Centro Comercial Chapinero 57',
          'centro_comercial',
          4.644289,
          -74.064289,
        ),
        sitioJson(
          'osm-n3638090405',
          'Museo del Oro',
          'museo',
          4.60184,
          -74.071853,
        ),
      ]),
    );
  });

  List<String> filas(List<LugarEncontrado> found) => [
    for (final l in found) l.sitio?.nombre ?? l.paradero.nombre,
  ];

  group('the cases of the live join', () {
    test('«universidad nacional»: the station, then the sitio, then stops; '
        'no Odontología row', () {
      final found = paraderos.searchPlaces(
        'universidad nacional',
        sitios: sitios,
      );
      expect(found.first.paradero.id, 'troncal-07107');
      expect(found.first.sitio, isNull);
      expect(filas(found), [
        'Universidad Nacional',
        'Universidad Nacional de Colombia',
        'Museo de Arte de la Universidad Nacional de Colombia',
        'Est. Universidad Nacional',
      ]);
      expect(
        filas(found),
        isNot(
          contains('Facultad de Odontología Universidad Nacional de Colombia'),
        ),
      );
      final unal = found[1];
      expect(unal.sitio!.id, 'osm-r10307846');
      expect(unal.paradero.id, 'zonal-461A05');
      expect(unal.metros, 0);
    });

    test('«la nacho» finds the sitio by its alias', () {
      final found = paraderos.searchPlaces('la nacho', sitios: sitios);
      expect(found, hasLength(1));
      expect(found.single.sitio!.id, 'osm-r10307846');
    });

    test('«chapinero» puts the barrio Chapinero first among sitios', () {
      final found = paraderos.searchPlaces('chapinero', sitios: sitios);
      final first = found.firstWhere((l) => l.sitio != null);
      expect(first.sitio!.nombre, 'Chapinero');
      expect(first.sitio!.tipo, 'barrio');
      expect(first.metros, 0);
    });

    test('«museo del oro» lists the station and no row for the museum', () {
      final found = paraderos.searchPlaces('museo del oro', sitios: sitios);
      expect(found, hasLength(1));
      expect(found.single.paradero.id, 'troncal-14004');
      expect(found.single.sitio, isNull);
    });
  });

  group('2A matching', () {
    test('every typed word must fall in the name or in one alias', () {
      expect(
        filas(paraderos.searchPlaces('unal', sitios: sitios)),
        contains('Universidad Nacional de Colombia'),
      );
      expect(
        filas(paraderos.searchPlaces('unal colombia', sitios: sitios)),
        isEmpty,
      );
      expect(filas(paraderos.searchPlaces('upz chap', sitios: sitios)), [
        'Chapinero',
      ]);
    });

    test('a typed word must start a word, accents fold', () {
      expect(filas(paraderos.searchPlaces('olombia', sitios: sitios)), isEmpty);
      expect(
        filas(paraderos.searchPlaces('COMERCIAL chapínero', sitios: sitios)),
        ['Centro Comercial Chapinero 57'],
      );
    });

    test('street words do not apply to sitios', () async {
      final stops = await parseParaderos(
        stopsBody(
          stops: [stopJson('zonal-1', 'Parada Uno', 'zonal', 4.6, -74.1)],
        ),
      );
      final places = await parseSitios(
        sitiosBody([sitioJson('osm-n1', 'Parque Cl 80', 'parque', 4.6, -74.1)]),
      );
      expect(stops.searchPlaces('calle 80', sitios: places), isEmpty);
      expect(filas(stops.searchPlaces('cl 80', sitios: places)), [
        'Parque Cl 80',
      ]);
    });

    test('without sitios, or with none matching, rows are the stops alone', () {
      for (final q in ['universidad', 'chapinero', 'br', 'calle 72']) {
        expect(
          paraderos.searchPlaces(q, sitios: SitiosIndex(sitios: const [])),
          paraderos.searchPlaces(q),
        );
      }
      expect(
        paraderos.searchPlaces('br juan', sitios: sitios),
        paraderos.searchPlaces('br juan'),
      );
    });
  });

  group('2A order and share', () {
    late ParaderosIndex lejos;

    setUpAll(() async {
      lejos = await parseParaderos(
        stopsBody(
          stops: [
            for (var i = 0; i < 10; i++)
              stopJson(
                'zonal-${i.toString().padLeft(2, '0')}',
                'Parada $i',
                i < 3 ? 'troncal' : 'zonal',
                4.6 + i * 0.01,
                -74.1,
              ),
          ],
        ),
      );
    });

    test('sitios: exact name, then prefix, then weight, then shorter name, '
        'then id', () async {
      final places = await parseSitios(
        sitiosBody([
          sitioJson('osm-n9', 'Casa Sol', 'justicia', 4.6, -74.1),
          sitioJson('osm-n8', 'Sede Sol', 'algo_nuevo', 4.6, -74.1),
          sitioJson('osm-n7', 'Barrio el Sol', 'barrio', 4.6, -74.1),
          sitioJson('osm-n6', 'Hospital del Sol', 'hospital', 4.6, -74.1),
          sitioJson('osm-n5', 'Terminal Sol', 'terminal', 4.6, -74.1),
          sitioJson('osm-n4', 'Museo Sol', 'museo', 4.6, -74.1),
          sitioJson('osm-n3', 'Sol Naciente', 'interes', 4.6, -74.1),
          sitioJson('osm-n2', 'Sol', 'iglesia', 4.6, -74.1),
          sitioJson('osm-n1', 'Arte Sol', 'museo', 4.6, -74.1),
        ]),
      );
      expect(filas(lejos.searchPlaces('sol', sitios: places)), [
        'Sol',
        'Sol Naciente',
        'Arte Sol',
        'Museo Sol',
        'Terminal Sol',
        'Hospital del Sol',
        'Barrio el Sol',
        'Sede Sol',
      ]);
      expect(
        lejos.searchPlaces('sol', sitios: places, limit: 9).last.sitio!.id,
        'osm-n9',
      );
    });

    test(
      'stations, then sitios, then zonal stops; 4 and 4 when both fill',
      () async {
        final places = await parseSitios(
          sitiosBody([
            for (var i = 0; i < 6; i++)
              sitioJson('osm-n$i', 'Parada Sitio $i', 'parque', 4.6, -74.1),
          ]),
        );
        final found = lejos.searchPlaces('parada', sitios: places);
        expect(filas(found), [
          'Parada 0',
          'Parada 1',
          'Parada 2',
          'Parada Sitio 0',
          'Parada Sitio 1',
          'Parada Sitio 2',
          'Parada Sitio 3',
          'Parada 3',
        ]);
      },
    );

    test(
      'zonal stops fill what sitios leave; sitios fill what stops leave',
      () async {
        final dos = await parseSitios(
          sitiosBody([
            for (var i = 0; i < 2; i++)
              sitioJson('osm-n$i', 'Parada Sitio $i', 'parque', 4.6, -74.1),
          ]),
        );
        expect(filas(lejos.searchPlaces('parada', sitios: dos)), [
          'Parada 0',
          'Parada 1',
          'Parada 2',
          'Parada Sitio 0',
          'Parada Sitio 1',
          'Parada 3',
          'Parada 4',
          'Parada 5',
        ]);
        final muchos = await parseSitios(
          sitiosBody([
            for (var i = 0; i < 9; i++)
              sitioJson('osm-n$i', 'Parada Sitio $i', 'parque', 4.6, -74.1),
          ]),
        );
        final pocas = await parseParaderos(
          stopsBody(
            stops: [stopJson('troncal-1', 'Parada A', 'troncal', 4.6, -74.1)],
          ),
        );
        final found = pocas.searchPlaces('parada', sitios: muchos);
        expect(filas(found), [
          'Parada A',
          for (var i = 0; i < 7; i++) 'Parada Sitio $i',
        ]);
        final uno = await parseSitios(
          sitiosBody([
            sitioJson('osm-n0', 'Parada Sitio 0', 'parque', 4.601, -74.17),
          ]),
        );
        final seis = await parseParaderos(
          stopsBody(
            stops: [
              for (var i = 0; i < 6; i++)
                stopJson(
                  'troncal-$i',
                  'Parada $i',
                  'troncal',
                  4.6,
                  -74.2 + i * 0.01,
                ),
            ],
          ),
        );
        expect(filas(seis.searchPlaces('parada', sitios: uno)), [
          for (var i = 0; i < 6; i++) 'Parada $i',
          'Parada Sitio 0',
        ]);
        expect(filas(lejos.searchPlaces('parada sitio', sitios: muchos)), [
          for (var i = 0; i < 8; i++) 'Parada Sitio $i',
        ]);
      },
    );

    test(
      'more than 4 stations: 4 stations and 4 sitios, no zonal stop',
      () async {
        final estaciones = await parseParaderos(
          stopsBody(
            stops: [
              for (var i = 0; i < 9; i++)
                stopJson(
                  'stop-$i',
                  'Parada $i',
                  i < 6 ? 'troncal' : 'zonal',
                  4.6,
                  -74.1 + i * 0.01,
                ),
            ],
          ),
        );
        final places = await parseSitios(
          sitiosBody([
            for (var i = 0; i < 6; i++)
              sitioJson('osm-n$i', 'Parada Sitio $i', 'parque', 4.6, -74.1),
          ]),
        );
        expect(filas(estaciones.searchPlaces('parada', sitios: places)), [
          'Parada 0',
          'Parada 1',
          'Parada 2',
          'Parada 3',
          'Parada Sitio 0',
          'Parada Sitio 1',
          'Parada Sitio 2',
          'Parada Sitio 3',
        ]);
        expect(
          estaciones.searchPlaces('parada'),
          hasLength(8),
          reason: 'without sitios the stations still take every row',
        );
      },
    );

    test('a sitio named as a listed stop within 300 m is not listed; '
        'farther it is', () async {
      final stops = await parseParaderos(
        stopsBody(
          stops: [stopJson('troncal-1', 'Plaza Mayor', 'troncal', 4.6, -74.1)],
        ),
      );
      final cerca = await parseSitios(
        sitiosBody([
          sitioJson(
            'osm-n1',
            'Plaza Mayor',
            'interes',
            _norte(4.6, 290),
            -74.1,
          ),
        ]),
      );
      final lejana = await parseSitios(
        sitiosBody([
          sitioJson(
            'osm-n1',
            'Plaza Mayor',
            'interes',
            _norte(4.6, 320),
            -74.1,
          ),
        ]),
      );
      expect(stops.searchPlaces('plaza', sitios: cerca), hasLength(1));
      final found = stops.searchPlaces('plaza', sitios: lejana);
      expect(filas(found), ['Plaza Mayor', 'Plaza Mayor']);
      expect(found.last.sitio!.id, 'osm-n1');
      expect(found.last.paradero.id, 'troncal-1');
    });
  });

  group('2B from a sitio to its stop', () {
    late ParaderosIndex una;

    setUpAll(() async {
      una = await parseParaderos(
        stopsBody(
          stops: [stopJson('zonal-1', 'Parada Uno', 'zonal', 4.6, -74.1)],
        ),
      );
    });

    Future<LugarEncontrado?> fila(
      String tipo,
      double metros, {
      int? radio,
    }) async {
      final places = await parseSitios(
        sitiosBody([
          sitioJson(
            'osm-n1',
            'Lugar Prueba',
            tipo,
            _norte(4.6, metros),
            -74.1,
            radio: radio,
          ),
        ]),
      );
      final found = una.searchPlaces('lugar', sitios: places);
      return found.isEmpty ? null : found.single;
    }

    test('the row sends the nearest stop and carries the walk', () async {
      final row = (await fila('hospital', 99))!;
      expect(row.paradero.id, 'zonal-1');
      expect(row.metros, closeTo(99, 0.5));
      expect(row.minutosAPie, isNull);
      expect(row.lejos, isFalse);
    });

    test('minutes only over 160 m', () async {
      expect((await fila('hospital', 159))!.minutosAPie, isNull);
      expect((await fila('hospital', 320))!.minutosAPie, 4);
    });

    test('the walk is minus radio and never below 0', () async {
      expect((await fila('parque', 700, radio: 550))!.metros, closeTo(150, 1));
      expect((await fila('parque', 454, radio: 550))!.metros, 0);
    });

    test('a barrio or localidad never walks', () async {
      expect((await fila('barrio', 1500))!.metros, 0);
      expect((await fila('localidad', 1500))!.lejos, isFalse);
    });

    test('over 1,200 m of walk the row is far and still listed', () async {
      expect((await fila('hospital', 1190))!.lejos, isFalse);
      final far = (await fila('hospital', 1250))!;
      expect(far.lejos, isTrue);
      expect(far.minutosAPie, walkingMinutes(far.metros));
    });

    test('over 2,000 m to the nearest stop the sitio is not listed', () async {
      expect(await fila('hospital', 1990), isNotNull);
      expect(await fila('hospital', 2010), isNull);
      expect(await fila('barrio', 2010), isNull);
      expect(await fila('parque', 2100, radio: 600), isNull);
    });

    test('lugarDeSitio gives the stop of a chosen sitio as of now', () {
      final unal = sitios.sitios.firstWhere((s) => s.id == 'osm-r10307846');
      final row = paraderos.lugarDeSitio(unal)!;
      expect(row.paradero.id, 'zonal-461A05');
      expect(row.sitio, unal);
      expect(row.metros, 0);
      final oro = sitios.sitios.firstWhere((s) => s.id == 'osm-n3638090405');
      expect(paraderos.lugarDeSitio(oro)!.paradero.id, 'troncal-14004');
      expect(
        paraderos.lugarDeSitio(oro)!.metros,
        closeTo(
          haversineMeters(oro.punto, const GeoPoint(4.601153, -74.072908)),
          0.01,
        ),
      );
      final otra = SitiosIndex(
        sitios: [
          Sitio(
            id: 'osm-n2',
            nombre: 'Lejano',
            tipo: 'museo',
            punto: GeoPoint(_norte(4.6, 2500), -74.1),
          ),
        ],
      );
      expect(una.lugarDeSitio(otra.sitios.single), isNull);
    });
  });

  group('parseSitios', () {
    test('reads the section 3 shape, skipping rows it cannot place', () async {
      final parsed = await parseSitios(
        sitiosBody([
          sitioJson(
            'osm-r10307846',
            'Universidad Nacional de Colombia',
            'universidad',
            4.637826,
            -74.084724,
            radio: 600,
            alias: ['la nacho', 'unal'],
          ),
          sitioJson(
            'osm-n7661777476',
            '  Chapinero ',
            'barrio',
            4.636585,
            -74.06502,
          ),
          {'id': 'osm-n1', 'nombre': 'Sin punto', 'tipo': 'museo'},
          sitioJson('', 'Sin id', 'museo', 4.6, -74.1),
          sitioJson('osm-n2', ' ', 'museo', 4.6, -74.1),
          sitioJson('osm-n3', 'Fuera', 'museo', 95, -74.1),
          'no es un lugar',
        ]),
      );
      expect(parsed.generado, DateTime.utc(2026, 12, 11, 8));
      expect(parsed.sitios, [
        const Sitio(
          id: 'osm-r10307846',
          nombre: 'Universidad Nacional de Colombia',
          tipo: 'universidad',
          punto: GeoPoint(4.637826, -74.084724),
          radio: 600,
          alias: ['la nacho', 'unal'],
        ),
        const Sitio(
          id: 'osm-n7661777476',
          nombre: 'Chapinero',
          tipo: 'barrio',
          punto: GeoPoint(4.636585, -74.06502),
        ),
      ]);
    });

    test('anything that is not the file throws a FormatException', () {
      expect(
        parseSitios(Uint8List.fromList(utf8.encode('{"paraderos":[]}'))),
        throwsFormatException,
      );
      expect(
        parseSitios(Uint8List.fromList(utf8.encode('[]'))),
        throwsFormatException,
      );
    });
  });
}
