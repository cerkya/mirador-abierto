import 'package:equatable/equatable.dart';

import '../medicinas/recordatorios.dart';
import '../quejas/dias_habiles.dart';
import '../quejas/mis_quejas.dart';

enum AvisoSeccion {
  hoy('Hoy'),
  estaSemana('Esta semana'),
  antes('Antes');

  const AvisoSeccion(this.titulo);

  final String titulo;
}

enum AvisoTipo { recordatorio, queja }

const avisosSemanaDias = 7;

class Aviso extends Equatable {
  const Aviso({
    required this.tipo,
    required this.titulo,
    required this.detalle,
    required this.seccion,
    this.cuando,
    this.vencido = false,
  });

  final AvisoTipo tipo;
  final String titulo;
  final String detalle;
  final AvisoSeccion seccion;
  final String? cuando;
  final bool vencido;

  @override
  List<Object?> get props => [tipo, titulo, detalle, seccion, cuando, vencido];
}

DateTime _dia(DateTime d) => DateTime(d.year, d.month, d.day);

String _fechaSinAnio(DateTime d) =>
    fechaEnPalabras(d).replaceFirst(' de ${d.year}', '');

String _dias(int n) => n == 1 ? '1 día' : '$n días';

Aviso recordatorioAviso(Recordatorio r) => Aviso(
  tipo: AvisoTipo.recordatorio,
  titulo: 'Toma ${r.medicina}',
  detalle: 'Recordatorio, ${unirHoras(r.horas)}',
  seccion: AvisoSeccion.hoy,
);

Aviso quejaAviso(QuejaEnviada q, DateTime hoy) {
  final hoyDia = _dia(hoy);
  final plazo = _dia(q.plazo);
  final titulo = '${q.destino} debe responderte';
  if (plazo.isBefore(hoyDia)) {
    final atras = hoyDia.difference(plazo).inDays;
    return Aviso(
      tipo: AvisoTipo.queja,
      titulo: titulo,
      detalle: 'El plazo venció el ${_fechaSinAnio(plazo)}',
      seccion: AvisoSeccion.antes,
      cuando: atras == 1 ? 'Ayer' : 'Hace ${_dias(atras)}',
      vencido: true,
    );
  }
  if (plazo == hoyDia) {
    return Aviso(
      tipo: AvisoTipo.queja,
      titulo: titulo,
      detalle: 'Hoy se vence el plazo',
      seccion: AvisoSeccion.hoy,
      cuando: 'Hoy',
    );
  }
  final faltan = diasHabilesEntre(hoyDia, plazo);
  final enSemana = plazo.difference(hoyDia).inDays <= avisosSemanaDias;
  return Aviso(
    tipo: AvisoTipo.queja,
    titulo: titulo,
    detalle: 'Antes del ${_fechaSinAnio(plazo)}',
    seccion: enSemana ? AvisoSeccion.estaSemana : AvisoSeccion.antes,
    cuando: _dias(faltan),
  );
}

class AvisosDelDia extends Equatable {
  const AvisosDelDia(this.items);

  final List<Aviso> items;

  List<Aviso> de(AvisoSeccion seccion) => [
    for (final a in items)
      if (a.seccion == seccion) a,
  ];

  bool get vacio => items.isEmpty;

  bool get alDia =>
      de(AvisoSeccion.hoy).isEmpty && de(AvisoSeccion.estaSemana).isEmpty;

  bool get hayUrgentes => items.any(
    (a) => a.tipo == AvisoTipo.queja && a.seccion != AvisoSeccion.estaSemana,
  );

  @override
  List<Object?> get props => [items];
}

AvisosDelDia construirAvisos({
  required Iterable<Recordatorio> recordatorios,
  required Iterable<QuejaEnviada> quejas,
  required DateTime hoy,
}) {
  final porQueja = [
    for (final q in quejas) quejaAviso(q, hoy),
  ].where((a) => a.seccion != AvisoSeccion.antes || a.vencido);
  final items = [
    for (final r in recordatorios) recordatorioAviso(r),
    ...porQueja,
  ];
  return AvisosDelDia(items);
}
