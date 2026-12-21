import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mirador/src/paraderos/device_location.dart';
import 'package:mirador/src/paraderos/geo.dart';
import 'package:mirador/src/paraderos/paraderos_catalog.dart';
import 'package:mirador/src/paraderos/paraderos_cubit.dart';
import 'package:mirador/src/paraderos/paraderos_state.dart';

import 'fakes.dart';

void main() {
  late FakeDeviceLocation location;
  late FakeParaderosCatalog catalog;
  late ParaderosCubit cubit;

  Future<void> build({
    bool withIndex = true,
    Future<ParaderosRefresh> Function()? onRefresh,
  }) async {
    location = FakeDeviceLocation();
    catalog = FakeParaderosCatalog(
      index: withIndex ? await sampleIndex() : null,
      onRefresh: onRefresh,
    );
    cubit = ParaderosCubit(catalog, location);
  }

  tearDown(() => cubit.close());

  group('opening', () {
    test('starts idle and asks for nothing until the person taps', () async {
      await build();
      expect(cubit.state.status, ParaderosStatus.idle);
      await cubit.ensureLoaded();
      expect(cubit.state.status, ParaderosStatus.idle);
      expect(location.requests, 0);
      expect(location.reads, 0);
    });

    test(
      'shows the saved list at once and refreshes in the background',
      () async {
        final refresh = Completer<ParaderosRefresh>();
        await build(onRefresh: () => refresh.future);
        final loading = cubit.ensureLoaded();
        await pumpEventQueue();
        expect(cubit.state.status, ParaderosStatus.idle);
        expect(catalog.refreshes, 1);
        refresh.complete(const ParaderosUnchanged());
        await loading;
        expect(cubit.state.status, ParaderosStatus.idle);
      },
    );

    test(
      'with no saved list it shows loading until the download lands',
      () async {
        final refresh = Completer<ParaderosRefresh>();
        await build(withIndex: false, onRefresh: () => refresh.future);
        final loading = cubit.ensureLoaded();
        await pumpEventQueue();
        expect(cubit.state.status, ParaderosStatus.loading);
        refresh.complete(ParaderosUpdated(await sampleIndex()));
        await loading;
        expect(cubit.state.status, ParaderosStatus.idle);
      },
    );

    test('with no saved list and no connection it says offline', () async {
      await build(
        withIndex: false,
        onRefresh: () async => const ParaderosUnreachable(),
      );
      await cubit.ensureLoaded();
      expect(cubit.state.status, ParaderosStatus.offline);
    });

    test('with no saved list and a server error it says failure', () async {
      await build(
        withIndex: false,
        onRefresh: () async => const ParaderosFailed(),
      );
      await cubit.ensureLoaded();
      expect(cubit.state.status, ParaderosStatus.failure);
    });

    test('with a saved list, offline or failing refresh stays idle', () async {
      await build(onRefresh: () async => const ParaderosUnreachable());
      await cubit.ensureLoaded();
      expect(cubit.state.status, ParaderosStatus.idle);
      await cubit.close();
      await build(onRefresh: () async => const ParaderosFailed());
      await cubit.ensureLoaded();
      expect(cubit.state.status, ParaderosStatus.idle);
    });

    test(
      'retry loads again and a skipped or unchanged answer with no list fails',
      () async {
        var online = false;
        await build(
          withIndex: false,
          onRefresh: () async {
            if (!online) return const ParaderosUnreachable();
            catalog.index = await sampleIndex();
            return ParaderosUpdated(catalog.index!);
          },
        );
        await cubit.ensureLoaded();
        expect(cubit.state.status, ParaderosStatus.offline);
        online = true;
        await cubit.retry();
        expect(cubit.state.status, ParaderosStatus.idle);
        await cubit.close();
        await build(
          withIndex: false,
          onRefresh: () async => const ParaderosSkipped(),
        );
        await cubit.ensureLoaded();
        expect(cubit.state.status, ParaderosStatus.failure);
      },
    );

    test('ensureLoaded twice at once loads once', () async {
      await build();
      await Future.wait([cubit.ensureLoaded(), cubit.ensureLoaded()]);
      expect(catalog.refreshes, 1);
      await cubit.ensureLoaded();
      expect(catalog.refreshes, 1);
    });
  });

  group('permission granted', () {
    setUp(() async {
      await build();
      await cubit.ensureLoaded();
    });

    test('locating, then the five nearest by distance', () async {
      location.holdRequest = Completer<void>();
      final done = cubit.useMyLocation();
      await pumpEventQueue();
      expect(cubit.state.status, ParaderosStatus.locating);
      location.holdRequest!.complete();
      await done;
      final state = cubit.state;
      expect(state.status, ParaderosStatus.results);
      expect(state.originLabel, isNull);
      expect(state.results.map((r) => r.paradero.id), [
        'troncal-07103',
        'zonal-100A01',
        'troncal-04000',
        'zonal-012A00',
        'zonal-005A13',
      ]);
      final metros = state.results.map((r) => r.metros).toList();
      expect([...metros]..sort(), metros);
      expect(location.requests, 1);
      expect(location.reads, 1);
    });

    test('the result list is the nearest N, not the whole file', () async {
      await cubit.useMyLocation();
      expect(cubit.state.results, hasLength(5));
    });

    test('a position far from Bogotá says there is no coverage', () async {
      location.position = const GeoPoint(6.2442, -75.5812);
      await cubit.useMyLocation();
      expect(cubit.state.status, ParaderosStatus.outOfCoverage);
      expect(cubit.state.results, isEmpty);
    });

    test('a stop just under 5 km is still shown', () async {
      location.position = const GeoPoint(4.754623 + 0.044, -74.046045);
      await cubit.useMyLocation();
      expect(cubit.state.status, ParaderosStatus.results);
    });

    test('no position in time falls back to typing', () async {
      location.position = null;
      await cubit.useMyLocation();
      expect(cubit.state.status, ParaderosStatus.typing);
      expect(cubit.state.why, TypingWhy.noFix);
    });

    test('asking again after results replaces them', () async {
      await cubit.useMyLocation();
      location.position = const GeoPoint(4.754623, -74.046045);
      await cubit.useMyLocation();
      expect(cubit.state.results.first.paradero.id, 'troncal-02000');
    });
  });

  group('permission not granted', () {
    setUp(() async {
      await build();
      await cubit.ensureLoaded();
    });

    test(
      'denied leads to the typed form and never reads the position',
      () async {
        location.access = LocationAccess.denied;
        await cubit.useMyLocation();
        expect(cubit.state.status, ParaderosStatus.typing);
        expect(cubit.state.why, TypingWhy.denied);
        expect(location.reads, 0);
      },
    );

    test(
      'permanently denied leads to typing and offers the phone settings',
      () async {
        location.access = LocationAccess.deniedForever;
        await cubit.useMyLocation();
        expect(cubit.state.status, ParaderosStatus.typing);
        expect(cubit.state.why, TypingWhy.deniedForever);
        expect(location.reads, 0);
        await cubit.openSettings();
        expect(location.settingsOpened, 1);
      },
    );

    test('GPS off leads to typing', () async {
      location.access = LocationAccess.serviceOff;
      await cubit.useMyLocation();
      expect(cubit.state.status, ParaderosStatus.typing);
      expect(cubit.state.why, TypingWhy.serviceOff);
      expect(location.reads, 0);
    });

    test('after a denial the person can still allow it later', () async {
      location.access = LocationAccess.denied;
      await cubit.useMyLocation();
      location.access = LocationAccess.granted;
      await cubit.useMyLocation();
      expect(cubit.state.status, ParaderosStatus.results);
      expect(location.requests, 2);
    });
  });

  group('typing a station', () {
    setUp(() async {
      await build();
      await cubit.ensureLoaded();
    });

    test(
      'the person can choose to type without being asked for location',
      () async {
        cubit.chooseTyping();
        expect(cubit.state.status, ParaderosStatus.typing);
        expect(cubit.state.why, TypingWhy.chosen);
        expect(location.requests, 0);
      },
    );

    test('one match goes straight to the stops near that station', () async {
      cubit.chooseTyping();
      await cubit.searchPlace('  Av. Chile ');
      final state = cubit.state;
      expect(state.status, ParaderosStatus.results);
      expect(state.originLabel, 'AV. Chile');
      expect(state.results.first.paradero.id, 'zonal-100A01');
      expect(
        state.results.map((r) => r.paradero.id),
        isNot(contains('troncal-07103')),
      );
      expect(location.requests, 0);
      expect(location.reads, 0);
    });

    test('several matches ask which one', () async {
      await cubit.searchPlace('portal');
      expect(cubit.state.status, ParaderosStatus.matches);
      expect(cubit.state.matches.map((p) => p.id), [
        'troncal-04000',
        'troncal-02000',
      ]);
      await cubit.pickStation(cubit.state.matches.last);
      expect(cubit.state.status, ParaderosStatus.results);
      expect(cubit.state.originLabel, 'Portal Norte – Unicervantes');
      expect(cubit.state.results.first.metros, greaterThan(0));
    });

    test('no match says so and keeps what was typed', () async {
      await cubit.searchPlace('Calle 99 con 5');
      expect(cubit.state.status, ParaderosStatus.noMatch);
      expect(cubit.state.query, 'Calle 99 con 5');
    });

    test('blank text does nothing', () async {
      cubit.chooseTyping();
      await cubit.searchPlace('   ');
      expect(cubit.state.status, ParaderosStatus.typing);
    });

    test('reset goes back to the start', () async {
      await cubit.useMyLocation();
      cubit.reset();
      expect(cubit.state.status, ParaderosStatus.idle);
      expect(cubit.state.results, isEmpty);
    });
  });

  group('without a list', () {
    test(
      'tapping before the list is there does not ask for location',
      () async {
        await build(
          withIndex: false,
          onRefresh: () async => const ParaderosUnreachable(),
        );
        await cubit.ensureLoaded();
        await cubit.useMyLocation();
        expect(location.requests, 0);
        expect(cubit.state.status, ParaderosStatus.offline);
      },
    );
  });
}
