import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mirador/src/mercado/mercado_api.dart';
import 'package:mirador/src/mercado/precio_models.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_mercado_api.dart';

HttpMercadoApi api(MockClientHandler handler) =>
    HttpMercadoApi(client: MockClient(handler), baseUrl: 'https://api.test');

void main() {
  test('reads the bulletin from /v1/precios', () async {
    late Uri pedido;
    final boletin = await api((req) async {
      pedido = req.url;
      return http.Response.bytes(
        utf8.encode(
          jsonEncode({
            'fecha': '2026-11-27',
            'fuente': 'corabastos-boletin',
            'items': [
              {
                'producto': 'TOMATE MILANO',
                'presentacion': 'KILO',
                'cantidad': 1,
                'precioExtra': 4500,
                'precioPrimera': 4000,
                'libraExtra': 2250,
                'libraPrimera': 2000,
                'variacion': 'baja',
              },
              {
                'producto': 'HUEVO ROJO AA',
                'presentacion': '30 UNIDADES',
                'cantidad': 1,
                'precioExtra': 15000,
                'precioPrimera': 15000,
                'libraExtra': null,
                'libraPrimera': null,
                'variacion': 'estable',
              },
            ],
          }),
        ),
        200,
      );
    }).boletin();
    expect(pedido.toString(), 'https://api.test/v1/precios');
    expect(
      boletin,
      Boletin(fecha: DateTime(2026, 11, 27), items: const [tomate, huevo]),
    );
  });

  test('returns null before the first import', () async {
    final boletin = await api(
      (_) async => http.Response(
        '{"fecha":null,"fuente":"corabastos-boletin","items":[]}',
        200,
      ),
    ).boletin();
    expect(boletin, isNull);
  });

  test('maps network errors to offline', () async {
    expect(
      api((_) async => throw const SocketException('down')).boletin(),
      throwsA(isA<MercadoOffline>()),
    );
  });

  test('maps a 503 or unreadable body to a server error', () async {
    expect(
      api((_) async => http.Response('{}', 503)).boletin(),
      throwsA(isA<MercadoServerError>()),
    );
    expect(
      api((_) async => http.Response('<html>', 200)).boletin(),
      throwsA(isA<MercadoServerError>()),
    );
  });

  group('with storage', () {
    const body =
        '{"fecha":"2026-11-27","fuente":"corabastos-boletin","items":[]}';

    Future<HttpMercadoApi> stored(
      MockClientHandler handler, {
      Map<String, Object> saved = const {},
    }) async {
      SharedPreferences.setMockInitialValues(saved);
      return HttpMercadoApi(
        client: MockClient(handler),
        baseUrl: 'https://api.test',
        preferences: await SharedPreferences.getInstance(),
      );
    }

    test('keeps the last bulletin it read', () async {
      final mercado = await stored((_) async => http.Response(body, 200));
      await mercado.boletin();
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('mirador.mercado.boletin'), body);
    });

    test('offline, hands back the saved bulletin', () async {
      final mercado = await stored(
        (_) async => throw const SocketException('down'),
        saved: {'mirador.mercado.boletin': body},
      );
      await expectLater(
        mercado.boletin(),
        throwsA(
          isA<MercadoOffline>().having(
            (e) => e.guardado?.fecha,
            'guardado.fecha',
            DateTime(2026, 11, 27),
          ),
        ),
      );
    });

    test('a server error also hands back the saved bulletin', () async {
      final mercado = await stored(
        (_) async => http.Response('nope', 500),
        saved: {'mirador.mercado.boletin': body},
      );
      await expectLater(
        mercado.boletin(),
        throwsA(
          isA<MercadoServerError>().having(
            (e) => e.guardado,
            'guardado',
            isNotNull,
          ),
        ),
      );
    });

    test('offline with nothing saved has nothing to hand back', () async {
      final mercado = await stored(
        (_) async => throw const SocketException('down'),
      );
      await expectLater(
        mercado.boletin(),
        throwsA(isA<MercadoOffline>().having((e) => e.guardado, 'g', isNull)),
      );
    });

    test('a broken saved bulletin is ignored', () async {
      final mercado = await stored(
        (_) async => throw const SocketException('down'),
        saved: {'mirador.mercado.boletin': '{oops'},
      );
      await expectLater(
        mercado.boletin(),
        throwsA(isA<MercadoOffline>().having((e) => e.guardado, 'g', isNull)),
      );
    });
  });
}
