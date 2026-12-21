import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mirador/src/hoy/aire_cubit.dart';
import 'package:mirador/src/hoy/hoy_copy.dart';
import 'package:mirador/src/hoy/hoy_http.dart';
import 'package:mirador/src/paraderos/device_location.dart';
import 'package:mirador/src/paraderos/geo.dart';

import '../paraderos/fakes.dart' show FakeDeviceLocation;
import 'fakes.dart';

void main() {
  late FakeAireApi api;
  late FakeDeviceLocation location;

  setUp(() {
    api = FakeAireApi();
    location = FakeDeviceLocation(position: cercaDeLasFerias);
  });

  AireCubit build() => AireCubit(api, location);

  test('starts idle and asks for nothing until the person taps', () {
    final cubit = build();
    expect(cubit.state.status, AireStatus.idle);
    expect(location.requests, 0);
    expect(api.calls, 0);
  });

  blocTest<AireCubit, AireState>(
    'shows the nearest station with its category',
    build: build,
    act: (cubit) => cubit.check(),
    expect: () => [
      const AireState(status: AireStatus.locating),
      const AireState(status: AireStatus.loading),
      isA<AireState>()
          .having((s) => s.status, 'status', AireStatus.result)
          .having((s) => s.cerca!.estacion.id, 'station', 'rmcab-3'),
    ],
    verify: (_) {
      expect(location.requests, 1);
      expect(api.calls, 1);
    },
  );

  blocTest<AireCubit, AireState>(
    'says there is no station when the nearest is beyond 25 km',
    build: () {
      location = FakeDeviceLocation(position: const GeoPoint(6.2442, -75.5812));
      return build();
    },
    act: (cubit) => cubit.check(),
    expect: () => [
      const AireState(status: AireStatus.locating),
      const AireState(status: AireStatus.loading),
      const AireState(status: AireStatus.noStation),
    ],
    verify: (cubit) => expect(cubit.state.spoken, aireNoStationMessage),
  );

  for (final (access, problema) in [
    (LocationAccess.denied, UbicacionProblema.denegada),
    (LocationAccess.deniedForever, UbicacionProblema.denegadaSiempre),
    (LocationAccess.serviceOff, UbicacionProblema.apagada),
  ]) {
    blocTest<AireCubit, AireState>(
      'explains $access and downloads nothing',
      build: () {
        location = FakeDeviceLocation(access: access);
        return build();
      },
      act: (cubit) => cubit.check(),
      expect: () => [
        const AireState(status: AireStatus.locating),
        AireState(status: AireStatus.location, problema: problema),
      ],
      verify: (_) {
        expect(api.calls, 0);
        expect(location.reads, 0);
      },
    );
  }

  blocTest<AireCubit, AireState>(
    'explains when the phone gives no position',
    build: () {
      location = FakeDeviceLocation(position: null);
      return build();
    },
    act: (cubit) => cubit.check(),
    expect: () => [
      const AireState(status: AireStatus.locating),
      const AireState(
        status: AireStatus.location,
        problema: UbicacionProblema.sinSenal,
      ),
    ],
  );

  for (final error in [const HoyOffline(), const HoyServerError()]) {
    blocTest<AireCubit, AireState>(
      'says it could not check the air on ${error.runtimeType}',
      build: () {
        api.onEstaciones = () async => throw error;
        return build();
      },
      act: (cubit) => cubit.check(),
      expect: () => [
        const AireState(status: AireStatus.locating),
        const AireState(status: AireStatus.loading),
        const AireState(status: AireStatus.unavailable),
      ],
      verify: (cubit) => expect(cubit.state.spoken, aireUnavailableMessage),
    );
  }

  test(
    'reads the result aloud with station, distance, advice and hour',
    () async {
      final cubit = build();
      await cubit.check();
      final spoken = cubit.state.spoken;
      expect(spoken, contains('Estación Las Ferias'));
      expect(spoken, contains('metros'));
      expect(spoken, contains('El aire está: Buena.'));
      expect(spoken, contains('Puedes salir y hacer ejercicio al aire libre.'));
      expect(spoken, contains('Medido a las 7:00 p. m.'));
      await cubit.close();
    },
  );

  test('opens the phone settings when asked', () async {
    final cubit = build();
    await cubit.openSettings();
    expect(location.settingsOpened, 1);
    await cubit.close();
  });
}
