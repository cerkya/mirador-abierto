import 'package:equatable/equatable.dart';

import 'buses_models.dart';
import 'geo.dart';
import 'llegadas_models.dart';
import 'novedades_models.dart';
import 'paradero.dart';
import 'salidas_models.dart';

enum ParaderosStatus {
  idle,
  loading,
  offline,
  failure,
  locating,
  results,
  typing,
  matches,
  noMatch,
  outOfCoverage,
}

/// Why the screen asks for a station name instead of using the location.
enum TypingWhy { chosen, denied, deniedForever, serviceOff, noFix }

const paraderosTitle = 'Paraderos cerca de ti';

/// Said under a stop whose timetable has no bus in the 90-minute window.
const paraderosSinBuses =
    'No hay buses programados en la próxima hora y media.';
const paraderosWhereFrom = '¿Desde dónde sales?';
const usarMiUbicacion = 'Usar mi ubicación';
const paraderosAsk =
    'Para ordenarlos por distancia necesitamos saber dónde estás. '
    'Tu ubicación se queda en tu celular: no la guardamos ni la enviamos. '
    'Para mostrarte buses y rutas enviamos el código del paradero, no tu '
    'ubicación. Si nos das permiso, la usamos al abrir la app.';
const salidasFailureMessage =
    'No pudimos consultar los horarios. Intenta en un momento.';
const salidasOfflineMessage =
    'Sin conexión. No pudimos consultar los horarios.';
const salidasRetry = 'Reintentar';
const paraderosLoadingMessage =
    'Bajando la lista de paraderos… un momento. Solo la primera vez.';
const paraderosOfflineMessage =
    'Para ver los paraderos necesitamos bajar la lista una vez. '
    'Conéctate a internet e intenta otra vez.';
const paraderosFailureMessage =
    'No pudimos bajar la lista de paraderos ahora. Intenta en un rato.';
const paraderosLocatingMessage = 'Buscando dónde estás…';
const paraderosMatchesTitle = '¿Cuál estación? Escoge una';
const paraderosOutOfCoverageMessage =
    'No encontramos paraderos cerca de ti. Por ahora solo mostramos los de Bogotá.';
const paraderosSource = 'Fuente: TRANSMILENIO S.A: www.transmilenio.gov.co';
const paraderosStraightLine =
    'Las distancias son en línea recta; a pie puede ser un poco más.';

const _stationsOnly =
    'Lo que escribas se queda en tu teléfono. '
    'Por ahora no buscamos direcciones, solo estaciones.';

String typingMessage(TypingWhy why) => switch (why) {
  TypingWhy.chosen =>
    'Escribe el nombre de una estación de TransMilenio y te mostramos los '
        'paraderos que tiene cerca. $_stationsOnly',
  TypingWhy.denied =>
    'No pudimos usar tu ubicación. Escribe el nombre de una estación de '
        'TransMilenio y te mostramos los paraderos que tiene cerca. $_stationsOnly',
  TypingWhy.deniedForever =>
    'Mirador no tiene permiso para usar tu ubicación. Puedes darlo en Ajustes '
        'del teléfono, o escribir el nombre de una estación de TransMilenio. '
        '$_stationsOnly',
  TypingWhy.serviceOff =>
    'El GPS de tu teléfono está apagado. Préndelo y vuelve a intentar, o '
        'escribe el nombre de una estación de TransMilenio. $_stationsOnly',
  TypingWhy.noFix =>
    'No pudimos saber dónde estás. Intenta otra vez, o escribe el nombre de '
        'una estación de TransMilenio. $_stationsOnly',
};

String noMatchMessage(String query) =>
    'No encontramos “$query”. Escribe el nombre de una estación de '
    'TransMilenio, por ejemplo Portal Norte o Calle 72.';

class ParaderosState extends Equatable {
  const ParaderosState({
    this.status = ParaderosStatus.idle,
    this.why,
    this.results = const [],
    this.originLabel,
    this.origin,
    this.query = '',
    this.matches = const [],
    this.salidas = const {},
    this.enVivo,
    this.novedades,
    this.buses,
  });

  final ParaderosStatus status;
  final TypingWhy? why;
  final List<ParaderoCerca> results;
  final String? originLabel;
  final GeoPoint? origin;
  final String query;
  final List<Paradero> matches;
  final Map<String, SalidasParada> salidas;

  /// The live arrivals last answered for the nearest stop, or null.
  final LlegadasParada? enVivo;

  /// The service news last answered for the nearest stop, or null.
  final NovedadesParada? novedades;

  /// The map of a route's buses heading to the nearest stop, or null when
  /// it is closed.
  final BusesRuta? buses;

