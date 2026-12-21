import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mirador/src/hoy/hoy_http.dart';
import 'package:mirador/src/hoy/stored_catalog.dart';
import 'package:mirador/src/paraderos/buses_api.dart';
import 'package:mirador/src/paraderos/buses_models.dart';
import 'package:mirador/src/paraderos/ciclorrutas_api.dart';
import 'package:mirador/src/paraderos/ciclorrutas_archivo.dart';
import 'package:mirador/src/paraderos/llegadas_models.dart';
import 'package:mirador/src/paraderos/novedades_api.dart';
import 'package:mirador/src/paraderos/paraderos_cubit.dart';
import 'package:mirador/src/paraderos/salidas_models.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes.dart';
import 'llegadas_fakes.dart';
import 'novedades_fakes.dart';
import 'salidas_fakes.dart';

class _Buses implements BusesApi {
  final asked = <(String, String)>[];

  @override
  Future<List<BusEnCamino>> fetch(String paraderoId, String ruta) async {
    asked.add((paraderoId, ruta));
    return [
      BusEnCamino(
        lat: 4.66,
        lon: -74.07,
        paradas: 2,
        actualizado: DateTime(2026, 12, 2, 14, 59, 40),
      ),
    ];
  }
}

Uint8List _bytes(String text) => Uint8List.fromList(utf8.encode(text));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the news, buses and lanes clients send a stop id, a route code or an '
      'ETag and nothing else', () async {
    final requests = <http.Request>[];
    final client = MockClient((request) async {
      requests.add(request);
      return http.Response('{"novedades":[],"buses":[],"ciclorrutas":[]}', 200);
    });
    await HttpNovedadesApi(client: client).fetch('zonal-395A00');
    await HttpBusesApi(client: client).fetch('troncal-09122', 'D20');
    await HttpCiclorrutasApi(client: client).fetch();
    await HttpCiclorrutasApi(client: client).fetch(etag: 'W/"abc"');
    const api = 'https://api-mirador.cerkya.com/v1';
    expect(
      [for (final r in requests) '${r.method} ${r.url}'],
      [
        'GET $api/paraderos/zonal-395A00/novedades',
        'GET $api/paraderos/troncal-09122/buses?ruta=D20',
        'GET $api/ciclorrutas',
        'GET $api/ciclorrutas',
      ],
    );
    expect([for (final r in requests) r.bodyBytes.length], [0, 0, 0, 0]);
    expect(
      [for (final r in requests) r.headers],
      [
        isEmpty,
        isEmpty,
        isEmpty,
        {'If-None-Match': 'W/"abc"'},
      ],
    );
  });

  group('one 30 s cadence for arrivals and buses', () {
    late FakeLlegadasApi llegadas;
    late FakeNovedadesApi novedades;
    late _Buses buses;
    late DateTime reloj;

    Future<ParaderosCubit> abrir() async {
      reloj = ahora;
      llegadas = FakeLlegadasApi(
        (id) async => [llegada('C15', 'Portal Suba', 4)],
      );
      novedades = FakeNovedadesApi((id) async => const [cierre]);
      buses = _Buses();
      final cubit = ParaderosCubit(
        FakeParaderosCatalog(index: await sampleIndex()),
        FakeDeviceLocation(),
        llegadas: llegadas,
        salidas: FakeSalidasApi((id) async => const <RutaSalidas>[]),
        novedades: novedades,
        buses: buses,
        ultima: MemoryUltimaParadaStore(null),
        now: () => reloj,
      );
      await cubit.ensureLoaded();
      await cubit.useMyLocation();
      return cubit;
    }

    testWidgets('buses are asked only with the map open, on the arrivals '
        'timer, and never while paused, hidden or after a stop change', (
      tester,
    ) async {
      final cubit = await abrir();
      cubit.verEnVivo();
      await tester.pump();
      await tester.pump(llegadasCada * 3);
      expect(llegadas.asked, hasLength(4));
      expect(buses.asked, isEmpty);

      await tester.pump(const Duration(seconds: 10));
      cubit.verBuses('C15');
      await tester.pump();
      expect(buses.asked, [('troncal-07103', 'C15')]);
      cubit
        ..verBuses('C15')
        ..verEnVivo()
        ..verEnVivo();
      await tester.pump(const Duration(seconds: 19));
      expect(buses.asked, hasLength(1));
      await tester.pump(const Duration(seconds: 1));
      expect((llegadas.asked.length, buses.asked.length), (5, 2));
      await tester.pump(llegadasCada * 10);
      expect((llegadas.asked.length, buses.asked.length), (15, 12));

      cubit.pausarEnVivo();
      await tester.pump(const Duration(minutes: 30));
      expect((llegadas.asked.length, buses.asked.length), (15, 12));
      cubit.verEnVivo();
      await tester.pump();
      expect((llegadas.asked.length, buses.asked.length), (16, 13));
      await tester.pump(llegadasCada);
      expect((llegadas.asked.length, buses.asked.length), (17, 14));

      cubit.ocultarBuses();
      await tester.pump(llegadasCada * 4);
      expect((llegadas.asked.length, buses.asked.length), (21, 14));

      cubit.verBuses('C15');
      await tester.pump();
      expect(buses.asked, hasLength(15));
      await cubit.pickStation(
        cubit.index!.paraderos.firstWhere((p) => p.id == 'troncal-02000'),
      );
      await tester.pump();
      expect(cubit.state.buses, isNull);
      await tester.pump(llegadasCada * 4);
      expect(buses.asked, hasLength(15));

      final antes = llegadas.asked.length;
      await cubit.close();
      await tester.pump(llegadasCada * 4);
      expect((llegadas.asked.length, buses.asked.length), (antes, 15));
    });

    testWidgets('news are asked once per stop shown, never by the timer, and '
        'again only after a minute', (tester) async {
      final cubit = await abrir();
      addTearDown(cubit.close);
      cubit
        ..verEnVivo()
        ..verBuses('C15');
      await tester.pump(const Duration(minutes: 20));
      cubit
        ..pausarEnVivo()
        ..verEnVivo();
      await tester.pump(const Duration(minutes: 5));
      expect(novedades.asked, ['troncal-07103']);

      reloj = reloj.add(const Duration(seconds: 59));
      await cubit.useMyLocation();
      await tester.pump();
      expect(novedades.asked, ['troncal-07103']);
      reloj = reloj.add(const Duration(seconds: 2));
      await cubit.useMyLocation();
      await tester.pump();
      expect(novedades.asked, ['troncal-07103', 'troncal-07103']);
      cubit.pausarEnVivo();
    });
  });

  test('the lanes file is downloaded once and checked for a new version at '
      'most daily, with its ETag', () async {
    final dir = Directory.systemTemp.createTempSync('ciclorrutas-diario');
    addTearDown(() => dir.deleteSync(recursive: true));
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    var reloj = DateTime.utc(2026, 12, 14, 12);
    final pedidos = <String?>[];

    Future<int?> abrir() async {
      final archivo = ArchivoCiclorrutas(
        StoredCatalog<RedCiclorrutas>(
          name: 'ciclorrutas',
          fetch: ({String? etag}) async {
            pedidos.add(etag);
            return etag == 'W/"v1"'
                ? const HoyFileNotModified()
                : HoyFileDownloaded(
                    _bytes(
                      '{"ciclorrutas":[{"id":"a","coordenadas":'
                      '[[-74.0601,4.6108],[-74.0597,4.6113]]}]}',
                    ),
                    etag: 'W/"v1"',
                  );
          },
          directory: dir,
          preferences: preferences,
          parse: parseCiclorrutas,
          now: () => reloj,
        ),
      );
      await archivo.cargar();
      await archivo.cargar();
      for (var i = 0; i < 20; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      archivo.dejarDeSeguir();
      return archivo.red.value?.lineas.length;
    }

    expect(await abrir(), 1);
    expect(pedidos, [null]);
    reloj = reloj.add(const Duration(hours: 23, minutes: 59));
    expect(await abrir(), 1);
    expect(pedidos, [null]);
    reloj = reloj.add(const Duration(minutes: 1));
    expect(await abrir(), 1);
    expect(pedidos, [null, 'W/"v1"']);
    reloj = reloj.add(const Duration(hours: 1));
    expect(await abrir(), 1);
    expect(pedidos, [null, 'W/"v1"']);
  });
}
