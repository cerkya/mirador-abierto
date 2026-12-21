import 'dart:io';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mirador/src/medicinas/recordatorios.dart';
import 'package:mirador/src/quejas/mis_quejas.dart';
import 'package:mirador/src/quejas/mis_quejas_cubit.dart';
import 'package:mirador/src/quejas/peticion.dart';
import 'package:mirador/src/quejas/queja_tema.dart';

import '../medicinas/fixtures.dart';
import 'mis_quejas_fakes.dart';

final hoy = DateTime(2026, 11, 27);

final eps = QuejaEnviada(
  id: 1,
  tema: QuejaTema.salud,
  radicacion: DateTime(2026, 11, 27),
  entidad: 'Sanitas',
  radicado: '2026-123456',
);

final banco = QuejaEnviada(
  id: 2,
  tema: QuejaTema.banco,
  radicacion: DateTime(2026, 10, 1),
);

void main() {
  group('QuejaEnviada', () {
    test('has 15 business days to be answered, holidays aside', () {
      expect(eps.plazo, DateTime(2026, 12, 21));
      expect(eps.destino, 'Sanitas');
      expect(banco.destino, 'el banco o su defensor del consumidor financiero');
    });

    test('round-trips through JSON with only the tracking fields', () {
      expect(eps.toJson(), {
        'id': 1,
        'tema': 'salud',
        'radicacion': '2026-11-27',
        'entidad': 'Sanitas',
        'radicado': '2026-123456',
      });
      expect(QuejaEnviada.tryFromJson(eps.toJson()), eps);
      expect(QuejaEnviada.tryFromJson(banco.toJson()), banco);
    });

    test('skips entries it cannot read', () {
      expect(QuejaEnviada.tryFromJson({'id': 1, 'tema': 'x'}), isNull);
      expect(
        QuejaEnviada.tryFromJson({'id': 1, 'tema': 'salud', 'radicacion': 'x'}),
        isNull,
      );
      expect(QuejaEnviada.tryFromJson([]), isNull);
    });
  });

  test('says how much of the deadline is left', () {
    String restante(DateTime plazo) =>
        plazoRestante(hoy: hoy, plazo: plazo, vigilante: 'Supersalud');
    expect(restante(DateTime(2026, 12, 21)), 'Quedan 15 días hábiles.');
    expect(restante(DateTime(2026, 11, 30)), 'Queda 1 día hábil.');
    expect(restante(hoy), 'Hoy se vence el plazo.');
    expect(
      restante(DateTime(2026, 11, 26)),
      'El plazo ya se venció. Si no te respondieron, ve a la Supersalud.',
    );
  });

  group('FileMisQuejasStore', () {
    late Directory dir;

    setUp(() => dir = Directory.systemTemp.createTempSync('quejas'));
    tearDown(() => dir.deleteSync(recursive: true));

    test('keeps the filed petitions in a file left out of backups', () async {
      final backup = FakeBackupExclusion();
      final store = FileMisQuejasStore(
        directory: Directory('${dir.path}/quejas'),
        backup: backup,
      );
      expect(await store.leer(), isEmpty);
      await store.guardar([eps, banco]);
      expect(await store.leer(), [eps, banco]);
      expect(backup.excluded, ['${dir.path}/quejas/enviadas.json']);
      File('${dir.path}/quejas/enviadas.json').writeAsStringSync('[{');
      expect(await store.leer(), isEmpty);
    });
  });

  group('MisQuejasCubit', () {
    late MemoryMisQuejasStore store;

    setUp(() => store = MemoryMisQuejasStore());

    blocTest<MisQuejasCubit, MisQuejasState>(
      'lists the filed petitions, the nearest deadline first',
      setUp: () => store.quejas = [eps, banco],
      build: () => MisQuejasCubit(store, () => DateTime(2026, 11, 27, 10)),
      act: (c) => c.cargar(),
      expect: () => [
        MisQuejasState(hoy: hoy, items: [banco, eps]),
      ],
    );

    blocTest<MisQuejasCubit, MisQuejasState>(
      'keeps a filed petition without blank fields',
      setUp: () => store.quejas = [banco],
      build: () => MisQuejasCubit(store, () => DateTime(2026, 11, 27, 10)),
      act: (c) async {
        await c.cargar();
        await c.guardar(
          tema: QuejaTema.salud,
          radicacion: DateTime(2026, 11, 27, 15, 30),
          entidad: '  Sanitas ',
          radicado: ' 2026-123456',
        );
        await c.guardar(tema: QuejaTema.telecom, radicacion: hoy);
      },
      skip: 1,
      expect: () => [
        MisQuejasState(
          hoy: hoy,
          items: [banco, eps.copyWithId(3)],
          aviso: quejaGuardadaMessage,
        ),
        MisQuejasState(
          hoy: hoy,
          items: [
            banco,
            eps.copyWithId(3),
            QuejaEnviada(id: 4, tema: QuejaTema.telecom, radicacion: hoy),
          ],
          aviso: quejaGuardadaMessage,
        ),
      ],
      verify: (_) => expect(store.quejas, hasLength(3)),
    );

    group('the deadline reminder', () {
      late FakeAvisador avisador;
      setUp(() => avisador = FakeAvisador());

      MisQuejasCubit build() =>
          MisQuejasCubit(store, () => DateTime(2026, 11, 27, 10), avisador);

      test(
        'rings once at 9 a. m. on the deadline, with no personal data',
        () async {
          final c = build();
          await c.guardar(
            tema: QuejaTema.salud,
            radicacion: hoy,
            entidad: 'Sanitas',
          );
          final aviso = avisador.unicos.single;
          expect(aviso.id, quejaAvisoId(1));
          expect(aviso.cuando, DateTime(2026, 12, 21, 9));
          expect(aviso.titulo, quejaAvisoTitulo);
          expect(aviso.cuerpo, quejaAvisoCuerpo);
          expect(c.state.aviso, quejaGuardadaMessage);
          await c.close();
        },
      );

      test('a deadline already past schedules nothing', () async {
        final c = build();
        await c.guardar(
          tema: QuejaTema.banco,
          radicacion: DateTime(2026, 10, 1),
        );
        expect(store.quejas, hasLength(1));
        expect(avisador.unicos, isEmpty);
        await c.close();
      });

      test('without permission it saves and says how to allow it', () async {
        avisador.permiso = false;
        final c = build();
        await c.guardar(tema: QuejaTema.salud, radicacion: hoy);
        expect(store.quejas, hasLength(1));
        expect(avisador.unicos, isEmpty);
        expect(c.state.aviso, '$quejaGuardadaMessage $quejaSinPermisoMessage');
        await c.close();
      });

      test('a failing notification plugin never loses the queja', () async {
        final c = MisQuejasCubit(
          store,
          () => DateTime(2026, 11, 27, 10),
          _Roto(),
        );
        await c.guardar(tema: QuejaTema.salud, radicacion: hoy);
        expect(store.quejas, hasLength(1));
        expect(c.state.aviso, quejaGuardadaMessage);
        await c.close();
      });

      test('forgetting the queja cancels its reminder', () async {
        store.quejas = [eps];
        final c = build();
        await c.cargar();
        await c.quitar(eps);
        expect(avisador.unicosCancelados, [quejaAvisoId(1)]);
        await c.close();
      });
    });

    blocTest<MisQuejasCubit, MisQuejasState>(
      'forgets an answered petition',
      setUp: () => store.quejas = [eps, banco],
      build: () => MisQuejasCubit(store, () => DateTime(2026, 11, 27, 10)),
      act: (c) async {
        await c.cargar();
        await c.quitar(banco);
      },
      skip: 1,
      expect: () => [
        MisQuejasState(hoy: hoy, items: [eps], aviso: quejaQuitadaMessage),
      ],
      verify: (_) => expect(store.quejas, [eps]),
    );

    blocTest<MisQuejasCubit, MisQuejasState>(
      'an answered petition moves to the resolved list and stops its reminder',
      setUp: () => store.quejas = [eps, banco],
      build: () => MisQuejasCubit(store, () => DateTime(2026, 11, 27, 10)),
      act: (c) async {
        await c.cargar();
        await c.responder(banco);
      },
      skip: 1,
      expect: () => [
        MisQuejasState(
          hoy: hoy,
          items: [eps],
          respondidas: [banco.conRespuesta(hoy)],
          aviso: quejaRespondidaMessage,
        ),
      ],
      verify: (_) {
        expect(store.quejas, [banco.conRespuesta(hoy), eps]);
      },
    );

    blocTest<MisQuejasCubit, MisQuejasState>(
      'loads the resolved petitions apart from the pending ones',
      setUp: () => store.quejas = [eps, banco.conRespuesta(hoy)],
      build: () => MisQuejasCubit(store, () => DateTime(2026, 11, 27, 10)),
      act: (c) => c.cargar(),
      expect: () => [
        MisQuejasState(
          hoy: hoy,
          items: [eps],
          respondidas: [banco.conRespuesta(hoy)],
        ),
      ],
    );

    blocTest<MisQuejasCubit, MisQuejasState>(
      'forgets a resolved petition and keeps ids unique',
      setUp: () => store.quejas = [eps, banco.conRespuesta(hoy)],
      build: () => MisQuejasCubit(store, () => DateTime(2026, 11, 27, 10)),
      act: (c) async {
        await c.cargar();
        await c.quitar(banco.conRespuesta(hoy));
        await c.guardar(tema: QuejaTema.salud, radicacion: hoy);
      },
      skip: 1,
      expect: () => [
        MisQuejasState(hoy: hoy, items: [eps], aviso: quejaQuitadaMessage),
        MisQuejasState(
          hoy: hoy,
          items: [
            eps,
            QuejaEnviada(id: 2, tema: QuejaTema.salud, radicacion: hoy),
          ],
          aviso: quejaGuardadaMessage,
        ),
      ],
    );

    test('the answered date survives the JSON round trip', () {
      final resuelta = banco.conRespuesta(hoy);
      expect(resuelta.toJson()['respondida'], '2026-11-27');
      expect(QuejaEnviada.tryFromJson(resuelta.toJson()), resuelta);
      expect(banco.toJson().containsKey('respondida'), isFalse);
    });

    test('reads every petition aloud and spots the late ones', () {
      final state = MisQuejasState(hoy: hoy, items: [banco, eps]);
      expect(state.vencida(banco), isTrue);
      expect(state.vencida(eps), isFalse);
      expect(
        state.spoken,
        'Mis quejas. EPS o salud. Para Sanitas. La radicaste el 27 de '
                'noviembre de 2026. Te deben responder a más tardar el lunes 21 de '
                'diciembre de 2026. Quedan 15 días hábiles.'
            .replaceFirst('Mis quejas. ', 'Mis quejas. ${_banco(state)} '),
      );
    });
  });
}

String _banco(MisQuejasState state) =>
    'Banco, crédito o seguro. Para el banco o su defensor del consumidor '
    'financiero. ${quejaPlazoTexto(banco)} ${quejaRestanteTexto(banco, state.hoy)}';

extension on QuejaEnviada {
  QuejaEnviada copyWithId(int id) => QuejaEnviada(
    id: id,
    tema: tema,
    radicacion: radicacion,
    entidad: entidad,
    radicado: radicado,
  );
}

class _Roto extends FakeAvisador {
  @override
  Future<void> programarUnico(AvisoUnico aviso) async =>
      throw StateError('no plugin');
}
