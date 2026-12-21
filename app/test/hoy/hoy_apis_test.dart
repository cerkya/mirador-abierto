import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mirador/src/hoy/hoy_apis.dart';
import 'package:mirador/src/hoy/hoy_http.dart';
import 'package:mirador/src/hoy/pico_y_placa.dart';

import 'aire_test.dart' show estacionJson;
import 'hoy_fixtures.dart';
import 'pico_contrato_fixtures.dart';

void main() {
  late List<http.Request> requests;
  late http.Response Function(http.Request) answer;

  http.Client client() => MockClient((request) async {
    requests.add(request);
    return answer(request);
  });

  http.Response json(Object? body, [int status = 200]) => http.Response(
    jsonEncode(body),
    status,
    headers: {'content-type': 'application/json; charset=utf-8'},
  );

  setUp(() {
    requests = [];
    answer = (_) => json({});
  });

  group('aire', () {
    test('reads the stations and sends no parameter at all', () async {
      answer = (_) => json({
        'estaciones': [estacionJson()],
      });
      final estaciones = await HttpAireApi(client: client()).estaciones();
      expect(estaciones.single.nombre, 'Kennedy');
      expect(requests.single.method, 'GET');
      expect(
        requests.single.url.toString(),
        'https://api-mirador.cerkya.com/v1/aire',
      );
      expect(requests.single.url.hasQuery, isFalse);
      expect(requests.single.headers.keys, isNot(contains('authorization')));
    });

    test('a 503 is a server error', () async {
      answer = (_) => json({'error': 'aire_unavailable'}, 503);
      expect(
        HttpAireApi(client: client()).estaciones(),
        throwsA(isA<HoyServerError>()),
      );
    });

    test('a malformed body is a server error', () async {
      answer = (_) => http.Response('no es json', 200);
      expect(
        HttpAireApi(client: client()).estaciones(),
        throwsA(isA<HoyServerError>()),
      );
      answer = (_) => json({'estaciones': 'x'});
      expect(
        HttpAireApi(client: client()).estaciones(),
        throwsA(isA<HoyServerError>()),
      );
    });

    test('an answer with no usable station is a server error', () async {
      answer = (_) => json({'estaciones': <Object?>[]});
      expect(
        HttpAireApi(client: client()).estaciones(),
        throwsA(isA<HoyServerError>()),
      );
    });

    test('a failed connection is offline', () async {
      final api = HttpAireApi(
        client: MockClient((_) async => throw http.ClientException('sin red')),
      );
      expect(api.estaciones(), throwsA(isA<HoyOffline>()));
    });
  });

  group('wifi', () {
    test('asks for the plain path and sends If-None-Match', () async {
      answer = (_) => http.Response('{}', 200, headers: {'etag': '"w1"'});
      final response = await HttpWifiApi(client: client()).fetch(etag: '"w0"');
      expect(response, isA<HoyFileDownloaded>());
      expect((response as HoyFileDownloaded).etag, '"w1"');
      expect(
        requests.single.url.toString(),
        'https://api-mirador.cerkya.com/v1/wifi',
      );
      expect(requests.single.headers['If-None-Match'], '"w0"');
    });

    test('sends no If-None-Match the first time', () async {
      await HttpWifiApi(client: client()).fetch();
      expect(requests.single.headers.keys, isNot(contains('If-None-Match')));
      expect(requests.single.url.hasQuery, isFalse);
    });

    test('304 is not modified and 503 is a server error', () async {
      answer = (_) => http.Response('', 304);
      expect(
        await HttpWifiApi(client: client()).fetch(etag: '"w1"'),
        isA<HoyFileNotModified>(),
      );
      answer = (_) => json({'error': 'wifi_unavailable'}, 503);
      expect(
        HttpWifiApi(client: client()).fetch(),
        throwsA(isA<HoyServerError>()),
      );
    });
  });

  group('lugares', () {
    test('the first request is a bare GET of /v1/lugares', () async {
      answer = (_) => http.Response('{}', 200, headers: {'etag': 'W/"l1"'});

      final response = await HttpLugaresApi(client: client()).fetch();

      expect((response as HoyFileDownloaded).etag, 'W/"l1"');
      final request = requests.single;
      expect(request.method, 'GET');
      expect(request.url.toString(), '$miradorApiBase/v1/lugares');
      expect(request.bodyBytes, isEmpty);
      expect(request.headers, isEmpty);
    });

    test('a later request adds only If-None-Match', () async {
      answer = (_) => http.Response('', 304);

      final response = await HttpLugaresApi(
        client: client(),
      ).fetch(etag: 'W/"l1"');

      expect(response, isA<HoyFileNotModified>());
      final request = requests.single;
      expect(request.method, 'GET');
      expect(request.url.toString(), '$miradorApiBase/v1/lugares');
      expect(request.bodyBytes, isEmpty);
      expect(request.headers, {'If-None-Match': 'W/"l1"'});
    });

    test('the 503 before the first import is a server error', () {
      answer = (_) => json({'error': 'lugares_unavailable'}, 503);

      expect(
        HttpLugaresApi(client: client()).fetch(),
        throwsA(isA<HoyServerError>()),
      );
    });
  });

  group('pico y placa', () {
    test('reads the rules and keeps their text', () async {
      answer = (_) => json(reglasJson());
      final bajadas = await HttpPicoYPlacaApi(client: client()).reglas();
      expect(bajadas.reglas.para(Vehiculo.taxi), isNotNull);
      expect(jsonDecode(bajadas.texto), reglasJson());
      expect(
        requests.single.url.toString(),
        'https://api-mirador.cerkya.com/v1/pico-y-placa',
      );
      expect(requests.single.url.hasQuery, isFalse);
    });

    test('a 503 or a malformed body is a server error', () async {
      answer = (_) => json({'error': 'pico_unavailable'}, 503);
      expect(
        HttpPicoYPlacaApi(client: client()).reglas(),
        throwsA(isA<HoyServerError>()),
      );
      answer = (_) => json({'reglas': 'x'});
      expect(
        HttpPicoYPlacaApi(client: client()).reglas(),
        throwsA(isA<HoyServerError>()),
      );
    });

    test('Bogotá, by default or by code, asks the plain path', () async {
      answer = (_) => json(reglasJson());
      await HttpPicoYPlacaApi(client: client()).reglas();
      await HttpPicoYPlacaApi(client: client()).reglas(municipio: '11001');
      for (final r in requests) {
        expect(
          r.url.toString(),
          'https://api-mirador.cerkya.com/v1/pico-y-placa',
        );
      }
    });

    test('another town asks ?municipio= and keeps the text', () async {
      answer = (_) => json(ciudadJson());
      final bajadas = await HttpPicoYPlacaApi(
        client: client(),
      ).reglas(municipio: '54001');
      expect(
        requests.single.url.toString(),
        'https://api-mirador.cerkya.com/v1/pico-y-placa?municipio=54001',
      );
      expect(bajadas.reglas.ciudad, 'Cúcuta');
      expect(jsonDecode(bajadas.texto), ciudadJson());
    });

    test('the contract answer for a covered town is accepted', () async {
      answer = (_) => http.Response.bytes(
        utf8.encode(contratoMunicipio),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
      final bajadas = await HttpPicoYPlacaApi(
        client: client(),
      ).reglas(municipio: '00002');
      expect(bajadas.reglas.ciudad, 'Ciudad de prueba');
      expect(bajadas.texto, contratoMunicipio);
    });

    test('a town covered by a metro area set is accepted', () async {
      answer = (_) => json(
        ciudadJson(
          ciudad: 'Medellín',
          municipio: '05001',
          municipios: ['05001', '05088'],
        ),
      );
      final bajadas = await HttpPicoYPlacaApi(
        client: client(),
      ).reglas(municipio: '05088');
      expect(bajadas.reglas.ciudad, 'Medellín');
    });

    test('an answer for another town is a server error', () async {
      answer = (_) => json(reglasJson());
      expect(
        HttpPicoYPlacaApi(client: client()).reglas(municipio: '54001'),
        throwsA(isA<HoyServerError>()),
      );
      answer = (_) => json(ciudadJson(municipio: '05001'));
      expect(
        HttpPicoYPlacaApi(client: client()).reglas(municipio: '54001'),
        throwsA(isA<HoyServerError>()),
      );
    });

    test('404 sin_datos says there are no rules for the town', () async {
      answer = (_) => http.Response(
        contratoSinDatos,
        404,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
      expect(
        HttpPicoYPlacaApi(client: client()).reglas(municipio: '15001'),
        throwsA(isA<PicoYPlacaSinDatos>()),
      );
    });

    test('any other 404 and a 400 are server errors', () async {
      answer = (_) => http.Response('Not Found', 404);
      expect(
        HttpPicoYPlacaApi(client: client()).reglas(municipio: '15001'),
        throwsA(isA<HoyServerError>()),
      );
      answer = (_) => json({'error': 'municipio_invalido'}, 400);
      expect(
        HttpPicoYPlacaApi(client: client()).reglas(municipio: '15001'),
        throwsA(isA<HoyServerError>()),
      );
    });
  });
}
