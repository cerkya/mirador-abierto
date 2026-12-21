import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mirador/src/hoy/hoy_copy.dart';
import 'package:mirador/src/hoy/stored_catalog.dart';
import 'package:mirador/src/hoy/wifi_cubit.dart';
import 'package:mirador/src/paraderos/device_location.dart';
import 'package:mirador/src/paraderos/geo.dart';

import '../paraderos/fakes.dart' show FakeDeviceLocation;
import 'fakes.dart';

const _aqui = GeoPoint(4.6665, -74.0750);

void main() {
  late FakeDeviceLocation location;
  late FakeWifiCatalog catalog;

  setUp(() {
    location = FakeDeviceLocation(position: _aqui);
    catalog = FakeWifiCatalog(index: wifiDeEjemplo());
  });

  WifiCubit build() => WifiCubit(catalog, location);

  test(
    'opening the card loads the file and never touches the location',
    () async {
      final cubit = build();
      await cubit.ensureLoaded();
      expect(cubit.state.status, WifiStatus.idle);
      expect(catalog.refreshes, 1);
      expect(location.requests, 0);
      expect(location.reads, 0);
      await cubit.close();
    },
  );

  test('opening twice downloads once', () async {
    final cubit = build();
    await cubit.ensureLoaded();
    await cubit.ensureLoaded();
    expect(catalog.refreshes, 1);
    await cubit.close();
  });

  test('with no saved file it shows loading, then the failure', () async {
    catalog = FakeWifiCatalog(
      onRefresh: () async => (status: CatalogRefresh.failed, value: null),
    );
    final cubit = build();
    final states = <WifiStatus>[];
    cubit.stream.listen((s) => states.add(s.status));
    await cubit.ensureLoaded();
    await pumpEventQueue();
    expect(states, [WifiStatus.loading, WifiStatus.failure]);
    await cubit.close();
  });

  test(
    'with no saved file and no network it says offline and can retry',
    () async {
      catalog = FakeWifiCatalog(
        onRefresh: () async =>
            (status: CatalogRefresh.unreachable, value: null),
      );
      final cubit = build();
      await cubit.ensureLoaded();
      expect(cubit.state.status, WifiStatus.offline);
      catalog.onRefresh = () async =>
          (status: CatalogRefresh.updated, value: wifiDeEjemplo());
      await cubit.retry();
      expect(cubit.state.status, WifiStatus.idle);
      expect(catalog.refreshes, 2);
      await cubit.close();
    },
  );

  test(
    'with a saved file and no network it still finds wifi near the person',
    () async {
      catalog = FakeWifiCatalog(
        index: wifiDeEjemplo(),
        onRefresh: () async =>
            (status: CatalogRefresh.unreachable, value: null),
      );
      final cubit = build();
      await cubit.ensureLoaded();
      expect(cubit.state.status, WifiStatus.idle);
      await cubit.useMyLocation();
      expect(cubit.state.status, WifiStatus.results);
      expect(cubit.state.results, isNotEmpty);
      await cubit.close();
    },
  );

  test('a downloaded file is used when there was no saved one', () async {
    catalog = FakeWifiCatalog(
      onRefresh: () async =>
          (status: CatalogRefresh.updated, value: wifiDeEjemplo()),
    );
    final cubit = build();
    await cubit.ensureLoaded();
    expect(cubit.state.status, WifiStatus.idle);
    await cubit.useMyLocation();
    expect(cubit.state.status, WifiStatus.results);
    await cubit.close();
  });

  blocTest<WifiCubit, WifiState>(
    'lists the three nearest points within 2 km',
    build: build,
    act: (cubit) async {
      await cubit.ensureLoaded();
      await cubit.useMyLocation();
    },
    expect: () => [
      const WifiState(status: WifiStatus.locating),
      isA<WifiState>()
          .having((s) => s.status, 'status', WifiStatus.results)
          .having((s) => s.results.map((c) => c.punto.id).toList(), 'ids', [
            '41',
            '42',
            '43',
          ]),
    ],
    verify: (cubit) {
      expect(location.requests, 1);
      final spoken = cubit.state.spoken;
      expect(spoken, contains('Parque de los Novios, Calle 63 # 45-10'));
      expect(spoken, contains('metros'));
    },
  );

  blocTest<WifiCubit, WifiState>(
    'says there is none when nothing is within 2 km',
    build: () {
      location = FakeDeviceLocation(position: const GeoPoint(6.2442, -75.5812));
      return build();
    },
    act: (cubit) async {
      await cubit.ensureLoaded();
      await cubit.useMyLocation();
    },
    expect: () => [
      const WifiState(status: WifiStatus.locating),
      const WifiState(status: WifiStatus.none),
    ],
    verify: (cubit) => expect(cubit.state.spoken, wifiNoneMessage),
  );

  blocTest<WifiCubit, WifiState>(
    'explains a denied location',
    build: () {
      location = FakeDeviceLocation(access: LocationAccess.deniedForever);
      return build();
    },
    act: (cubit) async {
      await cubit.ensureLoaded();
      await cubit.useMyLocation();
    },
    expect: () => [
      const WifiState(status: WifiStatus.locating),
      const WifiState(
        status: WifiStatus.location,
        problema: UbicacionProblema.denegadaSiempre,
      ),
    ],
    verify: (_) => expect(location.reads, 0),
  );

  test('does nothing before the file is there', () async {
    catalog = FakeWifiCatalog(
      onRefresh: () async => (status: CatalogRefresh.failed, value: null),
    );
    final cubit = build();
    await cubit.ensureLoaded();
    await cubit.useMyLocation();
    expect(location.requests, 0);
    await cubit.close();
  });
}
