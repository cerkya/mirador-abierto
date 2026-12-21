import 'dart:convert';
import 'dart:math' as math;

import 'package:equatable/equatable.dart';

import 'paradero.dart';

/// The copy that tells the person these are not live times.
const salidasHorarioNote = 'Son horarios, no tiempos en vivo.';

/// One route that leaves a stop, with the scheduled times and where it goes.
class RutaSalidas extends Equatable {
  const RutaSalidas({
    required this.ruta,
    required this.hacia,
    required this.salidas,
    this.color,
    this.anteriores = const [],
  });

  final String ruta;
  final String hacia;
  final String? color;
  final List<DateTime> salidas;
  final List<String> anteriores;

  @override
  List<Object?> get props => [ruta, hacia, color, salidas, anteriores];
}

enum SalidasStatus { loading, ready, offline, unavailable }

/// What is known about a stop's scheduled departures.
class SalidasParada extends Equatable {
  const SalidasParada(this.status, [this.rutas = const []]);

  final SalidasStatus status;
  final List<RutaSalidas> rutas;

  @override
  List<Object?> get props => [status, rutas];
}

/// The first departure a person walking from where they are can still catch.
class PrimerBus extends Equatable {
  const PrimerBus({
    required this.ruta,
    required this.hacia,
    required this.hora,
    required this.parada,
    this.minutosCaminando,
    this.anteriores = const [],
  });

  final String ruta;
  final String hacia;
  final DateTime hora;
  final Paradero parada;
  final int? minutosCaminando;
  final List<String> anteriores;

  @override
  List<Object?> get props => [
    ruta,
    hacia,
    hora,
    parada,
    minutosCaminando,
    anteriores,
  ];
}

/// The routes with only the departures later than [ahora] plus the walk, at
/// most [maximo] each. A route with none left is dropped.
List<RutaSalidas> alcanzables(
  List<RutaSalidas> rutas,
  DateTime ahora,
  int minutosCaminando, {
  int maximo = 3,
}) {
  final llegada = ahora.add(Duration(minutes: minutosCaminando));
  return [
    for (final r in rutas)
      if (r.salidas.where((s) => s.isAfter(llegada)).toList() case final s
          when s.isNotEmpty)
        RutaSalidas(
          ruta: r.ruta,
          hacia: r.hacia,
          color: r.color,
          anteriores: r.anteriores,
          salidas: s.take(maximo).toList(),
        ),
  ];
}

/// Every catchable departure among the stops that have times, earliest first.
List<PrimerBus> proximosBuses(
  Iterable<ParaderoCerca> cercanas,
  Map<String, SalidasParada> salidas,
  DateTime ahora,
) {
  final buses = <PrimerBus>[];
  for (final cerca in cercanas) {
    final parada = salidas[cerca.paradero.id];
    if (parada == null || parada.status != SalidasStatus.ready) continue;
    for (final r in alcanzables(parada.rutas, ahora, cerca.minutosCaminando)) {
      for (final hora in r.salidas) {
        buses.add(
          PrimerBus(
            ruta: r.ruta,
            hacia: r.hacia,
            hora: hora,
            parada: cerca.paradero,
            minutosCaminando: cerca.minutosCaminando,
            anteriores: r.anteriores,
          ),
        );
      }
    }
  }
  buses.sort((x, y) => x.hora.compareTo(y.hora));
  return buses;
}

/// The earliest catchable departure among the stops that have times, or null.
PrimerBus? primerBus(
  Iterable<ParaderoCerca> cercanas,
  Map<String, SalidasParada> salidas,
  DateTime ahora,
) => proximosBuses(cercanas, salidas, ahora).firstOrNull;

/// Whole minutes until [hora], rounded up and never under one. Hoy and
/// Moverme both count with it.
int minutosHasta(DateTime hora, DateTime ahora) =>
    math.max(1, (hora.difference(ahora).inSeconds / 60).ceil());

/// "4:12 p. m." in the phone's time zone, with non-breaking spaces so the
/// time never wraps.
String horaCorta(DateTime hora) {
  final local = hora.toLocal();
  final h = local.hour % 12 == 0 ? 12 : local.hour % 12;
  final m = local.minute.toString().padLeft(2, '0');
  return '$h:$m\u00A0${local.hour < 12 ? 'a.\u00A0m.' : 'p.\u00A0m.'}';
}

/// Reads the `GET /v1/paraderos/:id/salidas` body. Routes it cannot read are
/// skipped; anything that is not that answer throws a [FormatException].
List<RutaSalidas> parseSalidas(String body) {
  final json = jsonDecode(body);
  if (json is! Map || json['rutas'] is! List) {
    throw const FormatException('not a departures answer');
  }
  final rutas = <RutaSalidas>[];
  for (final raw in json['rutas'] as List) {
    if (raw is! Map) continue;
    final ruta = raw['ruta'];
    final hacia = raw['hacia'];
    final salidas = raw['salidas'];
    if (ruta is! String || ruta.isEmpty) continue;
    if (hacia is! String || hacia.isEmpty) continue;
    if (salidas is! List) continue;
    final horas = [
      for (final s in salidas)
        if (s is String)
          if (DateTime.tryParse(s) case final DateTime t) t.toLocal(),
    ]..sort();
    if (horas.isEmpty) continue;
    final color = raw['color'];
    final anteriores = raw['anteriores'];
    rutas.add(
      RutaSalidas(
        ruta: ruta,
        hacia: hacia,
        color: color is String && color.isNotEmpty ? color : null,
        salidas: horas,
        anteriores: [
          if (anteriores is List)
            for (final n in anteriores)
              if (n is String && n.trim().isNotEmpty) n.trim(),
        ],
      ),
    );
  }
  return rutas;
}
