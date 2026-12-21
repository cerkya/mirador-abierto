import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mirador/src/clinicas/clinica.dart';
import 'package:mirador/src/clinicas/clinicas_api.dart';

import 'fakes.dart';

HttpClinicasApi api(MockClientHandler handler) =>
    HttpClinicasApi(client: MockClient(handler), baseUrl: 'https://api.test');

http.Response respuesta(Object body, [int status = 200]) =>
    http.Response.bytes(utf8.encode(jsonEncode(body)), status);

void main() {
  test('searches a name or NIT with an optional town', () async {
    final pedidos = <Uri>[];
    final cliente = api((req) async {
      pedidos.add(req.url);
      return respuesta({
        'fechaCorte': '2026-03-12',
        'urlReps': urlReps,
        'resultados': [
          {...sanRafael.toJson(), 'habilitada': true, 'servicios': null},
          anaRuiz.toJson(),
          {'id': 'x'},
        ],
      });
    });
    expect(
      await cliente.buscar('san rafael', municipio: 'Leticia'),
      busqueda([sanRafael, anaRuiz]),
    );
    await cliente.buscar('838000096');
    expect(pedidos[0].path, '/v1/clinicas');
    expect(pedidos[0].queryParameters, {
      'q': 'san rafael',
      'municipio': 'Leticia',
    });
    expect(pedidos[1].queryParameters, {'q': '838000096'});
  });

  test(
    'reads the phone and the pin the API sends for a company site',
    () async {
      final cliente = api(
        (_) async => respuesta({
          'fechaCorte': '2026-03-12',
          'urlReps': urlReps,
          'resultados': [
            {
              'id': '110010000101',
              'prestador': 'CLINICA DEL COUNTRY',
              'telefono': '6016911477',
              'latitud': 4.6686,
              'longitud': -74.0565,
            },
          ],
        }),
      );
      final clinica = (await cliente.buscar('country')).resultados.single;
      expect(clinica.telefono, '6016911477');
      expect(clinica.latitud, 4.6686);
      expect(clinica.longitud, -74.0565);
      expect(clinica.tieneUbicacion, isTrue);
    },
  );

  test('a site without phone or pin, or with half a pin, has neither', () {
    const base = {'id': '110010000102', 'prestador': 'CENTRO NORTE'};
    final sin = Clinica.tryFromJson(base)!;
    expect((sin.telefono, sin.latitud, sin.longitud), (null, null, null));
    for (final mitad in [
      {'latitud': 4.6},
      {'longitud': -74.0},
      {'latitud': 91.0, 'longitud': -74.0},
    ]) {
      final c = Clinica.tryFromJson({...base, ...mitad})!;
      expect((c.latitud, c.longitud, c.tieneUbicacion), (null, null, false));
    }
  });

  test('tells offline apart from a server error', () async {
    await expectLater(
      api((_) async => throw const SocketException('no')).buscar('hospital'),
      throwsA(isA<ClinicasOffline>()),
    );
    await expectLater(
      api(
        (_) async => respuesta({'error': 'clinicas_unavailable'}, 503),
      ).buscar('hospital'),
      throwsA(isA<ClinicasServerError>()),
    );
    await expectLater(
      api((_) async => http.Response('<html>', 200)).buscar('hospital'),
      throwsA(isA<ClinicasServerError>()),
    );
    await expectLater(
      api((_) async => respuesta({'resultados': 'x'})).buscar('hospital'),
      throwsA(isA<ClinicasServerError>()),
    );
  });
}
