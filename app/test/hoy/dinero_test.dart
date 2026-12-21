import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mirador/src/hoy/dinero.dart';
import 'package:mirador/src/hoy/hoy_apis.dart';
import 'package:mirador/src/hoy/hoy_copy.dart';
import 'package:mirador/src/hoy/hoy_http.dart';

import 'dinero_fixtures.dart';

void main() {
  group('parseDinero', () {
    test('reads the example body', () async {
      final dinero = await parseDinero(dineroBytes(dineroJson()));
      expect(dinero.revisado, DateTime.utc(2026, 12, 10, 14));
      final trm = dinero.trm!;
      expect(trm.valor, 3486.37);
      expect(trm.fecha, DateTime.utc(2026, 12, 10));
      expect(
        trm.fuente.nombre,
        'Superintendencia Financiera de Colombia - TRM',
      );
      expect(trm.fuente.url, 'https://www.datos.gov.co/d/32sa-8pi3');
      final tasas = dinero.tasas!;
      expect(tasas.resolucion, '1908');
      expect(tasas.vigenciaDesde, DateTime.utc(2026, 12, 1));
      expect(tasas.vigenciaHasta, DateTime.utc(2026, 12, 31));
      expect(
        tasas.fuente.nombre,
        'Superintendencia Financiera de Colombia - Interés bancario corriente',
      );
      expect(tasas.consumo!.usura, 29.27);
      expect(tasas.consumo!.interesBancarioCorriente, 19.51);
      expect(tasas.otras.single.modalidad, 'CONSUMO BAJO MONTO');
      expect(tasas.otras.single.usura, 73.19);
    });

    test('a null trm or tasas is read as missing, not as an error', () async {
      final sinTrm = await parseDinero(dineroBytes(dineroJson(sinTrm: true)));
      expect(sinTrm.trm, isNull);
      expect(sinTrm.tasas, isNotNull);
      final sinTasas = await parseDinero(
        dineroBytes(dineroJson(sinTasas: true)),
      );
      expect(sinTasas.trm, isNotNull);
      expect(sinTasas.tasas, isNull);
    });

    test('a TRM without a usable vigenteHasta covers only its own day', () {
      for (final hasta in [null, '2026-12-01']) {
        final json = dineroJson();
        (json['trm']! as Map)['vigenteHasta'] = hasta;
        final trm = parseDineroJson(json).trm!;
        expect(trm.vigenteHasta, trm.fecha);
      }
    });

    test('tasas without CONSUMO Y ORDINARIO has no consumo', () {
      final json = dineroJson();
      ((json['tasas']! as Map)['modalidades']! as List).removeAt(0);
      final tasas = parseDineroJson(json).tasas!;
      expect(tasas.consumo, isNull);
      expect(tasas.otras.single.modalidad, 'CONSUMO BAJO MONTO');
    });

    test('a modalidad it cannot read is skipped', () {
      final json = dineroJson();
      ((json['tasas']! as Map)['modalidades']! as List).add({
        'modalidad': 'MICROCRÉDITO',
        'usura': 'mucho',
      });
      expect(parseDineroJson(json).tasas!.modalidades, hasLength(2));
    });

    for (final (nombre, cuerpo) in <(String, Object?)>[
      ('not an object', []),
      ('no revisado', {'trm': null, 'tasas': null}),
      (
        'a trm with no valor',
        dineroJson()
          ..['trm'] = {
            'fecha': '2026-12-10',
            'fuente': {'nombre': 'x'},
          },
      ),
      (
        'a trm with a bad fecha',
        dineroJson()
          ..['trm'] = {
            'valor': 3486.37,
            'fecha': '10/12/2026',
            'fuente': {'nombre': 'x'},
          },
      ),
      ('tasas that is a string', dineroJson()..['tasas'] = 'no'),
      ('no trm field', dineroJson()..remove('trm')),
    ]) {
      test('a malformed body throws: $nombre', () {
        expect(
          () => parseDinero(dineroBytes(cuerpo)),
          throwsA(isA<FormatException>()),
        );
      });
    }

    test('text that is not JSON throws', () {
      expect(
        () => parseDinero(utf8.encode('no es json')),
        throwsA(isA<FormatException>()),
      );
    });
  });

  group('formatting', () {
    test('pesos keep the cents with a decimal comma', () {
      expect(pesosConCentavos(3486.37), r'$3.486,37');
      expect(pesosConCentavos(3486.3), r'$3.486,30');
      expect(pesosConCentavos(4000), r'$4.000,00');
    });

    test('percent uses a decimal comma', () {
      expect(porcentaje(29.27), '29,27 %');
      expect(porcentaje(19.5), '19,50 %');
    });

    test('spoken pesos say the cents', () {
      expect(pesosHablados(3486.37), '3.486 pesos con 37 centavos');
      expect(pesosHablados(4000), '4.000 pesos');
    });
  });

  group('HttpDineroApi', () {
    late List<http.Request> requests;

    test('asks /v1/dinero with the etag and nothing else', () async {
      requests = [];
      final client = MockClient((request) async {
        requests.add(request);
        return http.Response(
          jsonEncode(dineroJson()),
          200,
          headers: {'etag': '"d1"'},
        );
      });
      final response = await HttpDineroApi(client: client).fetch(etag: '"d0"');
      expect(response, isA<HoyFileDownloaded>());
      expect((response as HoyFileDownloaded).etag, '"d1"');
      expect(
        requests.single.url.toString(),
        'https://api-mirador.cerkya.com/v1/dinero',
      );
      expect(requests.single.method, 'GET');
      expect(requests.single.headers['If-None-Match'], '"d0"');
    });

    test('a 503 fuente_no_disponible is a server error', () {
      final client = MockClient(
        (_) async =>
            http.Response(jsonEncode({'error': 'fuente_no_disponible'}), 503),
      );
      expect(
        HttpDineroApi(client: client).fetch(),
        throwsA(isA<HoyServerError>()),
      );
    });
  });
}
