import 'package:equatable/equatable.dart';

import '../lugares/sitio.dart';
import '../paraderos/geo.dart';
import '../paraderos/paradero.dart';
import 'rutas_models.dart';

/// A walk this short between stops of the same name is not listed.
const caminataInvisibleMinutos = 2;

enum PasoTipo { camina, sube, baja, llega }

/// One line of an option as the person reads it.
class PasoRuta extends Equatable {
  const PasoRuta(
    this.tipo, {
    required this.lugar,
    this.hora,
    this.minutos,
    this.bus,
  });

  final PasoTipo tipo;
  final String lugar;
  final DateTime? hora;

  /// The minutes on foot of a [PasoTipo.camina] step.
  final int? minutos;

  /// The bus boarded on a [PasoTipo.sube] step.
  final TramoBus? bus;

  @override
  List<Object?> get props => [tipo, lugar, hora, minutos, bus];
}

/// An option the person can still catch, with the times worked out on the
/// phone.
class OpcionVista extends Equatable {
  const OpcionVista({
    required this.opcion,
    required this.inicio,
    required this.llegada,
    required this.salDesdeTi,
    required this.caminata,
    required this.pasos,
  });

  final RutaOpcion opcion;

  /// When the person sets off: «Sal a las» when [salDesdeTi], else the
  /// boarding time, «Sale a las».
  final DateTime inicio;
  final DateTime llegada;
  final bool salDesdeTi;

  /// Minutes on foot in the whole trip.
  final int caminata;
  final List<PasoRuta> pasos;

  int get totalMinutos => minutosEntre(inicio, llegada);

  @override
  List<Object?> get props => [
    opcion,
    inicio,
    llegada,
    salDesdeTi,
    caminata,
    pasos,
  ];
}

/// The whole minutes from [desde] to [hasta] as the clock shows them: both
/// times are floored to the minute first, so 10:10:50 to 10:35:10 is 25.
int minutosEntre(DateTime desde, DateTime hasta) =>
    _alMinuto(hasta).difference(_alMinuto(desde)).inMinutes;

DateTime _alMinuto(DateTime t) => t.subtract(
  Duration(
    seconds: t.second,
    milliseconds: t.millisecond,
    microseconds: t.microsecond,
  ),
);

/// The [opciones] the person can still catch at [ahora], earliest arrival
/// first. With [persona], the walk is the straight line from there to the
/// first boarding stop; without it «Desde» was chosen and there is no access
/// walk. With [hastaSitio], «Hasta» is that place sent as [hasta]: the trip
/// ends with the walk from the last stop to it, when there is one.
List<OpcionVista> opcionesAlcanzables(
  List<RutaOpcion> opciones, {
  required DateTime ahora,
  required Paradero desde,
  required Paradero hasta,
  required ParaderosIndex? index,
  GeoPoint? persona,
  Sitio? hastaSitio,
}) {
  final vistas = [
    for (final o in opciones)
      ?_vista(o, ahora, desde, hasta, index, persona, hastaSitio),
  ];
  vistas.sort((a, b) {
    final byArrival = a.llegada.compareTo(b.llegada);
    return byArrival != 0 ? byArrival : a.inicio.compareTo(b.inicio);
  });
  return vistas;
}

