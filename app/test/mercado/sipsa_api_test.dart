import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mirador/src/mercado/mercado_api.dart';
import 'package:mirador/src/mercado/sipsa_api.dart';
import 'package:mirador/src/mercado/sipsa_models.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _mercadosBody = {
  'fuente': 'dane-sipsa',
  'mercados': [
    {
      'municipioId': '05001',
      'municipio': 'MEDELLÍN',
      'departamento': 'ANTIOQUIA',
      'fuenteId': 56,
      'fuente': 'Medellín, Central Mayorista de Antioquia',
      'fecha': '2026-12-07',
    },
  ],
};

const _preciosBody = {
  'fuente': 'dane-sipsa',
  'municipioId': '05001',
  'municipio': 'MEDELLÍN',
  'departamento': 'ANTIOQUIA',
  'mercados': [
    {
      'fuenteId': 56,
      'fuente': 'Medellín, Central Mayorista de Antioquia',
      'fecha': '2026-12-07',
      'items': [
        {
          'articulo': 'Cebolla junca',
          'grupo': 'VERDURAS Y HORTALIZAS',
          'minimoKg': 1200,
          'maximoKg': 1500,
          'promedioKg': 1350,
        },
        {
          'articulo': 'Arracacha',
          'grupo': 'TUBERCULOS, RAICES Y PLATANOS',
          'minimoKg': null,
          'maximoKg': null,
          'promedioKg': 2100,
        },
      ],
    },
  ],
};

http.Response _json(Object body, [int status = 200]) =>
    http.Response.bytes(utf8.encode(jsonEncode(body)), status);

Future<HttpSipsaApi> _api(
  MockClientHandler handler, {
  Map<String, Object> saved = const {},
}) async {
  SharedPreferences.setMockInitialValues(saved);
  return HttpSipsaApi(
    client: MockClient(handler),
    baseUrl: 'https://api.test',
    preferences: await SharedPreferences.getInstance(),
  );
}

void main() {
  test('reads the market towns from /v1/precios/sipsa/mercados', () async {
    late Uri pedido;
    final api = await _api((req) async {
      pedido = req.url;
      return _json(_mercadosBody);
    });
    final mercados = await api.mercados();
    expect(pedido.toString(), 'https://api.test/v1/precios/sipsa/mercados');
    expect(mercados, [
      MercadoSipsa(
        municipioId: '05001',
        fuente: 'Medellín, Central Mayorista de Antioquia',
        fecha: DateTime(2026, 12, 7),
      ),
    ]);
  });

  test('reads a town prices from /v1/precios/sipsa?municipio=', () async {
    late Uri pedido;
    final api = await _api((req) async {
      pedido = req.url;
      return _json(_preciosBody);
    });
    final precios = await api.precios('05001');
    expect(
      pedido.toString(),
      'https://api.test/v1/precios/sipsa?municipio=05001',
    );
    expect(
      precios,
      PreciosSipsa(
        municipioId: '05001',
        mercados: [
          PlazaSipsa(
            fuenteId: 56,
            fuente: 'Medellín, Central Mayorista de Antioquia',
            fecha: DateTime(2026, 12, 7),
            items: const [
              ProductoSipsa(
                articulo: 'Cebolla junca',
                grupo: 'VERDURAS Y HORTALIZAS',
                minimoKg: 1200,
                maximoKg: 1500,
                promedioKg: 1350,
              ),
              ProductoSipsa(
                articulo: 'Arracacha',
                grupo: 'TUBERCULOS, RAICES Y PLATANOS',
                minimoKg: null,
                maximoKg: null,
                promedioKg: 2100,
              ),
            ],
          ),
        ],
      ),
    );
  });

  test('a 404 sin_mercado means no prices for that town', () async {
    final api = await _api((_) async => _json({'error': 'sin_mercado'}, 404));
    expect(await api.precios('05001'), isNull);
  });

  test('a 400 municipio_invalido is a server error', () async {
    final api = await _api(
      (_) async => _json({'error': 'municipio_invalido'}, 400),
    );
    expect(api.precios('x'), throwsA(isA<MercadoServerError>()));
  });

  test('a 503 or unreadable body is a server error', () async {
    final caido = await _api(
      (_) async => _json({'error': 'precios_unavailable'}, 503),
    );
    expect(caido.mercados(), throwsA(isA<MercadoServerError>()));
    expect(caido.precios('05001'), throwsA(isA<MercadoServerError>()));
    final roto = await _api((_) async => http.Response('<html>', 200));
    expect(roto.mercados(), throwsA(isA<MercadoServerError>()));
    expect(roto.precios('05001'), throwsA(isA<MercadoServerError>()));
  });

  test('network errors are offline', () async {
    final api = await _api((_) async => throw const SocketException('down'));
    expect(api.mercados(), throwsA(isA<MercadoOffline>()));
    expect(api.precios('05001'), throwsA(isA<MercadoOffline>()));
  });

  test('keeps the last answers, the prices under each town code', () async {
    final api = await _api(
      (req) async => req.url.path.endsWith('/mercados')
          ? _json(_mercadosBody)
          : _json(_preciosBody),
    );
    final mercados = await api.mercados();
    final precios = await api.precios('05001');
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('mirador.mercado.sipsa.mercados'), isNotNull);
    expect(prefs.getString('mirador.mercado.sipsa.05001'), isNotNull);
    expect(prefs.getString('mirador.mercado.sipsa.15001'), isNull);
    expect(api.mercadosGuardados(), mercados);
    expect(api.preciosGuardados('05001'), precios);
    expect(api.preciosGuardados('15001'), isNull);
  });

  test('a broken saved answer is ignored', () async {
    final api = await _api(
      (_) async => throw const SocketException('down'),
      saved: {
        'mirador.mercado.sipsa.mercados': '{oops',
        'mirador.mercado.sipsa.05001': '[1]',
      },
    );
    expect(api.mercadosGuardados(), isNull);
    expect(api.preciosGuardados('05001'), isNull);
  });

  test('a timeout and a dropped connection are offline', () async {
    final tardo = await _api((_) async => throw TimeoutException('tarde'));
    expect(tardo.mercados(), throwsA(isA<MercadoOffline>()));
    expect(tardo.precios('05001'), throwsA(isA<MercadoOffline>()));
    final roto = await _api((_) async => throw http.ClientException('x'));
    expect(roto.precios('05001'), throwsA(isA<MercadoOffline>()));
  });
}
