import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mirador/src/paraderos/buses_api.dart';
import 'package:mirador/src/paraderos/buses_models.dart';
import 'package:mirador/src/paraderos/llegadas_models.dart';
import 'package:mirador/src/paraderos/paraderos_cubit.dart';
import 'package:mirador/src/paraderos/salidas_models.dart';

import 'fakes.dart';
import 'llegadas_fakes.dart';
import 'salidas_fakes.dart';

const _cuerpo = '''
{
  "generado": "2026-11-30T12:00:00.000Z",
  "buses": [
    { "lat": 4.6489, "lon": -74.0636, "paradas": 1, "actualizado": "2026-11-30T11:59:40.000Z" },
    { "lat": 4.6401, "lon": -74.0679, "actualizado": "2026-11-30T11:59:40.000Z" },
    { "lat": "4.6", "lon": -74.0679, "actualizado": "2026-11-30T11:59:40.000Z" },
    { "lat": 4.6, "lon": -74.0679, "paradas": -1, "actualizado": "2026-11-30T11:59:40.000Z" },
    { "lat": 4.6, "lon": -74.0679, "actualizado": "nunca" },
    "no es un bus"
  ]
}''';

final _actualizado = DateTime.parse('2026-11-30T11:59:40.000Z').toLocal();

class _FakeBusesApi implements BusesApi {
  _FakeBusesApi(this.onFetch);

  Future<List<BusEnCamino>> Function(String id, String ruta) onFetch;
  final asked = <(String, String)>[];

  @override
  Future<List<BusEnCamino>> fetch(String paraderoId, String ruta) {
    asked.add((paraderoId, ruta));
    return onFetch(paraderoId, ruta);
  }
}