OpcionVista? _vista(
  RutaOpcion o,
  DateTime ahora,
  Paradero desde,
  Paradero hasta,
  ParaderosIndex? index,
  GeoPoint? persona,
  Sitio? sitio,
) {
  final destino = sitio?.nombre ?? hasta.nombre;
  final buses = o.buses;
  if (buses.isEmpty) {
    final caminata = o.caminata + _alSitio(sitio, hasta, hasta.punto);
    final llegada = ahora.add(Duration(minutes: caminata));
    return OpcionVista(
      opcion: o,
      inicio: ahora,
      llegada: llegada,
      salDesdeTi: true,
      caminata: caminata,
      pasos: [
        PasoRuta(PasoTipo.camina, lugar: destino, minutos: caminata),
        PasoRuta(PasoTipo.llega, lugar: destino, hora: llegada),
      ],
    );
  }
  final primero = buses.first;
  final tramos = o.tramos;
  final apiWalk = tramos.first is TramoCaminar
      ? tramos.first as TramoCaminar
      : null;
  final apiMinutes = apiWalk == null ? 0 : apiWalk.minutos;
  final int walk;
  final int listedWalk;
  if (persona != null) {
    final sube = _punto(index, primero.sube.id) ?? desde.punto;
    walk = walkingMinutes(haversineMeters(persona, sube));
    listedWalk = walk;
  } else {
    walk = 0;
    listedWalk = apiWalk != null && !_invisible(desde.nombre, apiWalk)
        ? apiMinutes
        : 0;
  }
  final boarding = primero.horaSube;
  if (!boarding.isAfter(ahora.add(Duration(minutes: walk)))) return null;
  final pasos = <PasoRuta>[
    if (listedWalk > 0)
      PasoRuta(
        PasoTipo.camina,
        lugar: primero.sube.nombre,
        minutos: listedWalk,
      ),
  ];
  final ultimoBus = buses.last;
  final bajada = _punto(index, ultimoBus.baja.id);
  final alSitio = _alSitio(sitio, hasta, bajada ?? hasta.punto);
  final reemplaza = alSitio > 0 && bajada != null;
  final finBus = tramos.lastIndexWhere((t) => t is TramoBus);
  var quitada = 0;
  String? ultimaBajada;
  String? ultimaBajadaId;
  for (var i = apiWalk == null ? 0 : 1; i < tramos.length; i++) {
    final t = tramos[i];
    switch (t) {
      case TramoBus():
        pasos
          ..add(
            PasoRuta(
              PasoTipo.sube,
              lugar: t.sube.nombre,
              hora: t.horaSube,
              bus: t,
            ),
          )
          ..add(
            PasoRuta(PasoTipo.baja, lugar: t.baja.nombre, hora: t.horaBaja),
          );
        ultimaBajada = t.baja.nombre;
        ultimaBajadaId = t.baja.id;
      case TramoCaminar():
        if (reemplaza && i > finBus) {
          quitada += t.minutos;
          continue;
        }
        if (ultimaBajada != null && _invisible(ultimaBajada, t)) continue;
        pasos.add(
          PasoRuta(PasoTipo.camina, lugar: t.hasta.nombre, minutos: t.minutos),
        );
    }
  }
  final ultimo = pasos.last;
  if (sitio == null &&
      ultimo.tipo == PasoTipo.baja &&
      (ultimaBajadaId == hasta.id ||
          ultimo.lugar.toLowerCase() == hasta.nombre.toLowerCase())) {
    pasos.removeLast();
  }
  final llegada = (reemplaza ? ultimoBus.horaBaja : o.llega).add(
    Duration(minutes: alSitio),
  );
  pasos.addAll([
    if (alSitio > 0)
      PasoRuta(PasoTipo.camina, lugar: destino, minutos: alSitio),
    PasoRuta(PasoTipo.llega, lugar: destino, hora: llegada),
  ]);
  return OpcionVista(
    opcion: o,
    inicio: boarding.subtract(Duration(minutes: walk)),
    llegada: llegada,
    salDesdeTi: persona != null,
    caminata: o.caminata - apiMinutes + listedWalk - quitada + alSitio,
    pasos: pasos,
  );
}

int _alSitio(Sitio? sitio, Paradero hasta, GeoPoint desde) {
  if (sitio == null) return 0;
  final metros = sitio.caminata(haversineMeters(desde, sitio.punto));
  return LugarEncontrado(hasta, sitio: sitio, metros: metros).minutosAPie ?? 0;
}

bool _invisible(String desde, TramoCaminar walk) =>
    walk.minutos <= caminataInvisibleMinutos &&
    desde.toLowerCase() == walk.hasta.nombre.toLowerCase();

GeoPoint? _punto(ParaderosIndex? index, String? id) {
  if (index == null || id == null) return null;
  for (final p in index.paraderos) {
    if (p.id == id) return p.punto;
  }
  return null;
}
