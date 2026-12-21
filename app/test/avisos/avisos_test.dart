import 'package:flutter_test/flutter_test.dart';
import 'package:mirador/src/avisos/avisos.dart';
import 'package:mirador/src/medicinas/recordatorios.dart';
import 'package:mirador/src/quejas/mis_quejas.dart';
import 'package:mirador/src/quejas/queja_tema.dart';

final _queja = QuejaEnviada(
  id: 1,
  tema: QuejaTema.salud,
  radicacion: DateTime(2026, 11, 20),
  entidad: 'Sanitas',
);

const _recordatorio = Recordatorio(
  id: 1,
  medicina: 'Acetaminofén',
  horas: [HoraDelDia(20, 0)],
);

AvisosDelDia _con(DateTime hoy, {bool recordatorio = true}) => construirAvisos(
  recordatorios: [if (recordatorio) _recordatorio],
  quejas: [_queja],
  hoy: hoy,
);

void main() {
  test('a daily reminder is in Hoy with its hours', () {
    final avisos = _con(DateTime(2026, 12, 1));
    final hoy = avisos.de(AvisoSeccion.hoy);
    expect(hoy.single.titulo, 'Toma Acetaminofén');
    expect(hoy.single.detalle, 'Recordatorio, 8:00 p. m.');
  });

  test('a queja due in a few days is in Esta semana with the days left', () {
    final plazo = _queja.plazo;
    final avisos = _con(
      plazo.subtract(const Duration(days: 3)),
      recordatorio: false,
    );
    final semana = avisos.de(AvisoSeccion.estaSemana).single;
    expect(semana.titulo, 'Sanitas debe responderte');
    expect(semana.detalle, startsWith('Antes del '));
    expect(semana.cuando, matches(RegExp(r'^\d+ días?$')));
    expect(avisos.alDia, isFalse);
  });

  test('a queja due today is in Hoy', () {
    final avisos = _con(_queja.plazo, recordatorio: false);
    expect(avisos.de(AvisoSeccion.hoy).single.detalle, 'Hoy se vence el plazo');
    expect(avisos.hayUrgentes, isTrue);
  });

  test('an overdue queja is in Antes and counts as urgent', () {
    final avisos = _con(
      _queja.plazo.add(const Duration(days: 2)),
      recordatorio: false,
    );
    final antes = avisos.de(AvisoSeccion.antes).single;
    expect(antes.cuando, 'Hace 2 días');
    expect(antes.vencido, isTrue);
    expect(avisos.hayUrgentes, isTrue);
  });

  test('a queja with weeks left is not an aviso yet', () {
    final avisos = _con(DateTime(2026, 11, 20), recordatorio: false);
    expect(avisos.vacio, isTrue);
    expect(avisos.hayUrgentes, isFalse);
  });

  test('nothing saved means todo al día', () {
    final avisos = construirAvisos(
      recordatorios: const [],
      quejas: const [],
      hoy: DateTime(2026, 12, 1),
    );
    expect(avisos.vacio, isTrue);
    expect(avisos.alDia, isTrue);
  });
}
