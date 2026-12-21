import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:mirador/src/hoy/pico_y_placa.dart';

import 'hoy_fixtures.dart';
import 'pico_contrato_fixtures.dart';

void main() {
  final reglas = parseReglas(reglasJson());

  PicoYPlacaResultado ask(Vehiculo v, int? digito, DateTime fecha) =>
      calcularPicoYPlaca(reglas, v, digito, fecha);

  bool restringido(Vehiculo v, int digito, DateTime fecha) =>
      ask(v, digito, fecha) is PicoYPlacaRestringido;

  bool libre(Vehiculo v, int digito, DateTime fecha) =>
      ask(v, digito, fecha) is PicoYPlacaLibre;

  group('cars, literal rows of the Secretaría de Movilidad', () {
    void expectCircula(DateTime fecha, List<int> circulan) {
      for (var d = 0; d <= 9; d++) {
        expect(
          libre(Vehiculo.particular, d, fecha),
          circulan.contains(d),
          reason: '$fecha digit $d',
        );
        expect(
          restringido(Vehiculo.particular, d, fecha),
          !circulan.contains(d),
          reason: '$fecha digit $d',
        );
      }
    }

    test('Thu 1 Oct 2026, odd: 1-5 may circulate, 6-0 restricted', () {
      expectCircula(DateTime(2026, 10, 1), [1, 2, 3, 4, 5]);
    });
    test('Fri 2 Oct 2026, even: 6-0 may circulate', () {
      expectCircula(DateTime(2026, 10, 2), [6, 7, 8, 9, 0]);
    });
    test('Mon 12 Oct 2026, festivo: nobody restricted', () {
      expectCircula(DateTime(2026, 10, 12), [0, 1, 2, 3, 4, 5, 6, 7, 8, 9]);
    });
    test('Tue 13 Oct 2026, odd: 1-5 may circulate', () {
      expectCircula(DateTime(2026, 10, 13), [1, 2, 3, 4, 5]);
    });
    test('Mon 26 Oct 2026, even: 6-0 may circulate', () {
      expectCircula(DateTime(2026, 10, 26), [6, 7, 8, 9, 0]);
    });
    test('Sat 3 and Sun 4 Oct 2026 are free', () {
      for (final day in [3, 4]) {
        expectCircula(DateTime(2026, 10, day), [0, 1, 2, 3, 4, 5, 6, 7, 8, 9]);
      }
    });
    test('Tue 1 Dec 2026, odd: 1-5 may circulate', () {
      expectCircula(DateTime(2026, 12, 1), [1, 2, 3, 4, 5]);
    });
    test('the restriction carries the hours of the rule', () {
      final result = ask(Vehiculo.particular, 6, DateTime(2026, 10, 1));
      expect(
        result,
        const PicoYPlacaRestringido(desde: '06:00', hasta: '21:00'),
      );
    });
  });

  group('taxis, the restricted pair of each day', () {
    void expectPar(DateTime fecha, List<int>? par) {
      for (var d = 0; d <= 9; d++) {
        final esperado = par?.contains(d) ?? false;
        expect(
          restringido(Vehiculo.taxi, d, fecha),
          esperado,
          reason: '$fecha digit $d',
        );
        expect(
          libre(Vehiculo.taxi, d, fecha),
          !esperado,
          reason: '$fecha digit $d',
        );
      }
    }

    test('Thu 1 Oct 5-6', () => expectPar(DateTime(2026, 10, 1), [5, 6]));
    test('Fri 2 Oct 7-8', () => expectPar(DateTime(2026, 10, 2), [7, 8]));
    test('Sat 3 Oct 9-0', () => expectPar(DateTime(2026, 10, 3), [9, 0]));
    test('Sun 4 Oct none', () => expectPar(DateTime(2026, 10, 4), null));
    test('Mon 5 Oct 1-2', () => expectPar(DateTime(2026, 10, 5), [1, 2]));
    test('Tue 6 Oct 3-4', () => expectPar(DateTime(2026, 10, 6), [3, 4]));
    test('Sat 10 Oct 1-2', () => expectPar(DateTime(2026, 10, 10), [1, 2]));
    test('Mon 12 Oct festivo none', () {
      expectPar(DateTime(2026, 10, 12), null);
    });
    test('Tue 13 Oct 5-6 (the festivo still advanced the rotation)', () {
      expectPar(DateTime(2026, 10, 13), [5, 6]);
    });
    test('Sat 31 Oct 7-8', () => expectPar(DateTime(2026, 10, 31), [7, 8]));
    test('Wed 1 Jul 2026 7-8 (before the anchor)', () {
      expectPar(DateTime(2026, 7, 1), [7, 8]);
    });
    test('Thu 2 Jul 2026 9-0 (before the anchor)', () {
      expectPar(DateTime(2026, 7, 2), [9, 0]);
    });
    test('the restriction carries the hours of the taxi rule', () {
      expect(
        ask(Vehiculo.taxi, 5, DateTime(2026, 10, 1)),
        const PicoYPlacaRestringido(desde: '05:30', hasta: '21:00'),
      );
    });
  });

  group('never says "puedes circular" when unsure', () {
    test('motos are exempt', () {
      for (var d = 0; d <= 9; d++) {
        expect(
          ask(Vehiculo.moto, d, DateTime(2026, 10, 1)),
          const PicoYPlacaLibre(exento: true),
        );
      }
      expect(
        ask(Vehiculo.moto, null, DateTime(2026, 10, 1)),
        const PicoYPlacaLibre(exento: true),
      );
    });
    test('a date before vigenteDesde is not checked', () {
      expect(
        ask(Vehiculo.particular, 1, DateTime(2025, 12, 21)),
        const PicoYPlacaNoSePudo(),
      );
      expect(
        ask(Vehiculo.taxi, 1, DateTime(2025, 12, 21)),
        const PicoYPlacaNoSePudo(),
      );
      expect(
        restringido(Vehiculo.particular, 1, DateTime(2025, 12, 22)),
        isTrue,
      );
      expect(libre(Vehiculo.particular, 6, DateTime(2025, 12, 22)), isTrue);
    });
    test('an unknown scheme is not checked', () {
      final odd = calcularPicoYPlaca(
        parseReglas(
          reglasJson(
            reglas: [
              particularJson(esquema: {'tipo': 'por-color'}),
            ],
          ),
        ),
        Vehiculo.particular,
        1,
        DateTime(2026, 10, 1),
      );
      expect(odd, const PicoYPlacaNoSePudo());
    });
    test('a scheme with an unknown holiday policy is not checked', () {
      final odd = calcularPicoYPlaca(
        parseReglas(
          reglasJson(
            reglas: [
              particularJson(
                esquema: {
                  'tipo': 'par-impar',
                  'festivos': 'otra-cosa',
                  'restringidosDiaPar': [1],
                  'restringidosDiaImpar': [2],
                },
              ),
            ],
          ),
        ),
        Vehiculo.particular,
        1,
        DateTime(2026, 10, 1),
      );
      expect(odd, const PicoYPlacaNoSePudo());
    });
    test('missing rules, missing vehicle or missing digit are not checked', () {
      expect(
        calcularPicoYPlaca(null, Vehiculo.particular, 1, DateTime(2026, 10, 1)),
        const PicoYPlacaNoSePudo(),
      );
      final soloTaxi = parseReglas(reglasJson(reglas: [taxiJson()]));
      expect(
        calcularPicoYPlaca(
          soloTaxi,
          Vehiculo.particular,
          1,
          DateTime(2026, 10, 1),
        ),
        const PicoYPlacaNoSePudo(),
      );
      expect(
        ask(Vehiculo.particular, null, DateTime(2026, 10, 1)),
        const PicoYPlacaNoSePudo(),
      );
    });
    test('a body that is not the rules throws a FormatException', () {
      expect(() => parseReglas({'reglas': 'x'}), throwsFormatException);
      expect(() => parseReglas(null), throwsFormatException);
    });
  });

  group('reading the rules', () {
    test('keeps the date, the decree and its link', () {
      final regla = reglas.para(Vehiculo.particular)!;
      expect(regla.vigenteDesde, DateTime.utc(2025, 12, 22));
      expect(
        regla.fuenteNombre,
        'Decreto Distrital 652 de 2025, artículos 226, 227 y 230',
      );
      expect(regla.fuenteUrl, decretoUrl);
    });
    test('writes the date in Spanish', () {
      expect(fechaLarga(DateTime.utc(2025, 12, 22)), '22 de diciembre de 2025');
      expect(fechaLarga(DateTime.utc(2026, 1, 1)), '1 de enero de 2026');
    });
    test('writes the hours the way people say them', () {
      expect(horaCorta('06:00'), '6:00 a. m.');
      expect(horaCorta('05:30'), '5:30 a. m.');
      expect(horaCorta('21:00'), '9:00 p. m.');
      expect(horaCorta('12:00'), '12:00 p. m.');
      expect(horaCorta('00:15'), '12:15 a. m.');
    });
    test('today in Bogotá is the UTC time minus five hours', () {
      expect(
        fechaEnBogota(DateTime.utc(2026, 12, 1, 4, 59)),
        DateTime.utc(2026, 11, 30),
      );
      expect(
        fechaEnBogota(DateTime.utc(2026, 12, 1, 5, 0)),
        DateTime.utc(2026, 12, 1),
      );
    });
  });

  group('other towns: the shapes', () {
    final cucuta = parseReglas(ciudadJson());

    PicoYPlacaResultado preguntar(
      ReglasPicoYPlaca r,
      int? digito,
      DateTime fecha, {
      Vehiculo v = Vehiculo.particular,
      int? primerDigito,
    }) => calcularPicoYPlaca(r, v, digito, fecha, primerDigito: primerDigito);

    const tresFranjas = PicoYPlacaRestringido(
      desde: '07:00',
      hasta: '08:30',
      otrasFranjas: [
        Franja(desde: '11:30', hasta: '14:30'),
        Franja(desde: '17:30', hasta: '19:30'),
      ],
    );

    test('reads the city, the towns it covers and the end date', () {
      final r = parseReglas(
        ciudadJson(
          ciudad: 'Medellín',
          municipio: '05001',
          municipios: ['05001', '05088'],
        ),
      );
      expect(r.ciudad, 'Medellín');
      expect(r.municipios, ['05001', '05088']);
      final regla = r.para(Vehiculo.particular)!;
      expect(regla.vigenteHasta, DateTime.utc(2026, 12, 31));
      expect(regla.franjas, const [
        Franja(desde: '07:00', hasta: '08:30'),
        Franja(desde: '11:30', hasta: '14:30'),
        Franja(desde: '17:30', hasta: '19:30'),
      ]);
      expect(
        regla.esquema,
        const EsquemaDiaFijo(
          digito: DigitoPlaca.ultimo,
          porDia: {
            1: [1, 2],
            2: [3, 4],
            3: [5, 6],
            4: [7, 8],
            5: [9, 0],
          },
        ),
      );
    });

    test('Bogotá keeps one window from desde and hasta, and no end date', () {
      final regla = reglas.para(Vehiculo.particular)!;
      expect(regla.franjas, const [Franja(desde: '06:00', hasta: '21:00')]);
      expect(regla.vigenteHasta, isNull);
      expect(reglas.ciudad, 'Bogotá');
    });

    test('dia-fijo restricts the digits of the weekday only', () {
      for (var d = 0; d <= 9; d++) {
        final r = preguntar(cucuta, d, DateTime(2026, 10, 1));
        expect(
          r,
          d == 7 || d == 8 ? tresFranjas : const PicoYPlacaLibre(),
          reason: 'Thu 1 Oct digit $d',
        );
      }
      expect(preguntar(cucuta, 1, DateTime(2026, 10, 5)), tresFranjas);
      expect(preguntar(cucuta, 9, DateTime(2026, 10, 2)), tresFranjas);
    });

    test('dia-fijo: a weekday missing from porDia is free', () {
      expect(
        preguntar(cucuta, 7, DateTime(2026, 10, 3)),
        const PicoYPlacaLibre(),
      );
      expect(
        preguntar(cucuta, 1, DateTime(2026, 10, 4)),
        const PicoYPlacaLibre(),
      );
    });

    test('dia-fijo: a festivo is free', () {
      expect(
        preguntar(cucuta, 1, DateTime(2026, 10, 12)),
        const PicoYPlacaLibre(),
      );
    });

    test('dia-fijo does not need horario.dias', () {
      final sinDias = parseReglas(
        ciudadJson(reglas: [diaFijoJson(conDias: false)]),
      );
      expect(preguntar(sinDias, 7, DateTime(2026, 10, 1)), tresFranjas);
    });

    test('digito primero uses the first number, never the last', () {
      final medellin = parseReglas(
        ciudadJson(
          reglas: [diaFijoJson(vehiculo: 'moto', digito: 'primero')],
        ),
      );
      final moto = medellin.para(Vehiculo.moto)!;
      expect(digitoQuePide(moto, Vehiculo.moto), DigitoPlaca.primero);
      expect(
        preguntar(medellin, 7, DateTime(2026, 10, 1), v: Vehiculo.moto),
        const PicoYPlacaNoSePudo(),
      );
      expect(
        preguntar(
          medellin,
          1,
          DateTime(2026, 10, 1),
          v: Vehiculo.moto,
          primerDigito: 7,
        ),
        tresFranjas,
      );
      expect(
        preguntar(
          medellin,
          7,
          DateTime(2026, 10, 1),
          v: Vehiculo.moto,
          primerDigito: 1,
        ),
        const PicoYPlacaLibre(),
      );
    });

    test('which digit each rule asks for', () {
      expect(
        digitoQuePide(reglas.para(Vehiculo.particular), Vehiculo.particular),
        DigitoPlaca.ultimo,
      );
      expect(
        digitoQuePide(reglas.para(Vehiculo.taxi), Vehiculo.taxi),
        DigitoPlaca.ultimo,
      );
      expect(digitoQuePide(reglas.para(Vehiculo.moto), Vehiculo.moto), isNull);
      expect(
        digitoQuePide(cucuta.para(Vehiculo.particular), Vehiculo.particular),
        DigitoPlaca.ultimo,
      );
      expect(digitoQuePide(null, Vehiculo.particular), DigitoPlaca.ultimo);
      expect(digitoQuePide(null, Vehiculo.moto), isNull);
    });

    test('a single window keeps the Bogotá result', () {
      final una = parseReglas(
        ciudadJson(
          reglas: [
            diaFijoJson(
              franjas: [
                {'desde': '06:00', 'hasta': '20:00'},
              ],
            ),
          ],
        ),
      );
      expect(
        preguntar(una, 7, DateTime(2026, 10, 1)),
        const PicoYPlacaRestringido(desde: '06:00', hasta: '20:00'),
      );
    });

    test('the last day of vigenteHasta still answers', () {
      expect(preguntar(cucuta, 7, DateTime(2026, 12, 31)), tresFranjas);
    });

    test(
      'after vigenteHasta the rule has ended: never free nor restricted',
      () {
        for (var d = 0; d <= 9; d++) {
          expect(
            preguntar(cucuta, d, DateTime(2027, 1, 1)),
            PicoYPlacaVencida(DateTime.utc(2026, 12, 31)),
          );
        }
        expect(
          preguntar(cucuta, null, DateTime(2027, 1, 4)),
          PicoYPlacaVencida(DateTime.utc(2026, 12, 31)),
        );
      },
    );

    test('an exempt rule that has ended is not free', () {
      final r = parseReglas(
        ciudadJson(
          reglas: [
            {
              'vehiculo': 'moto',
              'vigenteDesde': '2026-07-01',
              'vigenteHasta': '2026-12-31',
              'esquema': {'tipo': 'exento'},
            },
          ],
        ),
      );
      expect(
        preguntar(r, null, DateTime(2026, 12, 31), v: Vehiculo.moto),
        const PicoYPlacaLibre(exento: true),
      );
      expect(
        preguntar(r, null, DateTime(2027, 1, 1), v: Vehiculo.moto),
        PicoYPlacaVencida(DateTime.utc(2026, 12, 31)),
      );
    });

    test('shapes it cannot read are unknown, never free', () {
      for (final regla in [
        diaFijoJson(vigenteHasta: '31/12/2026'),
        diaFijoJson(vigenteHasta: 20261231),
        diaFijoJson(digito: 'medio'),
        diaFijoJson(
          porDia: {
            '8': [1],
          },
        ),
        diaFijoJson(
          porDia: {
            'lunes': [1],
          },
        ),
        diaFijoJson(
          porDia: {
            '1': [10],
          },
        ),
        diaFijoJson(porDia: {'1': 'uno'}),
        diaFijoJson(porDia: [1, 2]),
        diaFijoJson(franjas: <Object?>[]),
        diaFijoJson(franjas: 'todo el día'),
        diaFijoJson(
          franjas: [
            {'desde': '7:00', 'hasta': '08:30'},
          ],
        ),
        diaFijoJson(
          franjas: [
            {'desde': '09:00', 'hasta': '08:30'},
          ],
        ),
      ]) {
        final r = parseReglas(ciudadJson(reglas: [regla]));
        for (final fecha in [DateTime(2026, 10, 1), DateTime(2026, 10, 3)]) {
          expect(
            preguntar(r, 7, fecha, primerDigito: 7),
            const PicoYPlacaNoSePudo(),
            reason: '$regla on $fecha',
          );
        }
      }
      final sinDigito = diaFijoJson();
      (sinDigito['esquema']! as Map).remove('digito');
      expect(
        parseReglas(
          ciudadJson(reglas: [sinDigito]),
        ).para(Vehiculo.particular)!.esquema,
        const EsquemaDesconocido(),
      );
      final otroFestivo = diaFijoJson();
      (otroFestivo['esquema']! as Map)['festivos'] = 'con-medida';
      expect(
        parseReglas(
          ciudadJson(reglas: [otroFestivo]),
        ).para(Vehiculo.particular)!.esquema,
        const EsquemaDesconocido(),
      );
    });
  });

  group('the mirador contract answers (C5a)', () {
    test('the ?municipio= fixture reads every new shape', () {
      final r = parseReglas(jsonDecode(contratoMunicipio));
      expect(r.ciudad, 'Ciudad de prueba');
      expect(r.municipio, '00001');
      expect(r.municipios, ['00001', '00002']);
      final carro = r.para(Vehiculo.particular)!;
      expect(carro.franjas, hasLength(3));
      expect(carro.vigenteHasta, DateTime.utc(2026, 12, 31));
      expect(digitoQuePide(carro, Vehiculo.particular), DigitoPlaca.ultimo);
      final moto = r.para(Vehiculo.moto)!;
      expect(moto.franjas, const [Franja(desde: '05:00', hasta: '20:00')]);
      expect(digitoQuePide(moto, Vehiculo.moto), DigitoPlaca.primero);
      expect(
        calcularPicoYPlaca(r, Vehiculo.particular, 7, DateTime(2026, 10, 1)),
        isA<PicoYPlacaRestringido>(),
      );
      expect(
        calcularPicoYPlaca(
          r,
          Vehiculo.moto,
          1,
          DateTime(2026, 10, 1),
          primerDigito: 6,
        ),
        const PicoYPlacaRestringido(desde: '05:00', hasta: '20:00'),
      );
      expect(
        calcularPicoYPlaca(
          r,
          Vehiculo.moto,
          6,
          DateTime(2026, 10, 1),
          primerDigito: 1,
        ),
        const PicoYPlacaLibre(),
      );
      expect(
        calcularPicoYPlaca(r, Vehiculo.particular, 7, DateTime(2027, 1, 1)),
        PicoYPlacaVencida(DateTime.utc(2026, 12, 31)),
      );
    });

    test('the Bogotá fixture answers as the Bogotá card always did', () {
      final r = parseReglas(jsonDecode(contratoBogota));
      expect(r.ciudad, 'Bogotá');
      expect(
        calcularPicoYPlaca(r, Vehiculo.particular, 6, DateTime(2026, 10, 1)),
        const PicoYPlacaRestringido(desde: '06:00', hasta: '21:00'),
      );
      expect(
        calcularPicoYPlaca(r, Vehiculo.moto, null, DateTime(2026, 10, 1)),
        const PicoYPlacaLibre(exento: true),
      );
    });

    test('the Cúcuta set has no end date and no taxi rule', () {
      final r = parseReglas(cucutaProduccion);
      expect(r.para(Vehiculo.particular)!.vigenteHasta, isNull);
      expect(r.para(Vehiculo.taxi), isNull);
      expect(
        calcularPicoYPlaca(r, Vehiculo.taxi, 1, DateTime(2026, 10, 1)),
        const PicoYPlacaNoSePudo(),
      );
      expect(
        calcularPicoYPlaca(r, Vehiculo.moto, 7, DateTime(2026, 10, 1)),
        isA<PicoYPlacaRestringido>(),
      );
    });
  });
}
