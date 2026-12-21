import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mirador/src/rutas/rutas_api.dart';
import 'package:mirador/src/rutas/rutas_models.dart';

import 'rutas_json.dart';

void main() {
  late List<http.Request> requests;

  HttpRutasApi api(
    Future<http.Response> Function(http.Request request) answer, {
    Duration timeout = const Duration(seconds: 12),
  }) {
    requests = [];
    return HttpRutasApi(
      client: MockClient((request) {
        requests.add(request);
        return answer(request);
      }),
      timeout: timeout,
    );
  }

  http.Response json(int status, Object body) => http.Response.bytes(
    utf8.encode(jsonEncode(body)),
    status,
    headers: {'content-type': 'application/json; charset=utf-8'},
  );

  group('what leaves the phone', () {
    test('the whole URL carries only desde and hasta', () async {
      final client = api((_) async => json(200, rutasBody()));
      await client.plan('troncal-07009', 'zonal-001A00');
      expect(requests, hasLength(1));
      expect(
        requests.single.url.toString(),
        'https://api-mirador.cerkya.com/v1/rutas'
        '?desde=troncal-07009&hasta=zonal-001A00',
      );
      expect(requests.single.method, 'GET');
      expect(requests.single.body, isEmpty);
    });

    test('the phone waits 12 seconds by default', () {
      expect(HttpRutasApi().timeout, const Duration(seconds: 12));
    });
  });

  group('answers map to states', () {
    test('200 with options parses every leg', () async {
      final answer = await api(
        (_) async => json(200, rutasBody()),
      ).plan('troncal-07009', 'troncal-02000');
      expect(answer.motivo, isNull);
      final opcion = answer.opciones.first;
      expect(opcion.sale, DateTime.utc(2026, 12, 10, 21, 5));
      expect(opcion.llega, DateTime.utc(2026, 12, 10, 21, 47));
      expect(opcion.transbordos, 1);
      expect(opcion.caminata, 7);
      final walk = opcion.tramos.first as TramoCaminar;
      expect(walk.minutos, 4);
      expect(walk.metros, 300);
      expect(walk.hasta.id, 'troncal-07009');
      expect(walk.hasta.nombre, 'Calle 72');
      final bus = opcion.tramos[1] as TramoBus;
      expect(bus.ruta, 'B13');
      expect(bus.servicio, Servicio.troncal);
      expect(bus.hacia, 'Portal Norte');
      expect(bus.sube.hora, DateTime.utc(2026, 12, 10, 21, 9));
      expect(bus.baja.nombre, 'Calle 127');
      expect(bus.paradas, 6);
      final zonal = opcion.tramos[3] as TramoBus;
      expect(zonal.servicio, Servicio.zonal);
      expect(zonal.baja.id, isNull);
    });

    test('an option with an unknown servicio keeps it empty', () async {
      final answer = await api(
        (_) async => json(200, rutasBody(servicio: 'cable')),
      ).plan('a', 'b');
      expect((answer.opciones.first.tramos[1] as TramoBus).servicio, isNull);
    });

    test('a bus with no hacia and empty names still reads', () async {
      final body = rutasBody();
      final tramo =
          ((body['opciones']! as List).first as Map)['tramos'] as List;
      final bus = tramo[1] as Map<String, Object?>;
      bus
        ..remove('hacia')
        ..['ruta'] = ''
        ..['baja'] = {'nombre': '', 'hora': '2026-12-10T21:23:00.000Z'};
      final answer = await api((_) async => json(200, body)).plan('a', 'b');
      final leido = answer.opciones.first.tramos[1] as TramoBus;
      expect(leido.hacia, isNull);
      expect(leido.ruta, isEmpty);
      expect(leido.baja.nombre, paradaSinNombre);
    });

    for (final (motivo, esperado) in [
      ('sin_ruta', RutasMotivo.sinRuta),
      ('sin_servicio', RutasMotivo.sinServicio),
      ('a_pie', RutasMotivo.aPie),
      ('fuera_de_cobertura', RutasMotivo.fueraDeCobertura),
    ]) {
      test('empty options with motivo $motivo', () async {
        final answer = await api(
          (_) async => json(200, {
            'fuente': 'horario',
            'generado': '2026-12-10T21:00:00.000Z',
            'opciones': <Object>[],
            'motivo': motivo,
          }),
        ).plan('a', 'b');
        expect(answer.opciones, isEmpty);
        expect(answer.motivo, esperado);
      });
    }

    test('empty options with no known motivo is a bad body', () async {
      final client = api(
        (_) async => json(200, {'fuente': 'horario', 'opciones': <Object>[]}),
      );
      await expectLater(client.plan('a', 'b'), throwsA(isA<RutasFallo>()));
    });

    test('404 paradero_no_encontrado is out of coverage', () async {
      final client = api(
        (_) async => json(404, {'error': 'paradero_no_encontrado'}),
      );
      await expectLater(
        client.plan('a', 'b'),
        throwsA(isA<RutasParaderoNoEncontrado>()),
      );
    });

    for (final (status, body) in [
      (404, {'error': 'otra_cosa'}),
      (400, {'error': 'paraderos_invalidos'}),
      (429, {'error': 'limite_excedido'}),
      (503, {'error': 'rutas_unavailable'}),
      (500, {'error': 'x'}),
    ]) {
      test('$status ${body['error']} is the error state', () async {
        final client = api((_) async => json(status, body));
        await expectLater(client.plan('a', 'b'), throwsA(isA<RutasFallo>()));
      });
    }

    test('a 200 that is not the answer is the error state', () async {
      final client = api((_) async => http.Response('<html>', 200));
      await expectLater(client.plan('a', 'b'), throwsA(isA<RutasFallo>()));
    });

    test('no connection is offline', () async {
      final client = api((_) async => throw const SocketException('down'));
      await expectLater(client.plan('a', 'b'), throwsA(isA<RutasOffline>()));
    });

    test('a client error is offline', () async {
      final client = api((_) async => throw http.ClientException('x'));
      await expectLater(client.plan('a', 'b'), throwsA(isA<RutasOffline>()));
    });

    test('a timeout is offline', () async {
      final client = api(
        (_) => Completer<http.Response>().future,
        timeout: const Duration(milliseconds: 10),
      );
      await expectLater(client.plan('a', 'b'), throwsA(isA<RutasOffline>()));
    });
  });
}
