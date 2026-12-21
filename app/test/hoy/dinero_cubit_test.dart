import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mirador/src/hoy/dinero_cubit.dart';
import 'package:mirador/src/hoy/hoy_copy.dart';
import 'package:mirador/src/hoy/stored_catalog.dart';

import 'dinero_fixtures.dart';

final _mediodia = DateTime.utc(2026, 12, 10, 17);

void main() {
  late FakeDineroCatalog catalog;

  setUp(() => catalog = FakeDineroCatalog());

  DineroCubit build() => DineroCubit(catalog);

  group('loading', () {
    blocTest<DineroCubit, DineroState>(
      'a saved copy shows at once, offline, with a warning it is not fresh',
      setUp: () {
        catalog.guardado = dineroDeEjemplo(trmFecha: '2026-12-09');
        catalog.onRefresh = () async =>
            (status: CatalogRefresh.unreachable, value: null);
      },
      build: build,
      act: (cubit) => cubit.ensureLoaded(),
      expect: () => [
        isA<DineroState>()
            .having((s) => s.status, 'status', DineroStatus.ready)
            .having((s) => s.desactualizado, 'desactualizado', isFalse),
        isA<DineroState>()
            .having((s) => s.status, 'status', DineroStatus.ready)
            .having((s) => s.desactualizado, 'desactualizado', isTrue)
            .having((s) => s.trmDeHoy(_mediodia), 'trmDeHoy', isFalse),
      ],
    );

    blocTest<DineroCubit, DineroState>(
      'with no saved copy it loads, then shows the downloaded one',
      setUp: () =>
          catalog.onRefresh = () async =>
              (status: CatalogRefresh.updated, value: dineroDeEjemplo()),
      build: build,
      act: (cubit) => cubit.ensureLoaded(),
      expect: () => [
        const DineroState(),
        isA<DineroState>()
            .having((s) => s.status, 'status', DineroStatus.ready)
            .having((s) => s.dinero, 'dinero', dineroDeEjemplo())
            .having((s) => s.trmDeHoy(_mediodia), 'trmDeHoy', isTrue)
            .having((s) => s.desactualizado, 'desactualizado', isFalse),
      ],
    );

    blocTest<DineroCubit, DineroState>(
      'a refresh replaces the saved copy',
      setUp: () {
        catalog.guardado = dineroDeEjemplo(trmFecha: '2026-12-09');
        catalog.onRefresh = () async =>
            (status: CatalogRefresh.updated, value: dineroDeEjemplo());
      },
      build: build,
      act: (cubit) => cubit.ensureLoaded(),
      skip: 1,
      expect: () => [
        isA<DineroState>()
            .having((s) => s.dinero, 'dinero', dineroDeEjemplo())
            .having((s) => s.trmDeHoy(_mediodia), 'trmDeHoy', isTrue),
      ],
    );

    blocTest<DineroCubit, DineroState>(
      'no copy and no network is offline',
      setUp: () =>
          catalog.onRefresh = () async =>
              (status: CatalogRefresh.unreachable, value: null),
      build: build,
      act: (cubit) => cubit.ensureLoaded(),
      expect: () => [
        const DineroState(),
        const DineroState(status: DineroStatus.offline),
      ],
    );

    blocTest<DineroCubit, DineroState>(
      'no copy and a server error is a failure, and retry tries again',
      setUp: () =>
          catalog.onRefresh = () async =>
              (status: CatalogRefresh.failed, value: null),
      build: build,
      act: (cubit) async {
        await cubit.ensureLoaded();
        catalog.onRefresh = () async =>
            (status: CatalogRefresh.updated, value: dineroDeEjemplo());
        await cubit.retry();
      },
      expect: () => [
        const DineroState(),
        const DineroState(status: DineroStatus.failure),
        const DineroState(),
        isA<DineroState>().having(
          (s) => s.status,
          'status',
          DineroStatus.ready,
        ),
      ],
      verify: (_) => expect(catalog.refreshes, 2),
    );

    test('opening twice at once refreshes once', () async {
      catalog.guardado = dineroDeEjemplo();
      final cubit = build();
      await Future.wait([cubit.ensureLoaded(), cubit.ensureLoaded()]);
      expect(catalog.refreshes, 1);
      await cubit.close();
    });

    test('opening Hoy again after being offline refreshes and clears the '
        'warning', () async {
      catalog.guardado = dineroDeEjemplo();
      catalog.onRefresh = () async =>
          (status: CatalogRefresh.unreachable, value: null);
      final cubit = build();
      await cubit.ensureLoaded();
      expect(cubit.state.desactualizado, isTrue);
      catalog.onRefresh = () async =>
          (status: CatalogRefresh.updated, value: dineroDeEjemplo());
      await cubit.ensureLoaded();
      expect(catalog.refreshes, 2);
      expect(cubit.state.desactualizado, isFalse);
      await cubit.close();
    });
  });

  group('today in Colombia', () {
    test('at 03:00 UTC it is still the day before in Colombia', () {
      final state = DineroState(
        status: DineroStatus.ready,
        dinero: dineroDeEjemplo(trmFecha: '2026-12-10'),
      );
      expect(state.trmDeHoy(DateTime.utc(2026, 12, 11, 3)), isTrue);
      expect(state.trmDeHoy(DateTime.utc(2026, 12, 11, 6)), isFalse);
    });

    test('a weekend TRM is today\'s on every day it covers', () {
      final state = DineroState(
        status: DineroStatus.ready,
        dinero: dineroDeEjemplo(trmFecha: '2026-12-05', trmHasta: '2026-12-07'),
      );
      expect(state.trmDeHoy(DateTime.utc(2026, 12, 4, 17)), isFalse);
      expect(state.trmDeHoy(DateTime.utc(2026, 12, 5, 17)), isTrue);
      expect(state.trmDeHoy(DateTime.utc(2026, 12, 7, 17)), isTrue);
      expect(state.trmDeHoy(DateTime.utc(2026, 12, 8, 17)), isFalse);
    });

    test('past midnight with no reload it no longer says hoy', () async {
      catalog.guardado = dineroDeEjemplo();
      final cubit = build();
      await cubit.ensureLoaded();
      expect(cubit.state.spoken(_mediodia), contains('Dólar hoy'));
      final manana = DateTime.utc(2026, 12, 11, 6);
      expect(cubit.state.trmDeHoy(manana), isFalse);
      expect(cubit.state.spoken(manana), isNot(contains('Dólar hoy')));
      await cubit.close();
    });
  });

  group('spoken', () {
    DineroState listo({
      String? trmFecha,
      bool sinTrm = false,
      bool sinTasas = false,
      bool desactualizado = false,
    }) => DineroState(
      status: DineroStatus.ready,
      dinero: dineroDeEjemplo(
        trmFecha: trmFecha,
        sinTrm: sinTrm,
        sinTasas: sinTasas,
      ),
      desactualizado: desactualizado,
    );

    test("today's TRM and the usura", () {
      expect(
        listo().spoken(_mediodia),
        'Dinero hoy. Dólar hoy, TRM: 3.486 pesos con 37 centavos. '
        'Tasa de usura para consumo y ordinario: 29,27 por ciento, '
        'del 1 de diciembre de 2026 al 31 de diciembre de 2026. '
        'Fuente: Superintendencia Financiera de Colombia - TRM y '
        'Superintendencia Financiera de Colombia - Interés bancario '
        'corriente.',
      );
    });

    test('an old TRM says its date and never "hoy"', () {
      final spoken = listo(trmFecha: '2026-12-09').spoken(_mediodia);
      expect(
        spoken,
        contains(
          'Dólar, TRM del 9 de diciembre de 2026, no la de hoy: '
          '3.486 pesos con 37 centavos.',
        ),
      );
      expect(spoken, isNot(contains('Dólar hoy')));
    });

    test('missing parts say they are not available', () {
      final spoken = listo(sinTrm: true, sinTasas: true).spoken(_mediodia);
      expect(spoken, contains('Dólar, TRM: no disponible por ahora.'));
      expect(spoken, contains('Tasa de usura: no disponible por ahora.'));
    });

    test('a saved copy says when it was saved', () {
      expect(
        listo(desactualizado: true).spoken(_mediodia),
        endsWith(
          'No pudimos actualizar. Estos son los datos guardados el '
          '10 de diciembre de 2026.',
        ),
      );
    });

    test('loading, offline and failure read their message', () {
      expect(
        const DineroState().spoken(_mediodia),
        '$dineroTitle. $dineroLoadingMessage',
      );
      expect(
        const DineroState(status: DineroStatus.offline).spoken(_mediodia),
        '$dineroTitle. $dineroOfflineMessage',
      );
      expect(
        const DineroState(status: DineroStatus.failure).spoken(_mediodia),
        '$dineroTitle. $dineroFailureMessage',
      );
    });
  });
}
