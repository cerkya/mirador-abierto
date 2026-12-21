import 'package:flutter_test/flutter_test.dart';
import 'package:mirador/src/obras/obras_copy.dart';
import 'package:mirador/src/obras/plata.dart';

import 'fakes.dart';

void main() {
  Map<String, Object?> json() => {
    'ciudad': 'Ibagué',
    'departamento': 'Tolima',
    'anio': 2026,
    'total': 693709121468,
    'contratos': 9413,
    'porTipo': [
      {'tipo': 'Prestación de servicios', 'total': 5000, 'contratos': 3},
    ],
    'porEntidad': [
      {'entidad': 'ALCALDIA DE IBAGUE', 'total': 9000, 'contratos': 4},
    ],
    'mayores': [
      {
        'id': 'CO1.PCCNTR.9',
        'objeto': 'SUMINISTRO DE ALIMENTOS ESCOLARES',
        'entidad': 'ALCALDIA DE IBAGUE',
        'contratista': 'ALIMENTOS SAS',
        'valor': 123456789,
        'firma': '2026-03-01',
        'url': 'https://community.secop.gov.co/Public/Tendering/9',
      },
    ],
  };

  test('reads the whole answer', () {
    expect(Plata.tryFromJson(json(), otras: ['Ibagué rural']), plataIbague);
  });

  test('keeps the optional fields of a contract empty when null', () {
    final raw = json()
      ..['mayores'] = [
        {
          'id': 'a',
          'objeto': 'X',
          'valor': 5,
          'entidad': null,
          'contratista': null,
          'firma': null,
          'url': null,
        },
      ];
    expect(Plata.tryFromJson(raw)!.mayores, [
      const PlataContrato(id: 'a', objeto: 'X', valor: 5),
    ]);
  });

  test('names an entity the SECOP left blank instead of dropping it', () {
    final raw = json()
      ..['porEntidad'] = [
        {'entidad': null, 'total': 700, 'contratos': 2},
      ];
    expect(Plata.tryFromJson(raw)!.porEntidad, [
      const PlataGrupo(nombre: entidadSinNombre, total: 700, contratos: 2),
    ]);
  });

  test('skips malformed entries and keeps the good ones', () {
    final raw = json()
      ..['porTipo'] = [
        {'tipo': 'Bueno', 'total': 1, 'contratos': 1},
        {'tipo': '', 'total': 1, 'contratos': 1},
        {'tipo': 'Sin total', 'contratos': 1},
        {'tipo': 'Negativo', 'total': -1, 'contratos': 1},
        'x',
        null,
      ]
      ..['porEntidad'] = 'no es lista'
      ..['mayores'] = [
        {'id': 'a', 'objeto': 'X'},
        {'objeto': 'Y', 'valor': 1},
        7,
        {'id': 'b', 'objeto': 'Z', 'valor': 2},
      ];
    final plata = Plata.tryFromJson(raw, otras: ['Rural', '', 3, 'Otra'])!;
    expect(plata.porTipo, [
      const PlataGrupo(nombre: 'Bueno', total: 1, contratos: 1),
    ]);
    expect(plata.porEntidad, isEmpty);
    expect([for (final c in plata.mayores) c.id], ['b']);
    expect(plata.otras, ['Rural', 'Otra']);
  });

  test('rejects an answer without the headline figures', () {
    expect(Plata.tryFromJson(null), isNull);
    expect(Plata.tryFromJson('x'), isNull);
    for (final key in ['ciudad', 'anio', 'total', 'contratos']) {
      expect(Plata.tryFromJson(json()..remove(key)), isNull, reason: key);
    }
    expect(Plata.tryFromJson(json()..['anio'] = '2026'), isNull);
  });

  test('tolerates a missing otras', () {
    expect(Plata.tryFromJson(json())!.otras, isEmpty);
    expect(Plata.tryFromJson(json(), otras: 'x')!.otras, isEmpty);
  });

  group('copy', () {
    test('titles the card and sums up with thousands separators', () {
      expect(plataTitle(plataIbague), 'La plata de Ibagué en 2026');
      expect(
        plataResumen(plataIbague),
        r'Las entidades del municipio firmaron 9.413 contratos por '
        r'$693.709.121.468.',
      );
    });

    test('says contract in the singular', () {
      const una = Plata(ciudad: 'Cali', anio: 2026, total: 1000, contratos: 1);
      expect(
        plataResumen(una),
        r'Las entidades del municipio firmaron 1 contrato por $1.000.',
      );
    });

    test('lines a group and a contract', () {
      expect(
        plataLinea(plataIbague.porTipo.first),
        r'Prestación de servicios · $5.000',
      );
      expect(plataContratoLineas(plataIbague.mayores.first), [
        r'$123.456.789',
        'Contratista: ALIMENTOS SAS',
        'Contrata: ALCALDIA DE IBAGUE',
        'Firmado el 1 mar. 2026.',
      ]);
      expect(
        plataContratoLineas(
          const PlataContrato(id: 'a', objeto: 'X', valor: 5),
        ),
        [r'$5'],
      );
    });

    test('reads one sentence aloud', () {
      expect(
        plataSpoken(plataIbague),
        r'La plata de Ibagué en 2026: Las entidades del municipio firmaron '
        r'9.413 contratos por $693.709.121.468.',
      );
    });
  });
}
