import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mirador/src/empresas/empresa_models.dart';
import 'package:mirador/src/empresas/empresas_api.dart';

void main() {
  late List<Uri> requested;

  HttpEmpresasApi apiWith(
    Future<http.Response> Function(http.Request request) handler, {
    Duration timeout = const Duration(seconds: 5),
  }) {
    requested = [];
    return HttpEmpresasApi(
      client: MockClient((request) {
        requested.add(request.url);
        return handler(request);
      }),
      timeout: timeout,
    );
  }

  http.Response json(Object body, [int status = 200]) => http.Response.bytes(
    utf8.encode(jsonEncode(body)),
    status,
    headers: {'content-type': 'application/json; charset=utf-8'},
  );

  group('buscar', () {
    test('asks /v1/empresas?q= and reads the candidates', () async {
      final api = apiWith(
        (_) async => json({
          'resultados': [
            {
              'nit': '890903938',
              'dv': '8',
              'nombre': 'BANCOLOMBIA S.A.',
              'ciudad': 'Medellín',
              'desde': 1944,
              'estado': 'activa',
              'renovado': true,
              'campoNuevo': 'ignorado',
            },
          ],
          'extra': 1,
        }),
      );
      final found = await api.buscar('Bancolombia 890.903.938');
      expect(requested.single.toString(), contains('/v1/empresas?q='));
      expect(requested.single.host, 'api-mirador.cerkya.com');
      expect(requested.single.queryParameters['q'], 'Bancolombia 890.903.938');
      expect(found, [
        const Empresa(
          nit: '890903938',
          dv: '8',
          nombre: 'BANCOLOMBIA S.A.',
          ciudad: 'Medellín',
          desde: 1944,
          estado: 'activa',
          renovado: true,
        ),
      ]);
    });

    test('tolerates missing fields and a year that is a string', () async {
      final api = apiWith(
        (_) async => json({
          'resultados': [
            {'nit': 900123456, 'nombre': 'ACME', 'desde': '2010-03-01'},
          ],
        }),
      );
      final found = await api.buscar('acme');
      expect(found.single.nit, '900123456');
      expect(found.single.desde, 2010);
      expect(found.single.ciudad, isNull);
      expect(found.single.detalle, 'desde 2010');
    });

    test('an empty or missing resultados is no result', () async {
      expect(
        await apiWith(
          (_) async => json({'resultados': <Object>[]}),
        ).buscar('x'),
        isEmpty,
      );
      expect(await apiWith((_) async => json({})).buscar('x'), isEmpty);
    });

    test('q_invalida is no result', () async {
      final api = apiWith((_) async => json({'error': 'q_invalida'}, 400));
      expect(await api.buscar('--'), isEmpty);
    });

    test('503 and unreadable bodies are server errors', () async {
      final down = apiWith(
        (_) async => json({'error': 'empresas_unavailable'}, 503),
      );
      await expectLater(down.buscar('x'), throwsA(isA<EmpresasServerError>()));
      final garbage = apiWith((_) async => http.Response('<html>', 200));
      await expectLater(
        garbage.buscar('x'),
        throwsA(isA<EmpresasServerError>()),
      );
      final list = apiWith((_) async => json([1, 2]));
      await expectLater(list.buscar('x'), throwsA(isA<EmpresasServerError>()));
    });

    test('a socket failure and a timeout are offline', () async {
      final socket = apiWith((_) async => throw const SocketException('down'));
      await expectLater(socket.buscar('x'), throwsA(isA<EmpresasOffline>()));
      final slow = apiWith(
        (_) => Completer<http.Response>().future,
        timeout: const Duration(milliseconds: 20),
      );
      await expectLater(slow.buscar('x'), throwsA(isA<EmpresasOffline>()));
    });
  });

  group('verificar', () {
    test('asks /v1/empresas/<nit> and reads verdict and sources', () async {
      final api = apiWith(
        (_) async => json({
          'empresa': {'nit': '890903938', 'nombre': 'BANCOLOMBIA S.A.'},
          'veredicto': 'noacc',
          'fuentes': [
            {
              'id': 'rues',
              'nombre': 'RUES',
              'estado': 'no_aparece',
              'detalle': 'Nada.',
              'otro': 1,
            },
            {'id': 'sic', 'nombre': 'SIC', 'estado': 'alerta'},
          ],
          'nuevo': true,
        }),
      );
      final result = await api.verificar('890903938');
      expect(requested.single.path, '/v1/empresas/890903938');
      expect(result.veredicto, Veredicto.noacc);
      expect(result.empresa!.nombre, 'BANCOLOMBIA S.A.');
      expect(result.fuentes.map((f) => f.estado), [
        FuenteEstado.noAparece,
        FuenteEstado.alerta,
      ]);
      expect(result.fuentes.first.detalle, 'Nada.');
      expect(result.fuentes.last.detalle, isNull);
    });

    test('every known veredicto parses, an unknown one is none', () async {
      for (final entry in {
        'sfc': Veredicto.sfc,
        'sol': Veredicto.sol,
        'noacc': Veredicto.noacc,
        'norenov': Veredicto.norenov,
        'cancelada': Veredicto.cancelada,
        'none': Veredicto.none,
        'inventado': Veredicto.none,
      }.entries) {
        final api = apiWith(
          (_) async => json({
            'empresa': null,
            'veredicto': entry.key,
            'fuentes': <Object>[],
          }),
        );
        expect((await api.verificar('1')).veredicto, entry.value);
      }
    });

    test('a null empresa and an unknown estado are tolerated', () async {
      final api = apiWith(
        (_) async => json({
          'empresa': null,
          'veredicto': 'none',
          'fuentes': [
            {'id': 'x', 'nombre': 'X', 'estado': 'raro'},
          ],
        }),
      );
      final result = await api.verificar('1');
      expect(result.empresa, isNull);
      expect(result.fuentes.single.estado, FuenteEstado.pendiente);
    });

    test('errors map like search', () async {
      final api = apiWith((_) async => json({}, 503));
      await expectLater(
        api.verificar('1'),
        throwsA(isA<EmpresasServerError>()),
      );
      final off = apiWith((_) async => throw http.ClientException('closed'));
      await expectLater(off.verificar('1'), throwsA(isA<EmpresasOffline>()));
    });
  });

  test('the base URL is injectable', () async {
    requested = [];
    final api = HttpEmpresasApi(
      baseUrl: 'http://localhost:9',
      client: MockClient((request) async {
        requested.add(request.url);
        return json({'resultados': <Object>[]});
      }),
    );
    await api.buscar('x');
    expect(requested.single.toString(), 'http://localhost:9/v1/empresas?q=x');
  });

  test('NIT formatting groups digits by three', () {
    expect(
      const Empresa(nit: '890903938', nombre: 'A').nitFormateado,
      '890.903.938',
    );
    expect(const Empresa(nit: '12345', nombre: 'A').nitFormateado, '12.345');
  });
}
