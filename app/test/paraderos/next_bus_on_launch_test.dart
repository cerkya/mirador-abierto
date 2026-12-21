import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mirador/src/paraderos/device_location.dart';
import 'package:mirador/src/paraderos/geo.dart';
import 'package:mirador/src/paraderos/paraderos_cubit.dart';
import 'package:mirador/src/paraderos/paraderos_state.dart';
import 'package:mirador/src/paraderos/salidas_api.dart';
import 'package:mirador/src/paraderos/salidas_models.dart';

import 'fakes.dart';
import 'salidas_fakes.dart';

void main() {
  late FakeDeviceLocation location;
  late MemoryUltimaParadaStore ultima;
  late FakeSalidasApi api;
  late ParaderosCubit cubit;

  Future<void> build({
    LocationAccess checked = LocationAccess.granted,
    GeoPoint? position = avChile,
    String? guardada,
    Future<List<RutaSalidas>> Function(String id)? onFetch,
  }) async {
    location = FakeDeviceLocation(checked: checked, position: position);
    ultima = MemoryUltimaParadaStore(guardada);
    api = FakeSalidasApi(
      onFetch ??
          (_) async => [
            ruta('B28', 'Portal Norte', [a(15, 30)]),
          ],
    );
    cubit = ParaderosCubit(
      FakeParaderosCatalog(index: await sampleIndex()),
      location,
      salidas: api,
      now: () => ahora,
      ultima: ultima,
    );
  }

  tearDown(() => cubit.close());

  group('next bus on launch', () {
    test('with the permission given it reads the location without asking '
        'and loads the nearest stops departures', () async {
      await build();
      await cubit.start();
      await pumpEventQueue();
      expect(location.requests, 0);
      expect(location.reads, 1);
      expect(cubit.state.status, ParaderosStatus.results);
      expect(cubit.state.results.first.paradero.id, 'troncal-07103');
      expect(api.asked, ['troncal-07103', 'zonal-100A01', 'troncal-04000']);
      expect(cubit.state.salidas['troncal-07103']?.status, SalidasStatus.ready);
      expect(ultima.codigo, 'troncal-07103');
    });

    test('a station picked while the launch read waits is kept', () async {
      await build();
      location.holdCurrent = Completer<void>();
      final elegida = (await sampleIndex()).paraderos.firstWhere(
        (p) => p.id == 'troncal-07103',
      );
      final arranque = cubit.start();
      await pumpEventQueue();
      await cubit.pickStation(elegida);
      final elegidos = cubit.state.results;
      expect(cubit.state.status, ParaderosStatus.results);
      location.holdCurrent!.complete();
      await arranque;
      await pumpEventQueue();
      expect(cubit.state.originLabel, elegida.nombre);
      expect(cubit.state.results, same(elegidos));
    });

    test('without the permission it neither asks nor reads', () async {
      await build(checked: LocationAccess.denied);
      await cubit.start();
      await pumpEventQueue();
      expect(location.requests, 0);
      expect(location.reads, 0);
      expect(cubit.state.status, ParaderosStatus.idle);
      expect(api.asked, isEmpty);
    });

    test('the saved stop shows while the location loads', () async {
      await build(guardada: 'troncal-04000');
      final hold = Completer<void>();
      location.holdCurrent = hold;
      unawaited(cubit.start());
      await pumpEventQueue();
      expect(cubit.state.status, ParaderosStatus.results);
      expect(cubit.state.results.first.paradero.id, 'troncal-04000');
      expect(cubit.state.originLabel, 'Portal 80');
      hold.complete();
      await pumpEventQueue();
      expect(cubit.state.results.first.paradero.id, 'troncal-07103');
      expect(cubit.state.originLabel, isNull);
    });

    test('the saved stop stays when the location fails', () async {
      await build(guardada: 'troncal-04000', position: null);
      await cubit.start();
      await pumpEventQueue();
      expect(cubit.state.status, ParaderosStatus.results);
      expect(cubit.state.results.first.paradero.id, 'troncal-04000');
      expect(api.asked, contains('troncal-04000'));
    });

    test('the saved stop shows when the permission was not given', () async {
      await build(guardada: 'troncal-04000', checked: LocationAccess.denied);
      await cubit.start();
      await pumpEventQueue();
      expect(cubit.state.results.first.paradero.id, 'troncal-04000');
      expect(location.reads, 0);
    });

    test('a chosen station is the stop saved', () async {
      await build(checked: LocationAccess.denied);
      await cubit.start();
      await cubit.searchPlace('Av. Chile');
      expect(cubit.state.originLabel, 'AV. Chile');
      expect(ultima.codigo, 'troncal-07103');
    });

    test('only stop codes leave the phone', () async {
      await build();
      await cubit.start();
      await pumpEventQueue();
      for (final asked in api.asked) {
        expect(asked, matches(RegExp(r'^(troncal|zonal)-[0-9A-Z]+$')));
      }
    });

    test('starting twice reads the location once', () async {
      await build();
      await Future.wait([cubit.start(), cubit.start()]);
      expect(location.reads, 1);
    });
  });

  group('departures that fail', () {
    test('no connection is told apart from a server without times', () async {
      await build(
        onFetch: (id) async => switch (id) {
          'troncal-07103' => throw const SalidasOffline(),
          _ => throw const SalidasUnavailable(),
        },
      );
      await cubit.start();
      await pumpEventQueue();
      expect(
        cubit.state.salidas['troncal-07103']?.status,
        SalidasStatus.offline,
      );
      expect(
        cubit.state.salidas['zonal-100A01']?.status,
        SalidasStatus.unavailable,
      );
      expect(cubit.state.salidasStatus, SalidasStatus.offline);
    });

    test('retrying asks for the same stops again', () async {
      var fail = true;
      await build(
        onFetch: (id) async {
          if (fail) throw const SalidasUnavailable();
          return [
            ruta('B28', 'Portal Norte', [a(15, 30)]),
          ];
        },
      );
      await cubit.start();
      await pumpEventQueue();
      expect(cubit.state.salidasStatus, SalidasStatus.unavailable);
      fail = false;
      await cubit.retrySalidas();
      await pumpEventQueue();
      expect(api.asked, hasLength(6));
      expect(cubit.state.salidasStatus, SalidasStatus.ready);
    });
  });

  group('one rounding', () {
    test('a departure due now counts as one minute on every screen', () {
      expect(minutosHasta(ahora, ahora), 1);
      expect(minutosHasta(ahora.add(const Duration(seconds: 61)), ahora), 2);
    });
  });
}
