import 'package:flutter_test/flutter_test.dart';
import 'package:mirador/src/hoy/aire.dart';
import 'package:mirador/src/paraderos/geo.dart';

import 'fakes.dart';

Map<String, Object?> estacionJson({
  Object? id = 'rmcab-9',
  Object? nombre = 'Kennedy',
  Object? lat = 4.62505,
  Object? lon = -74.161333,
  Object? pm25 = 38.3,
  Object? hora = '2026-11-30T19:00:00-05:00',
  Object? categoria = 'danina-grupos-sensibles',
}) => {
  'id': id,
  'nombre': nombre,
  'lat': lat,
  'lon': lon,
  'pm25': pm25,
  'hora': hora,
  'ica': 101,
  'categoria': categoria,
};

void main() {
  group('categories in plain words', () {
    test('uses exactly four labels', () {
      expect(AireCategoria.values.map((c) => c.label).toSet(), {
        'Buena',
        'Aceptable',
        'Dañina para grupos sensibles',
        'Dañina',
      });
    });

    test('maps each API category to its label and advice', () {
      expect(AireCategoria.deClave('buena')!.label, 'Buena');
      expect(
        AireCategoria.deClave('buena')!.consejo,
        'Puedes salir y hacer ejercicio al aire libre.',
      );
      expect(AireCategoria.deClave('aceptable')!.label, 'Aceptable');
      expect(
        AireCategoria.deClave('aceptable')!.consejo,
        'Si tienes problemas para respirar, evita el ejercicio fuerte al aire libre.',
      );
      expect(
        AireCategoria.deClave('danina-grupos-sensibles')!.label,
        'Dañina para grupos sensibles',
      );
      expect(
        AireCategoria.deClave('danina-grupos-sensibles')!.consejo,
        'Si eres mayor, tienes asma o problemas del corazón, evita el ejercicio al aire libre.',
      );
      expect(AireCategoria.deClave('danina')!.label, 'Dañina');
      expect(
        AireCategoria.deClave('danina')!.consejo,
        'Evita el ejercicio al aire libre y, si puedes, quédate en casa con las ventanas cerradas.',
      );
      for (final clave in ['muy-danina', 'peligrosa']) {
        expect(AireCategoria.deClave(clave)!.label, 'Dañina');
        expect(
          AireCategoria.deClave(clave)!.consejo,
          'No hagas ejercicio al aire libre. Quédate en casa con las ventanas cerradas.',
        );
      }
    });

    test('does not know other categories', () {
      expect(AireCategoria.deClave('rara'), isNull);
      expect(AireCategoria.deClave(null), isNull);
    });
  });

  group('nearest station', () {
    test('picks the closest one and measures the distance', () {
      final cerca = estacionMasCercana(estacionesDeEjemplo, cercaDeLasFerias)!;
      expect(cerca.estacion.id, 'rmcab-3');
      expect(cerca.metros, lessThan(100));
    });

    test('says there is none beyond 25 km', () {
      const medellin = GeoPoint(6.2442, -75.5812);
      expect(estacionMasCercana(estacionesDeEjemplo, medellin), isNull);
    });

    test('still finds one just inside 25 km', () {
      const lejos = GeoPoint(4.62505 + 0.22, -74.161333);
      final cerca = estacionMasCercana(estacionesDeEjemplo, lejos);
      expect(cerca, isNotNull);
      expect(cerca!.metros, lessThan(aireCoverageMeters));
    });

    test('says there is none when the list is empty', () {
      expect(estacionMasCercana(const [], cercaDeLasFerias), isNull);
    });
  });

  group('the hour of the reading', () {
    test('writes the Bogotá hour of the reading', () {
      expect(
        medidoA(DateTime.parse('2026-11-30T19:00:00-05:00')),
        'Medido a las 7:00 p. m.',
      );
      expect(
        medidoA(DateTime.parse('2026-12-01T00:00:00Z')),
        'Medido a las 7:00 p. m.',
      );
    });
    test('uses "a la" for one o clock', () {
      expect(
        medidoA(DateTime.parse('2026-11-30T13:00:00-05:00')),
        'Medido a la 1:00 p. m.',
      );
    });
  });

  group('reading the answer', () {
    test('reads a good body', () {
      final estaciones = parseAire({
        'contaminante': 'PM2.5',
        'estaciones': [estacionJson()],
      });
      expect(estaciones, [
        AireEstacion(
          id: 'rmcab-9',
          nombre: 'Kennedy',
          punto: const GeoPoint(4.62505, -74.161333),
          pm25: 38.3,
          hora: DateTime.utc(2026, 12, 1),
          categoria: AireCategoria.daninaGruposSensibles,
        ),
      ]);
    });

    test('skips stations it cannot place or whose category is unknown', () {
      final estaciones = parseAire({
        'estaciones': [
          estacionJson(),
          estacionJson(id: ''),
          estacionJson(lat: 'x'),
          estacionJson(categoria: 'rara'),
          estacionJson(hora: 'ayer'),
          estacionJson(pm25: null),
          'nada',
        ],
      });
      expect(estaciones.length, 1);
    });

    test('throws on a body that is not the answer', () {
      expect(() => parseAire({'estaciones': 'x'}), throwsFormatException);
      expect(() => parseAire([]), throwsFormatException);
    });
  });
}
