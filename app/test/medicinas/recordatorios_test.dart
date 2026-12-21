import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mirador/src/medicinas/local_avisador.dart';
import 'package:mirador/src/medicinas/recordatorios.dart';
import 'package:mirador/src/medicinas/recordatorios_cubit.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import 'fixtures.dart';

void main() {
  const ocho = HoraDelDia(8, 0);
  const ochoNoche = HoraDelDia(20, 0);
  const mediodia = HoraDelDia(12, 0);

  group('times', () {
    test('read the Colombian way', () {
      expect(ocho.etiqueta, '8:00 a. m.');
      expect(mediodia.etiqueta, '12:00 m.');
      expect(ochoNoche.etiqueta, '8:00 p. m.');
      expect(const HoraDelDia(0, 30).etiqueta, '12:30 a. m.');
    });

    test('join as prose', () {
      expect(unirHoras([ocho]), '8:00 a. m.');
      expect(unirHoras([ocho, ochoNoche]), '8:00 a. m. y 8:00 p. m.');
      expect(
        unirHoras([ocho, mediodia, ochoNoche]),
        '8:00 a. m., 12:00 m. y 8:00 p. m.',
      );
    });

    test('the next time is today when it has not passed, else tomorrow', () {
      tz_data.initializeTimeZones();
      final bogota = tz.getLocation('America/Bogota');
      final morning = tz.TZDateTime(bogota, 2026, 11, 30, 7, 59);
      expect(
        siguienteHora(ocho, morning),
        tz.TZDateTime(bogota, 2026, 11, 30, 8),
      );
      final late = tz.TZDateTime(bogota, 2026, 12, 31, 8);
      expect(siguienteHora(ocho, late), tz.TZDateTime(bogota, 2027, 1, 1, 8));
    });
  });

  group('a one-off reminder', () {
    test('rings at its wall-clock time in Bogotá, never in the past', () {
      tz_data.initializeTimeZones();
      final bogota = tz.getLocation('America/Bogota');
      final now = tz.TZDateTime(bogota, 2026, 12, 21, 9, 30);
      expect(
        momentoDelAviso(DateTime(2026, 12, 22, 9), now),
        tz.TZDateTime(bogota, 2026, 12, 22, 9),
      );
      expect(momentoDelAviso(DateTime(2026, 12, 21, 9), now), isNull);
    });
  });

  group('the file on the phone', () {
    late Directory dir;
    late FakeBackupExclusion backup;

    setUp(() {
      dir = Directory.systemTemp.createTempSync('mirador-recordatorios-');
      backup = FakeBackupExclusion();
    });
    tearDown(() => dir.deleteSync(recursive: true));

    test(
      'keeps only the medicine name and the times, out of backups',
      () async {
        final store = FileRecordatoriosStore(
          directory: Directory('${dir.path}/recordatorios'),
          backup: backup,
        );
        const r = Recordatorio(id: 1, medicina: 'LOSARTÁN', horas: [ocho]);
        await store.guardar([r]);

        final raw = File('${dir.path}/recordatorios/recordatorios.json');
        expect(jsonDecode(raw.readAsStringSync()), [
          {
            'id': 1,
            'medicina': 'LOSARTÁN',
            'horas': [
              [8, 0],
            ],
          },
        ]);
        expect(backup.excluded, [raw.path]);
        expect(await store.leer(), [r]);
      },
    );

    test('a missing or broken file reads as no reminders', () async {
      final store = FileRecordatoriosStore(directory: dir, backup: backup);
      expect(await store.leer(), isEmpty);
      File('${dir.path}/recordatorios.json').writeAsStringSync('{nope');
      expect(await store.leer(), isEmpty);
    });
  });

  group('setting reminders', () {
    late FakeAvisador avisador;
    late MemoryRecordatoriosStore store;
    late RecordatoriosCubit cubit;

    setUp(() {
      avisador = FakeAvisador();
      store = MemoryRecordatoriosStore();
      cubit = RecordatoriosCubit(store, avisador);
    });

    test('a new reminder is scheduled, saved and confirmed', () async {
      expect(await cubit.guardar('LOSARTÁN', [ochoNoche, ocho]), isTrue);
      const expected = Recordatorio(
        id: 1,
        medicina: 'LOSARTÁN',
        horas: [ocho, ochoNoche],
      );
      expect(avisador.programados, [expected]);
      expect(store.items, [expected]);
      expect(cubit.state.items, [expected]);
      expect(
        cubit.state.aviso,
        'Listo. Te avisamos todos los días: 8:00 a. m. y 8:00 p. m.',
      );
      expect(expected.avisos, [10, 11]);
    });

    test('without notification permission nothing is saved', () async {
      avisador.permiso = false;
      expect(await cubit.guardar('LOSARTÁN', [ocho]), isFalse);
      expect(avisador.programados, isEmpty);
      expect(store.items, isEmpty);
      expect(cubit.state.aviso, recordatorioSinPermisoMessage);
    });

    test('setting it again replaces the old times', () async {
      await cubit.guardar('LOSARTÁN', [ocho]);
      await cubit.guardar('ACETAMINOFÉN', [mediodia]);
      await cubit.guardar('LOSARTÁN', [ochoNoche]);
      expect(avisador.cancelados.single.horas, [ocho]);
      expect(store.items, const [
        Recordatorio(id: 2, medicina: 'ACETAMINOFÉN', horas: [mediodia]),
        Recordatorio(id: 1, medicina: 'LOSARTÁN', horas: [ochoNoche]),
      ]);
    });

    test('removing one cancels its notifications and forgets it', () async {
      await cubit.guardar('LOSARTÁN', [ocho]);
      final r = cubit.state.items.single;
      await cubit.quitar(r);
      expect(avisador.cancelados, [r]);
      expect(store.items, isEmpty);
      expect(cubit.state, const RecordatoriosState());
    });

    test('no times means nothing to save', () async {
      expect(await cubit.guardar('LOSARTÁN', []), isFalse);
      expect(avisador.programados, isEmpty);
    });

    test('loading reads what the phone kept', () async {
      store.items = const [
        Recordatorio(id: 3, medicina: 'X', horas: [ocho]),
      ];
      await cubit.cargar();
      expect(cubit.state.items.single.id, 3);
    });
  });

  group('exact time', () {
    late FakeAvisador avisador;
    late RecordatoriosCubit cubit;

    setUp(() {
      avisador = FakeAvisador()..exacta = false;
      cubit = RecordatoriosCubit(MemoryRecordatoriosStore(), avisador);
    });

    test(
      'a phone without exact alarms says the reminder may be late',
      () async {
        await cubit.guardar('LOSARTÁN', [ocho]);
        expect(cubit.state.exacta, isFalse);
      },
    );

    test('allowing exact alarms sets every reminder again', () async {
      await cubit.guardar('LOSARTÁN', [ocho]);
      avisador.concedeExacta = true;
      await cubit.activarHoraExacta();
      expect(cubit.state.exacta, isTrue);
      expect(avisador.cancelados, hasLength(1));
      expect(avisador.programados, hasLength(2));
    });

    test('declining keeps the warning and changes nothing', () async {
      await cubit.guardar('LOSARTÁN', [ocho]);
      await cubit.activarHoraExacta();
      expect(cubit.state.exacta, isFalse);
      expect(avisador.programados, hasLength(1));
    });
  });

  group('the lock screen text', () {
    const recordatorio = Recordatorio(
      id: 1,
      medicina: 'Losartán',
      horas: [HoraDelDia(8, 0)],
    );

    test('on iOS never names the medicine', () {
      expect(
        cuerpoDelAviso(recordatorio, ocho, TargetPlatform.iOS),
        'Es hora de tu medicina',
      );
    });

    test('on Android names the medicine and the time', () {
      expect(
        cuerpoDelAviso(recordatorio, ocho, TargetPlatform.android),
        'Losartán · 8:00 a. m.',
      );
    });
  });
}
