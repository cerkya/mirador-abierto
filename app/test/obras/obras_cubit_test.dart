import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mirador/src/obras/obra.dart';
import 'package:mirador/src/obras/obra_seguida.dart';
import 'package:mirador/src/obras/obras_api.dart';
import 'package:mirador/src/obras/obras_copy.dart';
import 'package:mirador/src/obras/obras_cubit.dart';
import 'package:mirador/src/obras/obras_state.dart';
import 'package:mirador/src/obras/plata.dart';

import 'fakes.dart';

void main() {
  late FakeObrasApi api;
  late MemoryObrasSeguidasStore store;

  setUp(() {
    api = FakeObrasApi();
    store = MemoryObrasSeguidasStore();
  });

  group('cargar', () {
    const viejo = Obra(
      id: 'CO1.PCCNTR.1',
      objeto: 'PUENTE',
      estado: 'Aprobado',
      valor: 1000000,
      pagado: 0,
      fin: '2026-10-15',
    );

    blocTest<ObrasCubit, ObrasState>(
      'refreshes followed works and keeps what changed until it is seen',
      setUp: () {
        store.obras = [
          const ObraSeguida.nueva(colegio),
          const ObraSeguida.nueva(viejo),
        ];
        api.onRefrescar = (_) async => [puente, colegio];
      },
      build: () => ObrasCubit(api, store),
      act: (c) => c.cargar(),
      expect: () => [
        const ObrasState(
          seguidas: [ObraSeguida.nueva(colegio), ObraSeguida.nueva(viejo)],
        ),
        const ObrasState(
          seguidas: [
            ObraSeguida(actual: puente, vista: viejo),
            ObraSeguida.nueva(colegio),
          ],
        ),
      ],
      verify: (_) {
        expect(api.refrescadas, [
          ['CO1.PCCNTR.2', 'CO1.PCCNTR.1'],
        ]);
        expect(
          store.obras.first,
          const ObraSeguida(actual: puente, vista: viejo),
        );
        expect(store.obras.first.cambios, [
          'Estado: antes «Aprobado», ahora «En ejecución».',
          r'Pagado: antes $0, ahora $250.000.',
          'Fecha de fin: antes 15 oct. 2026, ahora 15 dic. 2026.',
        ]);
      },
    );

    blocTest<ObrasCubit, ObrasState>(
      'marks the changes of a work as seen',
      setUp: () => store.obras = [
        const ObraSeguida.nueva(colegio),
        const ObraSeguida(actual: puente, vista: viejo),
      ],
      build: () => ObrasCubit(api, store),
      act: (c) async {
        await c.cargar();
        await c.visto(c.state.seguidas.first);
      },
      skip: 1,
      expect: () => [
        const ObrasState(
          seguidas: [ObraSeguida.nueva(puente), ObraSeguida.nueva(colegio)],
        ),
      ],
      verify: (_) =>
          expect(store.obras.every((s) => s.cambios.isEmpty), isTrue),
    );

    blocTest<ObrasCubit, ObrasState>(
      'keeps the saved state when the refresh fails',
      setUp: () {
        store.obras = [const ObraSeguida.nueva(viejo)];
        api.onRefrescar = (_) async => throw const ObrasOffline();
      },
      build: () => ObrasCubit(api, store),
      act: (c) => c.cargar(),
      expect: () => [
        const ObrasState(seguidas: [ObraSeguida.nueva(viejo)]),
        const ObrasState(
          seguidas: [ObraSeguida.nueva(viejo)],
          aviso: obrasRefrescoFallidoMessage,
        ),
      ],
      verify: (_) => expect(store.obras, [const ObraSeguida.nueva(viejo)]),
    );

    blocTest<ObrasCubit, ObrasState>(
      'asks nothing of the server when nothing is followed',
      build: () => ObrasCubit(api, store),
      act: (c) => c.cargar(),
      expect: () => [const ObrasState()],
      verify: (_) => expect(api.refrescadas, isEmpty),
    );
  });

  group('buscar', () {
    blocTest<ObrasCubit, ObrasState>(
      'lists the works of a town',
      setUp: () => api.onBuscar = (_, _) async => [puente, colegio],
      build: () => ObrasCubit(api, store),
      act: (c) => c.buscar('  Ibagué ', palabra: ' '),
      expect: () => [
        const ObrasState(status: ObrasStatus.buscando, ciudad: 'Ibagué'),
        const ObrasState(
          status: ObrasStatus.resultados,
          ciudad: 'Ibagué',
          resultados: [puente, colegio],
        ),
      ],
      verify: (_) => expect(api.buscadas, [('Ibagué', '')]),
    );

    blocTest<ObrasCubit, ObrasState>(
      'says when a town has no works',
      build: () => ObrasCubit(api, store),
      act: (c) => c.buscar('Ibagué', palabra: 'puente'),
      expect: () => [
        const ObrasState(status: ObrasStatus.buscando, ciudad: 'Ibagué'),
        const ObrasState(status: ObrasStatus.vacio, ciudad: 'Ibagué'),
      ],
      verify: (_) => expect(api.buscadas, [('Ibagué', 'puente')]),
    );

    blocTest<ObrasCubit, ObrasState>(
      'asks for three letters of the town and of the word',
      build: () => ObrasCubit(api, store),
      act: (c) async {
        await c.buscar('Ib');
        await c.buscar('Ibagué', palabra: 'v1');
      },
      expect: () => [
        const ObrasState(aviso: obrasCiudadCortaMessage),
        const ObrasState(aviso: obrasPalabraCortaMessage),
      ],
      verify: (_) => expect(api.buscadas, isEmpty),
    );

    blocTest<ObrasCubit, ObrasState>(
      'tells offline apart from a server error',
      build: () => ObrasCubit(api, store),
      act: (c) async {
        api.onBuscar = (_, _) async => throw const ObrasOffline();
        await c.buscar('Cali');
        api.onBuscar = (_, _) async => throw const ObrasServerError();
        await c.buscar('Cali');
      },
      skip: 1,
      expect: () => [
        const ObrasState(status: ObrasStatus.offline, ciudad: 'Cali'),
        const ObrasState(status: ObrasStatus.buscando, ciudad: 'Cali'),
        const ObrasState(status: ObrasStatus.failure, ciudad: 'Cali'),
      ],
    );
  });

  group('plata', () {
    blocTest<ObrasCubit, ObrasState>(
      'asks both at once and shows them together',
      setUp: () {
        api.onBuscar = (_, _) async => [puente];
        api.onPlata = (_) async => plataIbague;
      },
      build: () => ObrasCubit(api, store),
      act: (c) => c.buscar('Ibagué'),
      expect: () => [
        const ObrasState(status: ObrasStatus.buscando, ciudad: 'Ibagué'),
        const ObrasState(
          status: ObrasStatus.resultados,
          ciudad: 'Ibagué',
          resultados: [puente],
          plata: plataIbague,
        ),
      ],
      verify: (_) => expect(api.platas, ['Ibagué']),
    );

    test('starts the plata request before the works answer', () async {
      final obras = Completer<List<Obra>>();
      api.onBuscar = (_, _) => obras.future;
      api.onPlata = (_) async => plataIbague;
      final cubit = ObrasCubit(api, store);
      final fin = cubit.buscar('Ibagué');
      await Future<void>.delayed(Duration.zero);
      expect(api.platas, ['Ibagué']);
      obras.complete([puente]);
      await fin;
      expect(cubit.state.plata, plataIbague);
      await cubit.close();
    });

    blocTest<ObrasCubit, ObrasState>(
      'keeps the works when the plata fails',
      setUp: () {
        api.onBuscar = (_, _) async => [puente];
        api.onPlata = (_) async => throw const ObrasServerError();
      },
      build: () => ObrasCubit(api, store),
      act: (c) => c.buscar('Ibagué'),
      skip: 1,
      expect: () => [
        const ObrasState(
          status: ObrasStatus.resultados,
          ciudad: 'Ibagué',
          resultados: [puente],
          plataFallo: true,
        ),
      ],
    );

    blocTest<ObrasCubit, ObrasState>(
      'keeps the plata when the works fail offline',
      setUp: () {
        api.onBuscar = (_, _) async => throw const ObrasOffline();
        api.onPlata = (_) async => throw const ObrasOffline();
      },
      build: () => ObrasCubit(api, store),
      act: (c) => c.buscar('Ibagué'),
      skip: 1,
      expect: () => [
        const ObrasState(status: ObrasStatus.offline, ciudad: 'Ibagué'),
      ],
    );

    blocTest<ObrasCubit, ObrasState>(
      'clears the last plata when a new search starts and finds none',
      setUp: () =>
          api.onPlata = (c) async => c == 'Ibagué' ? plataIbague : null,
      build: () => ObrasCubit(api, store),
      act: (c) async {
        await c.buscar('Ibagué');
        await c.buscar('Cali');
      },
      verify: (c) {
        expect(c.state.plata, isNull);
        expect(c.state.plataFallo, isFalse);
        expect(api.platas, ['Ibagué', 'Cali']);
      },
    );

    blocTest<ObrasCubit, ObrasState>(
      'searches again with another town and keeps the word',
      setUp: () {
        api.onBuscar = (_, _) async => [puente];
        api.onPlata = (c) async => c == 'Ibagué' ? plataIbague : null;
      },
      build: () => ObrasCubit(api, store),
      act: (c) async {
        await c.buscar('Ibagué', palabra: 'puente');
        await c.buscar(c.state.plata!.otras.first, palabra: 'puente');
      },
      verify: (c) {
        expect(api.buscadas, [
          ('Ibagué', 'puente'),
          ('Ibagué rural', 'puente'),
        ]);
        expect(api.platas, ['Ibagué', 'Ibagué rural']);
        expect(c.state.ciudad, 'Ibagué rural');
      },
    );

    blocTest<ObrasCubit, ObrasState>(
      'does not drop the plata when following a work',
      setUp: () => api.onPlata = (_) async => plataIbague,
      build: () => ObrasCubit(api, store),
      act: (c) async {
        await c.buscar('Ibagué');
        await c.seguir(puente);
      },
      verify: (c) => expect(c.state.plata, plataIbague),
    );

    test('does not emit after the cubit closes', () async {
      final plata = Completer<Plata?>();
      api.onPlata = (_) => plata.future;
      final cubit = ObrasCubit(api, store);
      final fin = cubit.buscar('Ibagué');
      await cubit.close();
      plata.complete(plataIbague);
      await fin;
    });
  });

  test('reads the plata before the works', () {
    const state = ObrasState(
      status: ObrasStatus.resultados,
      ciudad: 'Ibagué',
      resultados: [colegio],
      plata: plataIbague,
    );
    expect(
      state.spoken,
      startsWith(
        'Obras públicas. ${plataSpoken(plataIbague)} Encontramos 1 obra.',
      ),
    );
  });

  test('reads that the plata did not come', () {
    const state = ObrasState(
      status: ObrasStatus.resultados,
      ciudad: 'Ibagué',
      resultados: [colegio],
      plataFallo: true,
    );
    expect(
      state.spoken,
      startsWith('Obras públicas. $plataFalloMessage Encontramos 1 obra.'),
    );
  });

  blocTest<ObrasCubit, ObrasState>(
    'follows and unfollows a work on the phone',
    build: () => ObrasCubit(api, store),
    act: (c) async {
      await c.seguir(puente);
      await c.seguir(puente);
      await c.seguir(colegio);
      await c.dejar(puente);
    },
    expect: () => [
      const ObrasState(
        seguidas: [ObraSeguida.nueva(puente)],
        aviso: obraSeguidaMessage,
      ),
      const ObrasState(
        seguidas: [ObraSeguida.nueva(colegio), ObraSeguida.nueva(puente)],
        aviso: obraSeguidaMessage,
      ),
      const ObrasState(
        seguidas: [ObraSeguida.nueva(colegio)],
        aviso: obraDejadaMessage,
      ),
    ],
    verify: (_) {
      expect(store.obras, [const ObraSeguida.nueva(colegio)]);
      expect(api.refrescadas, isEmpty);
    },
  );

  test('reads the first results aloud', () {
    const state = ObrasState(
      status: ObrasStatus.resultados,
      ciudad: 'Ibagué',
      resultados: [colegio],
    );
    expect(
      state.spoken,
      'Obras públicas. Encontramos 1 obra. '
      'MEJORAMIENTO DEL COLEGIO SAN SIMÓN. Ibagué, Tolima. Estado: Modificado.',
    );
  });
}