  ParaderosState withSalidas(Map<String, SalidasParada> salidas) =>
      _with(salidas, enVivo, novedades, buses);

  ParaderosState withEnVivo(LlegadasParada? enVivo) =>
      _with(salidas, enVivo, novedades, buses);

  ParaderosState withNovedades(NovedadesParada? novedades) =>
      _with(salidas, enVivo, novedades, buses);

  ParaderosState withBuses(BusesRuta? buses) =>
      _with(salidas, enVivo, novedades, buses);

  ParaderosState _with(
    Map<String, SalidasParada> salidas,
    LlegadasParada? enVivo,
    NovedadesParada? novedades,
    BusesRuta? buses,
  ) => ParaderosState(
    status: status,
    why: why,
    results: results,
    originLabel: originLabel,
    origin: origin,
    query: query,
    matches: matches,
    salidas: salidas,
    enVivo: enVivo,
    novedades: novedades,
    buses: buses,
  );

  /// The open map of a route's buses at the nearest stop shown, or null.
  BusesRuta? get busesCerca {
    final cerca = results.firstOrNull;
    final abierto = buses;
    if (cerca == null || abierto == null) return null;
    return abierto.paraderoId == cerca.paradero.id ? abierto : null;
  }

  /// The service news at the nearest stop shown; empty when there is none.
  List<Novedad> get novedadesCerca {
    final cerca = results.firstOrNull;
    final parada = novedades;
    if (cerca == null || parada == null) return const [];
    if (parada.paraderoId != cerca.paradero.id) return const [];
    return parada.novedades;
  }

  /// The soonest live arrival at the nearest stop shown that the person can
  /// still walk to, or null when there is none.
  BusEnVivo? get proximoEnVivo {
    final cerca = results.firstOrNull;
    final vivo = enVivo;
    if (cerca == null || vivo == null) return null;
    if (vivo.paraderoId != cerca.paradero.id) return null;
    return vivo.llegadas
        .map(
          (llegada) => BusEnVivo(
            llegada: llegada,
            parada: cerca.paradero,
            minutosCaminando: cerca.minutosCaminando,
          ),
        )
        .where((bus) => bus.alcanzable)
        .firstOrNull;
  }

  /// The departures of the stops asked, taken together: loading while any
  /// is, ready when any came back, offline when any could not reach the
  /// server, unavailable otherwise; null when none were asked.
  SalidasStatus? get salidasStatus {
    final todas = {for (final s in salidas.values) s.status};
    for (final status in const [
      SalidasStatus.loading,
      SalidasStatus.ready,
      SalidasStatus.offline,
      SalidasStatus.unavailable,
    ]) {
      if (todas.contains(status)) return status;
    }
    return null;
  }

  String get resultsHeading => originLabel == null
      ? 'Cerca de ti · el más cercano primero'
      : 'Cerca de $originLabel · el más cercano primero';

  /// What Escuchar reads for the screen as it is now.
  String get spoken => switch (status) {
    ParaderosStatus.idle =>
      '$paraderosTitle. $paraderosAsk Toca $usarMiUbicacion, o escribe el '
          'nombre de una estación.',
    ParaderosStatus.loading => paraderosLoadingMessage,
    ParaderosStatus.offline => paraderosOfflineMessage,
    ParaderosStatus.failure => paraderosFailureMessage,
    ParaderosStatus.locating => paraderosLocatingMessage,
    ParaderosStatus.results => _spokenResults,
    ParaderosStatus.typing => typingMessage(why ?? TypingWhy.chosen),
    ParaderosStatus.matches => paraderosMatchesTitle,
    ParaderosStatus.noMatch => noMatchMessage(query),
    ParaderosStatus.outOfCoverage => paraderosOutOfCoverageMessage,
  };

  String get _spokenResults {
    final items = [
      for (var i = 0; i < results.length; i++)
        '${i + 1}. ${results[i].paradero.nombre}, '
            '${results[i].paradero.tipo.spoken}, '
            'a ${minutesSpoken(results[i].minutosCaminando)} caminando, '
            '${distanceSpoken(results[i].metros)}.',
    ];
    final avisos = [for (final n in novedadesCerca) '${n.titulo}.'];
    return 'Paraderos cerca de ${originLabel ?? 'ti'}. '
        '${avisos.isEmpty ? '' : '$novedadesTitulo: ${avisos.join(' ')} '}'
        'El más cercano primero. ${items.join(' ')}';
  }

  @override
  List<Object?> get props => [
    status,
    why,
    results,
    originLabel,
    origin,
    query,
    matches,
    salidas,
    enVivo,
    novedades,
    buses,
  ];
}
