import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mirador/src/empresas/empresa_models.dart';
import 'package:mirador/src/empresas/empresas_api.dart';
import 'package:mirador/src/empresas/revisar_cubit.dart';
import 'package:mirador/src/empresas/revisar_state.dart';

import 'fake_empresas_api.dart';

void main() {
  late FakeEmpresasApi api;

  setUp(() => api = FakeEmpresasApi());

  blocTest<RevisarCubit, RevisarState>(
    'one result goes straight to the verdict',
    build: () {
      api.onBuscar = (_) async => [bancolombia];
      api.onVerificar = (_) async => verificacionDe(Veredicto.sfc);
      return RevisarCubit(api);
    },
    act: (c) => c.search('  bancolombia '),
    expect: () => [
      const RevisarState(status: RevisarStatus.loading, query: 'bancolombia'),
      const RevisarState(
        status: RevisarStatus.loading,
        query: 'bancolombia',
        nombre: 'BANCOLOMBIA S.A.',
      ),
      RevisarState(
        status: RevisarStatus.verdict,
        query: 'bancolombia',
        nombre: 'BANCOLOMBIA S.A.',
        verificacion: verificacionDe(Veredicto.sfc),
      ),
    ],
    verify: (_) {
      expect(api.searches, ['bancolombia']);
      expect(api.verifications, ['890903938']);
    },
  );

  blocTest<RevisarCubit, RevisarState>(
    'several results show candidates and picking one loads its verdict',
    build: () {
      api.onBuscar = (_) async => [bancolombia, otraEmpresa];
      api.onVerificar = (_) async =>
          verificacionDe(Veredicto.noacc, empresa: otraEmpresa);
      return RevisarCubit(api);
    },
    act: (c) async {
      await c.search('bancolombia');
      await c.pick(otraEmpresa);
    },
    expect: () => [
      const RevisarState(status: RevisarStatus.loading, query: 'bancolombia'),
      const RevisarState(
        status: RevisarStatus.candidates,
        query: 'bancolombia',
        candidates: [bancolombia, otraEmpresa],
      ),
      const RevisarState(
        status: RevisarStatus.loading,
        query: 'bancolombia',
        nombre: 'BANCOLOMBIA SEGUROS',
      ),
      RevisarState(
        status: RevisarStatus.verdict,
        query: 'bancolombia',
        nombre: 'BANCOLOMBIA SEGUROS',
        verificacion: verificacionDe(Veredicto.noacc, empresa: otraEmpresa),
      ),
    ],
    verify: (_) => expect(api.verifications, ['900123456']),
  );

  blocTest<RevisarCubit, RevisarState>(
    'no results is the no-result state with the query',
    build: () => RevisarCubit(api),
    act: (c) => c.search('zzz'),
    expect: () => [
      const RevisarState(status: RevisarStatus.loading, query: 'zzz'),
      const RevisarState(status: RevisarStatus.noResult, query: 'zzz'),
    ],
    verify: (c) => expect(
      c.state.noResultMessage,
      'No encontramos “zzz”. Revisa cómo se escribe o busca por NIT.',
    ),
  );

  for (final cedula in [
    '52123456',
    '1020304050',
    '123',
    '52.123.456-7',
    '100000000',
    '800 12',
  ]) {
    blocTest<RevisarCubit, RevisarState>(
      'the number $cedula is refused without calling the API',
      build: () => RevisarCubit(api),
      act: (c) => c.search(cedula),
      expect: () => [
        RevisarState(status: RevisarStatus.invalid, query: cedula),
      ],
      verify: (c) {
        expect(api.searches, isEmpty);
        expect(
          c.state.invalidMessage,
          'Ese número no es un NIT de empresa. El NIT tiene 9 números y '
          'empieza por 8 o 9. No escribas tu cédula.',
        );
      },
    );
  }

  for (final (typed, sent) in [
    ('890903938', '890903938'),
    ('900123456', '900123456'),
    ('890.903.938-8', '890903938'),
    (' 900.123.456 - 7 ', '900123456'),
  ]) {
    blocTest<RevisarCubit, RevisarState>(
      'the NIT $typed is searched as $sent',
      build: () => RevisarCubit(api),
      act: (c) => c.search(typed),
      verify: (_) => expect(api.searches, [sent]),
    );
  }

  blocTest<RevisarCubit, RevisarState>(
    'a name with digits is still searched as typed',
    build: () => RevisarCubit(api),
    act: (c) => c.search('Almacenes 5 Estrellas'),
    verify: (_) => expect(api.searches, ['Almacenes 5 Estrellas']),
  );

  blocTest<RevisarCubit, RevisarState>(
    'a blank query does nothing',
    build: () => RevisarCubit(api),
    act: (c) => c.search('   '),
    expect: () => <RevisarState>[],
    verify: (_) => expect(api.searches, isEmpty),
  );

  blocTest<RevisarCubit, RevisarState>(
    'offline and server errors are different states',
    build: () => RevisarCubit(api),
    act: (c) async {
      api.onBuscar = (_) async => throw const EmpresasOffline();
      await c.search('a');
      api.onBuscar = (_) async => throw const EmpresasServerError();
      await c.search('a');
      api.onBuscar = (_) async => throw StateError('boom');
      await c.search('a');
    },
    expect: () => [
      const RevisarState(status: RevisarStatus.loading, query: 'a'),
      const RevisarState(status: RevisarStatus.offline, query: 'a'),
      const RevisarState(status: RevisarStatus.loading, query: 'a'),
      const RevisarState(status: RevisarStatus.failure, query: 'a'),
      const RevisarState(status: RevisarStatus.loading, query: 'a'),
      const RevisarState(status: RevisarStatus.failure, query: 'a'),
    ],
  );

  blocTest<RevisarCubit, RevisarState>(
    'retry repeats the failed search',
    build: () {
      api.onBuscar = (_) async => throw const EmpresasOffline();
      return RevisarCubit(api);
    },
    act: (c) async {
      await c.search('a');
      api.onBuscar = (_) async => [];
      await c.retry();
    },
    verify: (c) {
      expect(api.searches, ['a', 'a']);
      expect(c.state.status, RevisarStatus.noResult);
    },
  );

  blocTest<RevisarCubit, RevisarState>(
    'retry after a failed verdict repeats the verification',
    build: () {
      api.onVerificar = (_) async => throw const EmpresasServerError();
      return RevisarCubit(api);
    },
    act: (c) async {
      await c.pick(bancolombia);
      api.onVerificar = (_) async => verificacionDe(Veredicto.sfc);
      await c.retry();
    },
    verify: (c) {
      expect(api.verifications, ['890903938', '890903938']);
      expect(c.state.status, RevisarStatus.verdict);
    },
  );

  blocTest<RevisarCubit, RevisarState>(
    'reset returns to the empty form',
    build: () => RevisarCubit(api),
    seed: () => const RevisarState(status: RevisarStatus.noResult, query: 'x'),
    act: (c) => c.reset(),
    expect: () => [const RevisarState()],
  );

  test('a late answer after reset is ignored', () async {
    final pending = Completer<List<Empresa>>();
    api.onBuscar = (_) => pending.future;
    final cubit = RevisarCubit(api);
    final search = cubit.search('a');
    cubit.reset();
    pending.complete([bancolombia]);
    await search;
    expect(cubit.state, const RevisarState());
    expect(api.verifications, isEmpty);
    await cubit.close();
  });

  test('closing during a request emits nothing and does not throw', () async {
    final pending = Completer<List<Empresa>>();
    api.onBuscar = (_) => pending.future;
    final cubit = RevisarCubit(api);
    final states = <RevisarState>[];
    cubit.stream.listen(states.add);
    final search = cubit.search('a');
    await cubit.close();
    pending.complete([bancolombia, otraEmpresa]);
    await search;
    expect(api.verifications, isEmpty);
    expect(
      states.map((s) => s.status),
      isNot(contains(RevisarStatus.candidates)),
    );
  });

  test('closing during a verification emits no verdict', () async {
    final pending = Completer<Verificacion>();
    api.onVerificar = (_) => pending.future;
    final cubit = RevisarCubit(api);
    final pick = cubit.pick(bancolombia);
    await cubit.close();
    pending.complete(verificacionDe(Veredicto.sfc));
    await pick;
    expect(cubit.state.status, isNot(RevisarStatus.verdict));
  });

  test('closing during a failing request does not throw', () async {
    final pending = Completer<List<Empresa>>();
    api.onBuscar = (_) => pending.future;
    final cubit = RevisarCubit(api);
    final search = cubit.search('a');
    await cubit.close();
    pending.completeError(const EmpresasOffline());
    await search;
  });

  group('spoken', () {
    test('the form reads its title', () {
      expect(const RevisarState().spoken, '¿Es legal esta empresa?');
    });

    test('a verdict reads its title and body', () {
      final state = RevisarState(
        status: RevisarStatus.verdict,
        verificacion: verificacionDe(Veredicto.norenov),
      );
      expect(
        state.spoken,
        'Existe, pero no renovó su registro. '
        'Su matrícula no está al día: no la renueva hace más de un año. Pregunta por qué antes de pagarle.',
      );
    });

    test('errors read their message', () {
      expect(
        const RevisarState(status: RevisarStatus.offline).spoken,
        'Sin internet. Revisa tu conexión e intenta otra vez.',
      );
      expect(
        const RevisarState(status: RevisarStatus.failure).spoken,
        'No pudimos revisar ahora. Intenta en un rato.',
      );
    });
  });
}
