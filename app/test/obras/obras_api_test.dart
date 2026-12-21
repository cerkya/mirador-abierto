import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mirador/src/obras/obras_api.dart';
import 'package:mirador/src/obras/plata.dart';

import 'fakes.dart';

HttpObrasApi api(MockClientHandler handler) =>
    HttpObrasApi(client: MockClient(handler), baseUrl: 'https://api.test');

http.Response respuesta(Object body, [int status = 200]) =>
    http.Response.bytes(utf8.encode(jsonEncode(body)), status);

void main() {
  test('searches a town with an optional word', () async {
    final pedidos = <Uri>[];
    final cliente = api((req) async {
      pedidos.add(req.url);
      return respuesta({
        'resultados': [
          puente.toJson(),
          {'id': 'x'},
        ],
      });
    });
    expect(await cliente.buscar('Ibagué', palabra: 'puente'), [puente]);
    await cliente.buscar('Ibagué');
    expect(pedidos[0].path, '/v1/obras');
    expect(pedidos[0].queryParameters, {'ciudad': 'Ibagué', 'q': 'puente'});
    expect(pedidos[1].queryParameters, {'ciudad': 'Ibagué'});
  });

  test('refreshes followed works in batches of 50 ids', () async {
    final lotes = <List<String>>[];
    final ids = [for (var i = 0; i < 120; i++) 'CO1.PCCNTR.$i'];
    await api((req) async {
      lotes.add(req.url.queryParameters['ids']!.split(','));
      return respuesta({'resultados': <Object>[]});
    }).refrescar(ids);
    expect([for (final l in lotes) l.length], [50, 50, 20]);
    expect(lotes.expand((l) => l), ids);
  });

  test('tells offline apart from a server error', () async {
    await expectLater(
      api((_) async => throw const SocketException('no')).buscar('Cali'),
      throwsA(isA<ObrasOffline>()),
    );
    await expectLater(
      api((_) async => respuesta({'error': 'x'}, 503)).buscar('Cali'),
      throwsA(isA<ObrasServerError>()),
    );
    await expectLater(
      api((_) async => http.Response('<html>', 200)).buscar('Cali'),
      throwsA(isA<ObrasServerError>()),
    );
    await expectLater(
      api((_) async => respuesta({'items': <Object>[]})).buscar('Cali'),
      throwsA(isA<ObrasServerError>()),
    );
  });

  group('plata', () {
    final plataJson = {
      'ciudad': 'Ibagué',
      'anio': 2026,
      'total': 10,
      'contratos': 2,
      'mayores': [
        {'id': 'x'},
      ],
    };

    test('asks for the town as typed and reads the answer', () async {
      final pedidos = <Uri>[];
      final plata = await api((req) async {
        pedidos.add(req.url);
        return respuesta({
          'plata': plataJson,
          'otras': ['Ibagué rural'],
        });
      }).plata('Ibagué');
      expect(pedidos.single.path, '/v1/plata');
      expect(pedidos.single.queryParameters, {'ciudad': 'Ibagué'});
      expect(
        plata,
        const Plata(
          ciudad: 'Ibagué',
          anio: 2026,
          total: 10,
          contratos: 2,
          otras: ['Ibagué rural'],
        ),
      );
    });

    test('returns null when no town matches', () async {
      expect(
        await api(
          (_) async => respuesta({'plata': null, 'otras': <Object>[]}),
        ).plata('Zzz'),
        isNull,
      );
    });

    test('maps a 400, a 503 and unreadable bodies to a server error', () async {
      for (final h in <MockClientHandler>[
        (_) async => respuesta({'error': 'q_invalida'}, 400),
        (_) async => respuesta({'error': 'plata_unavailable'}, 503),
        (_) async => http.Response('<html>', 200),
        (_) async => respuesta({'otras': <Object>[]}),
        (_) async => respuesta({
          'plata': {'ciudad': 'Ibagué'},
        }),
      ]) {
        await expectLater(
          api(h).plata('Ibagué'),
          throwsA(isA<ObrasServerError>()),
        );
      }
    });

    test('maps network failures to offline', () async {
      await expectLater(
        api((_) async => throw const SocketException('no')).plata('Cali'),
        throwsA(isA<ObrasOffline>()),
      );
      await expectLater(
        api((_) async => throw http.ClientException('no')).plata('Cali'),
        throwsA(isA<ObrasOffline>()),
      );
    });
  });
}