void main() {
  group('parseBuses', () {
    test('reads every bus it can and skips the rest', () {
      expect(parseBuses(_cuerpo), [
        BusEnCamino(
          lat: 4.6489,
          lon: -74.0636,
          paradas: 1,
          actualizado: _actualizado,
        ),
        BusEnCamino(lat: 4.6401, lon: -74.0679, actualizado: _actualizado),
      ]);
      for (final body in ['[]', '{}', '{"buses": {}}', 'no json']) {
        expect(() => parseBuses(body), throwsFormatException);
      }
    });
  });

  group('HttpBusesApi', () {
    test('asks only for the stop id and the route', () async {
      final pedidas = <Uri>[];
      final api = HttpBusesApi(
        baseUrl: 'https://api.test',
        client: MockClient((request) async {
          pedidas.add(request.url);
          return http.Response.bytes(utf8.encode(_cuerpo), 200);
        }),
      );
      expect(await api.fetch('troncal-09122', 'D20'), hasLength(2));
      await api.fetch('zonal-395A00', 'Z 1');
      expect(pedidas, [
        Uri.parse('https://api.test/v1/paraderos/troncal-09122/buses?ruta=D20'),
        Uri.parse('https://api.test/v1/paraderos/zonal-395A00/buses?ruta=Z+1'),
      ]);
    });

    test('tells an unreachable server from one with no answer', () async {
      for (final (respuesta, esperada)
          in <(Future<http.Response> Function(), Matcher)>[
            (
              () async => http.Response('{"error":"buses_unavailable"}', 503),
              isA<BusesUnavailable>(),
            ),
            (
              () async =>
                  http.Response('{"error":"paradero_no_encontrado"}', 404),
              isA<BusesUnavailable>(),
            ),
            (
              () async => http.Response('no json', 200),
              isA<BusesUnavailable>(),
            ),
            (
              () async => throw const SocketException('sin red'),
              isA<BusesOffline>(),
            ),
            (
              () async => throw http.ClientException('cortado'),
              isA<BusesOffline>(),
            ),
          ]) {
        final api = HttpBusesApi(client: MockClient((_) => respuesta()));
        await expectLater(api.fetch('troncal-09122', 'D20'), throwsA(esperada));
      }
    });
  });

  group('busesResumen', () {
    BusEnCamino bus({int? paradas}) => BusEnCamino(
      lat: 4.6,
      lon: -74,
      paradas: paradas,
      actualizado: _actualizado,
    );

    test('says how many buses and how far the nearest is, in plain words', () {
      expect(
        busesResumen('D20', [bus(paradas: 0)]),
        'Vemos 1 bus D20 en camino. Está llegando a tu parada.',
      );
      expect(
        busesResumen('D20', [bus(paradas: 1), bus(paradas: 4)]),
        'Vemos 2 buses D20 en camino. El más cercano está a 1 parada.',
      );
      expect(
        busesResumen('D20', [bus(paradas: 3)]),
        'Vemos 1 bus D20 en camino. Está a 3 paradas.',
      );
      expect(busesResumen('D20', [bus()]), 'Vemos 1 bus D20 en camino.');
    });
  });

  group('ParaderosCubit buses', () {
    late _FakeBusesApi api;
    late ParaderosCubit cubit;

    final unBus = BusEnCamino(
      lat: 4.66,
      lon: -74.07,
      paradas: 2,
      actualizado: _actualizado,
    );

    Future<void> build(
      Future<List<BusEnCamino>> Function(String id, String ruta) onFetch,
    ) async {
      api = _FakeBusesApi(onFetch);
      cubit = ParaderosCubit(
        FakeParaderosCatalog(index: await sampleIndex()),
        FakeDeviceLocation(),
        llegadas: FakeLlegadasApi(
          (id) async => [llegada('C15', 'Portal Suba', 4)],
        ),
        salidas: FakeSalidasApi((id) async => const <RutaSalidas>[]),
        buses: api,
        ultima: MemoryUltimaParadaStore(null),
        now: () => ahora,
      );
      await cubit.useMyLocation();
      cubit.verEnVivo();
      await pumpEventQueue();
    }

    tearDown(() => cubit.close());

    test(
      'asks for the nearest stop and the route, and keeps the buses',
      () async {
        await build((id, ruta) async => [unBus]);
        cubit.verBuses('C15');
        await pumpEventQueue();
        expect(api.asked, [('troncal-07103', 'C15')]);
        expect(
          cubit.state.busesCerca,
          BusesRuta('troncal-07103', 'C15', BusesEstado.listo, [unBus]),
        );
      },
    );

    test('a failure becomes a plain state, not an error', () async {
      await build((id, ruta) async => throw const BusesOffline());
      cubit.verBuses('C15');
      await pumpEventQueue();
      expect(cubit.state.busesCerca?.estado, BusesEstado.falla);
      expect(cubit.state.busesCerca?.buses, isEmpty);
    });

    test('an unexpected error also becomes a plain state and the next '
        'asking works', () async {
      var falla = true;
      await build((id, ruta) async {
        if (falla) throw StateError('tls');
        return [unBus];
      });
      cubit.verBuses('C15');
      await pumpEventQueue();
      expect(cubit.state.busesCerca?.estado, BusesEstado.falla);
      falla = false;
      cubit
        ..pausarEnVivo()
        ..verEnVivo();
      await pumpEventQueue();
      expect(cubit.state.busesCerca?.estado, BusesEstado.listo);
      expect(cubit.state.busesCerca?.buses, [unBus]);
    });

    test('hiding the map forgets it and stops asking', () async {
      await build((id, ruta) async => [unBus]);
      cubit.verBuses('C15');
      await pumpEventQueue();
      cubit.ocultarBuses();
      expect(cubit.state.busesCerca, isNull);
    });

    test('asks nothing while the screen is paused', () async {
      await build((id, ruta) async => [unBus]);
      cubit.pausarEnVivo();
      cubit.verBuses('C15');
      await pumpEventQueue();
      expect(api.asked, isEmpty);
      cubit.verEnVivo();
      await pumpEventQueue();
      expect(api.asked, [('troncal-07103', 'C15')]);
      expect(llegadasCada, const Duration(seconds: 30));
    });
  });
}
