import 'dart:convert';

import 'package:equatable/equatable.dart';

import 'paradero.dart';

/// The mark that tells the person the minutes are live.
const llegadasEnVivo = 'En vivo';

/// How often the nearest stop's live arrivals are asked again.
const llegadasCada = Duration(seconds: 30);

/// One live arrival at a stop: the route, where it goes and when it arrives.
class Llegada extends Equatable {
  const Llegada({
    required this.ruta,
    required this.hacia,
    required this.minutos,
    required this.llega,
  });

  final String ruta;
  final String hacia;
  final int minutos;
  final DateTime llega;

  @override
  List<Object?> get props => [ruta, hacia, minutos, llega];
}

/// The live arrivals the server gave for one stop.
class LlegadasParada extends Equatable {
  const LlegadasParada(this.paraderoId, this.llegadas);

  final String paraderoId;
  final List<Llegada> llegadas;

  @override
  List<Object?> get props => [paraderoId, llegadas];
}

/// A live arrival at the nearest stop, with the walk to it.
class BusEnVivo extends Equatable {
  const BusEnVivo({
    required this.llegada,
    required this.parada,
    this.minutosCaminando,
  });

  final Llegada llegada;
  final Paradero parada;
  final int? minutosCaminando;

  /// Whether the person, walking now, gets to the stop before this bus, the
  /// rule `alcanzables` applies to the timetable.
  bool get alcanzable {
    final caminando = minutosCaminando;
    return caminando == null || llegada.minutos > caminando;
  }

  @override
  List<Object?> get props => [llegada, parada, minutosCaminando];
}

/// Reads the `GET /v1/paraderos/:id/llegadas` body, soonest first. Entries it
/// cannot read are skipped; anything that is not that answer throws a
/// [FormatException].
List<Llegada> parseLlegadas(String body) {
  final json = jsonDecode(body);
  if (json is! Map ||
      json['fuente'] != 'en_vivo' ||
      json['llegadas'] is! List) {
    throw const FormatException('not a live arrivals answer');
  }
  final llegadas = <Llegada>[
    for (final raw in json['llegadas'] as List)
      if (raw is Map)
        if ((raw['ruta'], raw['hacia'], raw['minutos'], raw['llega']) case (
          final String ruta,
          final String hacia,
          final int minutos,
          final String llega,
        ) when ruta.isNotEmpty && hacia.isNotEmpty && minutos >= 0)
          if (DateTime.tryParse(llega) case final DateTime t)
            Llegada(
              ruta: ruta,
              hacia: hacia,
              minutos: minutos,
              llega: t.toLocal(),
            ),
  ];
  return llegadas..sort((x, y) => x.llega.compareTo(y.llega));
}
