import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mirador/src/paraderos/geo.dart';
import 'package:mirador/src/settings/municipio.dart';

void main() {
  final municipios = Municipios.parse(
    File('assets/municipios.json').readAsStringSync(),
  );

  List<String> codigos(String texto) => [
    for (final m in municipios.buscar(texto)) m.codigo,
  ];

  test('holds every DIVIPOLA municipality once', () {
    final todos = municipios.todos.toList();
    expect(todos, hasLength(1122));
    expect({for (final m in todos) m.codigo}, hasLength(1122));
    for (final m in todos) {
      expect(m.codigo, matches(RegExp(r'^\d{5}$')));
    }
  });

  test('every name sent to the API has 3 to 60 characters with letters', () {
    final letras = RegExp(r'\p{L}', unicode: true);
    for (final m in municipios.todos) {
      expect(m.consulta.length, inInclusiveRange(3, 60), reason: m.codigo);
      expect(
        letras.allMatches(m.consulta).length,
        greaterThanOrEqualTo(3),
        reason: m.codigo,
      );
    }
  });

  test('Bogotá is the default town, sent to the API as Bogotá', () {
    expect(Municipio.bogota.codigo, '11001');
    expect(Municipio.bogota.consulta, 'Bogotá');
    expect(Municipio.bogota.etiqueta, 'Bogotá, D.C.');
    expect(municipios.porCodigo('11001'), Municipio.bogota);
  });

  test('shows the town with its department', () {
    expect(municipios.porCodigo('05001')!.etiqueta, 'Medellín, Antioquia');
    expect(
      municipios.porCodigo('76001')!.etiqueta,
      'Santiago de Cali, Valle del Cauca',
    );
  });

  group('search by name', () {
    test('ignores accents and case', () {
      for (final texto in ['medellin', 'MEDELLÍN', 'Medellín', ' medellín ']) {
        expect(codigos(texto).first, '05001', reason: texto);
      }
      for (final texto in ['bogota', 'BOGOTÁ', 'Bogotá d.c.']) {
        expect(codigos(texto).first, '11001', reason: texto);
      }
    });

    test('finds a town by its common name as well as its official one', () {
      expect(codigos('cucuta').first, '54001');
      expect(codigos('san jose de cucuta').first, '54001');
      expect(codigos('cali').first, '76001');
      expect(codigos('cartagena').first, '13001');
    });

    test('finds a town by any word of its name', () {
      expect(codigos('leyva'), contains('15407'));
      expect(codigos('villa de ley'), ['15407']);
    });

    test('nothing typed or nothing found gives no towns', () {
      expect(codigos(''), isEmpty);
      expect(codigos('   '), isEmpty);
      expect(codigos('zzzz'), isEmpty);
    });

    test('gives at most the limit', () {
      expect(municipios.buscar('san', limite: 5), hasLength(5));
    });
  });

  group('nearest town to a point', () {
    test('Plaza de Bolívar is Bogotá', () {
      expect(
        municipios.cercano(const GeoPoint(4.5981, -74.0760)).codigo,
        '11001',
      );
    });

    test('Parque Berrío is Medellín', () {
      expect(
        municipios.cercano(const GeoPoint(6.2499, -75.5683)).codigo,
        '05001',
      );
    });

    test('the main square of Villa de Leyva is Villa de Leyva', () {
      expect(
        municipios.cercano(const GeoPoint(5.6336, -73.5244)).codigo,
        '15407',
      );
    });
  });

  group('nearest of a few towns', () {
    const mercados = ['05001', '15001', '11001', '76001', '76001'];

    test('a town among them is its own nearest', () {
      expect(municipios.cercanoEntre('05001', mercados)?.codigo, '05001');
    });

    test('picks the town whose seat is nearest to the town seat', () {
      expect(municipios.cercanoEntre('15238', mercados)?.codigo, '15001');
      expect(municipios.cercanoEntre('25754', mercados)?.codigo, '11001');
    });

    test('skips codes it does not know, and has none for none', () {
      expect(
        municipios.cercanoEntre('15238', ['99999', '05001'])?.codigo,
        '05001',
      );
      expect(municipios.cercanoEntre('15238', ['99999']), isNull);
      expect(municipios.cercanoEntre('99999', mercados), isNull);
    });
  });
}
