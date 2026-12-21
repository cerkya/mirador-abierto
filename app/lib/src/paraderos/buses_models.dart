import 'dart:convert';

import 'package:equatable/equatable.dart';

/// The button on the live panel that opens the map of a route's buses.
const busesVerDondeVa = 'Ver dónde va';

/// The button that closes the map of a route's buses.
const busesOcultar = 'Ocultar mapa';

/// Said while the first answer is on its way.
const busesCargando = 'Buscando los buses…';

/// Said when the buses could not be asked.
const busesFalla =
    'No pudimos ver dónde van los buses ahora. '
    'Lo intentamos otra vez en un momento.';

/// Said under the map: how often it is asked again.
const busesCadaCuanto = 'Se actualiza cada 30 segundos.';

/// The heading of the map of [ruta]'s buses.
String busesTitulo(String ruta) => '¿Dónde va el $ruta?';

/// Said when [ruta] has no bus heading to the stop now.
String busesSinBuses(String ruta) =>
    'Ahora no vemos buses $ruta en camino a esta parada.';

String _paradas(int n) => switch (n) {
  0 => 'llegando a tu parada',
  1 => 'a 1 parada',
  _ => 'a $n paradas',
};

/// How many of [ruta]'s [buses] are on their way and how far the nearest
/// one is, in plain words.
String busesResumen(String ruta, List<BusEnCamino> buses) {
  final cuantos = buses.length == 1
      ? 'Vemos 1 bus $ruta en camino.'
      : 'Vemos ${buses.length} buses $ruta en camino.';
  final cercano = buses
      .map((b) => b.paradas)
      .whereType<int>()
      .fold<int?>(null, (m, p) => m == null || p < m ? p : m);
  if (cercano == null) return cuantos;
  final donde = _paradas(cercano);
  return buses.length == 1
      ? '$cuantos Está $donde.'
      : '$cuantos El más cercano está $donde.';
}

/// One bus of a route on its way to a stop: where it is, how many stops it
/// has left before the stop when known, and when it was seen there.
class BusEnCamino extends Equatable {
  const BusEnCamino({
    required this.lat,
    required this.lon,
    required this.actualizado,
    this.paradas,
  });

  final double lat;
  final double lon;

  /// The stops left before the person's stop; 0 when it is heading to it.
  final int? paradas;
  final DateTime actualizado;

  @override
  List<Object?> get props => [lat, lon, paradas, actualizado];
}

/// Where the map of a route's buses stands.
enum BusesEstado { cargando, listo, falla }

/// The buses of [ruta] heading to the stop [paraderoId], as last asked.
class BusesRuta extends Equatable {
  const BusesRuta(this.paraderoId, this.ruta, this.estado, this.buses);

  final String paraderoId;
  final String ruta;
  final BusesEstado estado;
  final List<BusEnCamino> buses;

  @override
  List<Object?> get props => [paraderoId, ruta, estado, buses];
}

/// Reads the `GET /v1/paraderos/:id/buses` body in the server's order. Buses
/// it cannot read are skipped; anything that is not that answer throws a
/// [FormatException].
List<BusEnCamino> parseBuses(String body) {
  final json = jsonDecode(body);
  if (json is! Map || json['buses'] is! List) {
    throw const FormatException('not a buses answer');
  }
  return [
    for (final raw in json['buses'] as List)
      if (raw is Map)
        if ((raw['lat'], raw['lon'], raw['actualizado']) case (
          final num lat,
          final num lon,
          final String actualizado,
        ))
          if (DateTime.tryParse(actualizado) case final DateTime t)
            if (raw['paradas'] case null || int(isNegative: false))
              BusEnCamino(
                lat: lat.toDouble(),
                lon: lon.toDouble(),
                paradas: raw['paradas'] as int?,
                actualizado: t.toLocal(),
              ),
  ];
}
