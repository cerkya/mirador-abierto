import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mirador/src/paraderos/geo.dart';
import 'package:mirador/src/paraderos/paradero.dart';
import 'package:mirador/src/paraderos/paraderos_cubit.dart';
import 'package:mirador/src/paraderos/paraderos_state.dart';
import 'package:mirador/src/paraderos/salidas_api.dart';
import 'package:mirador/src/paraderos/salidas_models.dart';

import 'fakes.dart';
import 'salidas_fakes.dart';

void main() {
  const walk = 5;

  group('catchable on foot', () {
    test('keeps only departures later than now plus the walk', () {
      final rutas = alcanzables(
        [
          ruta('B28', 'Portal Norte', [
            a(15, 3),
            a(15, 5),
            a(15, 8),
            a(15, 20),
          ]),
          ruta('G11', 'Usme', [a(15, 4)]),
        ],
        ahora,
        walk,
      );
      expect(rutas, [
        ruta('B28', 'Portal Norte', [a(15, 8), a(15, 20)]),
      ]);
    });

    test('the first bus is the earliest catchable one across the stops', () {
      final cercanas = [
        ParaderoCerca(
          const Paradero(
            id: 'troncal-07103',
            nombre: 'AV. Chile',
            tipo: ParaderoTipo.troncal,
            punto: GeoPoint(4.66, -74.07),
          ),
          400,
        ),
        ParaderoCerca(
          const Paradero(
            id: 'zonal-100A01',
            nombre: 'Cra. 30 – Calle 72',
            tipo: ParaderoTipo.zonal,
            punto: GeoPoint(4.66, -74.07),
          ),
          400,
        ),
      ];
      final primero = primerBus(cercanas, {
        'troncal-07103': SalidasParada(SalidasStatus.ready, [
          ruta('B28', 'Portal Norte', [a(15, 3), a(15, 12)]),
        ]),
        'zonal-100A01': SalidasParada(SalidasStatus.ready, [
          ruta('G11', 'Usme', [a(15, 4), a(15, 9)]),
        ]),
      }, ahora);
      expect(primero?.ruta, 'G11');
      expect(primero?.hora, a(15, 9));
      expect(primero?.parada.nombre, 'Cra. 30 – Calle 72');
    });

    test('proximosBuses lists every reachable departure, earliest first', () {
      final cerca = ParaderoCerca(
        const Paradero(
          id: 'troncal-07103',
          nombre: 'AV. Chile',
          tipo: ParaderoTipo.troncal,
          punto: GeoPoint(4.66, -74.07),
        ),
        400,
      );
      final buses = proximosBuses(
        [cerca],
        {
          'troncal-07103': SalidasParada(SalidasStatus.ready, [
            ruta(
              'B28',
              'Portal Norte',
              [a(15, 2), a(15, 20), a(15, 8)]..sort(),
            ),
            ruta('G11', 'Usme', [a(15, 12)]),
          ]),
        },
        ahora,
      );
      expect([for (final b in buses) b.hora], [a(15, 8), a(15, 12), a(15, 20)]);
      expect(buses.first.minutosCaminando, cerca.minutosCaminando);
      expect(buses.first.anteriores, isEmpty);
    });

    test('previous stops are read when the answer carries them', () {
      final rutas = parseSalidas(
        '{"rutas":[{"ruta":"B28","hacia":"Portal Norte",'
        '"anteriores":["Calle 85","",7],"salidas":["2026-12-02T20:08:00Z"]}]}',
      );
      expect(rutas.single.anteriores, ['Calle 85']);
      expect(
        parseSalidas(
          '{"rutas":[{"ruta":"B28","hacia":"X","salidas":["2026-12-02T20:08:00Z"]}]}',
        ).single.anteriores,
        isEmpty,
      );
    });

    test('there is no first bus when nothing is catchable or loaded', () {
      final cerca = ParaderoCerca(
        const Paradero(
          id: 'troncal-07103',
          nombre: 'AV. Chile',
          tipo: ParaderoTipo.troncal,
          punto: GeoPoint(4.66, -74.07),
        ),
        400,
      );
      expect(
        primerBus(
          [cerca],
          {
            'troncal-07103': SalidasParada(SalidasStatus.ready, [
              ruta('B28', 'Portal Norte', [a(15, 2)]),
            ]),
          },
          ahora,
        ),
        isNull,
      );
      expect(
        primerBus(
          [cerca],
          {'troncal-07103': const SalidasParada(SalidasStatus.unavailable)},
          ahora,
        ),
        isNull,
      );
    });
  });

  group('the answer', () {
    test(
      'reads routes, colour and times, sorted, skipping what it cannot read',
      () {
        final rutas = parseSalidas(
          jsonEncode({
            'fuente': 'horario',
            'rutas': [
              {
                'ruta': 'B28',
                'color': 'ff0000',
                'hacia': 'Portal Norte',
                'salidas': [iso(a(15, 20)), iso(a(15, 5)), 'ayer'],
              },
              {
                'ruta': 'X',
                'hacia': '',
                'salidas': [iso(a(15, 5))],
              },
              {'ruta': 'G11', 'hacia': 'Usme', 'salidas': <String>[]},
              'basura',
            ],
          }),
        );
        expect(rutas, [
          RutaSalidas(
            ruta: 'B28',
            color: 'ff0000',
            hacia: 'Portal Norte',
            salidas: [a(15, 5), a(15, 20)],
          ),
        ]);
      },
    );

    test('formats a time as 12 hours with a. m. or p. m.', () {
      expect(horaCorta(a(16, 12)), '4:12\u00A0p.\u00A0m.');
      expect(horaCorta(a(0, 5)), '12:05\u00A0a.\u00A0m.');
      expect(horaCorta(a(12, 0)), '12:00\u00A0p.\u00A0m.');
    });
  });

  group('HttpSalidasApi', () {
    late List<http.Request> requests;

    HttpSalidasApi apiWith(Future<http.Response> Function() handler) {
      requests = [];
      return HttpSalidasApi(
        client: MockClient((request) {
          requests.add(request);
          return handler();
        }),
        baseUrl: 'https://api.test',
      );
    }

    test(
      'asks GET /v1/paraderos/:id/salidas and reads accents as UTF-8',
      () async {
        final api = apiWith(
          () async => http.Response.bytes(
            utf8.encode(
              jsonEncode({
                'rutas': [
                  {
                    'ruta': 'B28',
                    'hacia': 'Cancerología',
                    'salidas': [iso(a(15, 5))],
                  },
                ],
              }),
            ),
            200,
            headers: {'content-type': 'application/json'},
          ),
        );
        final rutas = await api.fetch('zonal-005A13');
        expect(requests.single.method, 'GET');
        expect(
          requests.single.url.toString(),
          'https://api.test/v1/paraderos/zonal-005A13/salidas',
        );
        expect(rutas.single.hacia, 'Cancerología');
      },
    );

    test('a 503, a 404 or a bad body is unavailable', () async {
      for (final response in [
        http.Response('{"error":"salidas_unavailable"}', 503),
        http.Response('{"error":"paradero_no_encontrado"}', 404),
        http.Response('no es json', 200),
      ]) {
        final api = apiWith(() async => response);
        await expectLater(
          api.fetch('zonal-005A13'),
          throwsA(isA<SalidasUnavailable>()),
        );
      }
    });

    test('no connection is offline', () async {
      final api = apiWith(() async => throw http.ClientException('sin red'));
      await expectLater(
        api.fetch('zonal-005A13'),
        throwsA(isA<SalidasOffline>()),
      );
    });
  });

  group('the cubit', () {
    late FakeSalidasApi api;
    late ParaderosCubit cubit;

    Future<void> showResults(
      Future<List<RutaSalidas>> Function(String id) onFetch,
    ) async {
      api = FakeSalidasApi(onFetch);
      cubit = ParaderosCubit(
        FakeParaderosCatalog(index: await sampleIndex()),
        FakeDeviceLocation(),
        salidas: api,
        now: () => ahora,
      );
      await cubit.ensureLoaded();
      await cubit.useMyLocation();
      await pumpEventQueue();
    }

    tearDown(() => cubit.close());

    test('asks for the three nearest stops and keeps their routes', () async {
      await showResults(
        (id) async => [
          ruta('B28', 'Portal Norte', [a(15, 30)]),
        ],
      );
      expect(api.asked, ['troncal-07103', 'zonal-100A01', 'troncal-04000']);
      expect(cubit.state.salidas.keys, unorderedEquals(api.asked));
      expect(cubit.state.salidas['troncal-07103']?.status, SalidasStatus.ready);
    });

    test('a stop whose times fail stays listed as unavailable', () async {
      await showResults((id) async {
        if (id == 'zonal-100A01') throw const SalidasUnavailable();
        return [
          ruta('B28', 'Portal Norte', [a(15, 30)]),
        ];
      });
      expect(cubit.state.status, ParaderosStatus.results);
      expect(cubit.state.results, hasLength(5));
      expect(
        cubit.state.salidas['zonal-100A01']?.status,
        SalidasStatus.unavailable,
      );
      expect(cubit.state.salidas['troncal-07103']?.status, SalidasStatus.ready);
    });

    test(
      'an answer that lands after the person started over is dropped',
      () async {
        final late = Completer<List<RutaSalidas>>();
        await showResults((id) => late.future);
        expect(
          cubit.state.salidas['troncal-07103']?.status,
          SalidasStatus.loading,
        );
        cubit.reset();
        late.complete([
          ruta('B28', 'Portal Norte', [a(15, 30)]),
        ]);
        await pumpEventQueue();
        expect(cubit.state.status, ParaderosStatus.idle);
        expect(cubit.state.salidas, isEmpty);
      },
    );

    test('without a departures source it only lists the stops', () async {
      final cubit2 = ParaderosCubit(
        FakeParaderosCatalog(index: await sampleIndex()),
        FakeDeviceLocation(),
      );
      await cubit2.ensureLoaded();
      await cubit2.useMyLocation();
      expect(cubit2.state.status, ParaderosStatus.results);
      expect(cubit2.state.salidas, isEmpty);
      await cubit2.close();
    });
  });
}
