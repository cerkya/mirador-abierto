import 'dart:convert';

import 'package:equatable/equatable.dart';

/// The kind of bus a route is, from the colour the feed gives it.
enum Servicio {
  troncal('troncal', 'TransMilenio'),
  zonal('zonal', 'SITP'),
  alimentador('alimentador', 'Alimentador');

  const Servicio(this.codigo, this.nombre);

  final String codigo;

  /// The word that follows the route pill.
  final String nombre;
}

/// Why the server found no option to show.
enum RutasMotivo {
  sinRuta('sin_ruta'),
  sinServicio('sin_servicio'),
  aPie('a_pie'),
  fueraDeCobertura('fuera_de_cobertura');

  const RutasMotivo(this.codigo);

  final String codigo;
}

/// What a stop the feed gave no name is called.
const paradaSinNombre = 'el paradero';

/// A stop on a trip: its catalogue [id] when the server could map it back,
/// its [nombre], and the scheduled [hora] when a bus is boarded or left.
class ParadaRuta extends Equatable {
  const ParadaRuta({required this.nombre, this.id, this.hora});

  final String? id;
  final String nombre;
  final DateTime? hora;

  @override
  List<Object?> get props => [id, nombre, hora];
}

/// One leg of a trip.
sealed class Tramo extends Equatable {
  const Tramo();
}

/// A walk of [minutos] to [hasta].
class TramoCaminar extends Tramo {
  const TramoCaminar({required this.minutos, required this.hasta, this.metros});

  final int minutos;
  final int? metros;
  final ParadaRuta hasta;

  @override
  List<Object?> get props => [minutos, metros, hasta];
}

/// A bus ride on [ruta] from [sube] to [baja], [paradas] stops later.
class TramoBus extends Tramo {
  const TramoBus({
    required this.ruta,
    required this.sube,
    required this.baja,
    required this.paradas,
    this.servicio,
    this.hacia,
  });

  /// The route code; empty when the feed has none.
  final String ruta;
  final Servicio? servicio;

  /// Where the bus goes, or null when the feed does not say.
  final String? hacia;
  final ParadaRuta sube;
  final ParadaRuta baja;
  final int paradas;

  DateTime get horaSube => sube.hora!;
  DateTime get horaBaja => baja.hora!;

  @override
  List<Object?> get props => [ruta, servicio, hacia, sube, baja, paradas];
}

/// One way to make the trip, as the timetable has it.
class RutaOpcion extends Equatable {
  const RutaOpcion({
    required this.sale,
    required this.llega,
    required this.transbordos,
    required this.caminata,
    required this.tramos,
  });

  final DateTime sale;
  final DateTime llega;
  final int transbordos;
  final int caminata;
  final List<Tramo> tramos;

  /// The bus legs, in order.
  List<TramoBus> get buses => [
    for (final t in tramos)
      if (t is TramoBus) t,
  ];

  @override
  List<Object?> get props => [sale, llega, transbordos, caminata, tramos];
}

/// The `GET /v1/rutas` answer: the options, or why there are none.
class RutasRespuesta extends Equatable {
  const RutasRespuesta({required this.opciones, this.motivo});

  final List<RutaOpcion> opciones;
  final RutasMotivo? motivo;

  @override
  List<Object?> get props => [opciones, motivo];
}

/// Reads the `GET /v1/rutas` body. Options it cannot read are skipped; an
/// answer with no readable option and no known `motivo` throws a
/// [FormatException].
RutasRespuesta parseRutas(String body) {
  final json = jsonDecode(body);
  if (json is! Map || json['opciones'] is! List) {
    throw const FormatException('not a routes answer');
  }
  final opciones = [for (final raw in json['opciones'] as List) ?_opcion(raw)]
    ..sort((a, b) => a.llega.compareTo(b.llega));
  final motivo = RutasMotivo.values
      .where((m) => m.codigo == json['motivo'])
      .firstOrNull;
  if (opciones.isEmpty && motivo == null) {
    throw const FormatException('no options and no reason');
  }
  return RutasRespuesta(
    opciones: opciones,
    motivo: opciones.isEmpty ? motivo : null,
  );
}

RutaOpcion? _opcion(Object? raw) {
  if (raw is! Map) return null;
  final sale = _hora(raw['sale']);
  final llega = _hora(raw['llega']);
  final transbordos = raw['transbordos'];
  final caminata = raw['caminata'];
  final tramosRaw = raw['tramos'];
  if (sale == null || llega == null) return null;
  if (transbordos is! int || caminata is! int || tramosRaw is! List) {
    return null;
  }
  final tramos = <Tramo>[];
  for (final t in tramosRaw) {
    final tramo = _tramo(t);
    if (tramo == null) return null;
    tramos.add(tramo);
  }
  if (tramos.isEmpty) return null;
  return RutaOpcion(
    sale: sale,
    llega: llega,
    transbordos: transbordos,
    caminata: caminata,
    tramos: tramos,
  );
}

Tramo? _tramo(Object? raw) {
  if (raw is! Map) return null;
  switch (raw['tipo']) {
    case 'caminar':
      final minutos = raw['minutos'];
      final metros = raw['metros'];
      final hasta = _parada(raw['hasta']);
      if (minutos is! int || hasta == null) return null;
      return TramoCaminar(
        minutos: minutos,
        metros: metros is int ? metros : null,
        hasta: hasta,
      );
    case 'bus':
      final ruta = raw['ruta'];
      final hacia = raw['hacia'];
      final paradas = raw['paradas'];
      final sube = _parada(raw['sube'], conHora: true);
      final baja = _parada(raw['baja'], conHora: true);
      if (ruta is! String || paradas is! int) return null;
      if (sube == null || baja == null) return null;
      return TramoBus(
        ruta: ruta.trim(),
        servicio: Servicio.values
            .where((s) => s.codigo == raw['servicio'])
            .firstOrNull,
        hacia: hacia is String && hacia.trim().isNotEmpty ? hacia.trim() : null,
        sube: sube,
        baja: baja,
        paradas: paradas,
      );
  }
  return null;
}

ParadaRuta? _parada(Object? raw, {bool conHora = false}) {
  if (raw is! Map) return null;
  final nombre = raw['nombre'];
  if (nombre is! String) return null;
  final id = raw['id'];
  final hora = _hora(raw['hora']);
  if (conHora && hora == null) return null;
  return ParadaRuta(
    id: id is String && id.isNotEmpty ? id : null,
    nombre: nombre.trim().isEmpty ? paradaSinNombre : nombre.trim(),
    hora: hora,
  );
}

DateTime? _hora(Object? raw) =>
    raw is String ? DateTime.tryParse(raw)?.toUtc() : null;
