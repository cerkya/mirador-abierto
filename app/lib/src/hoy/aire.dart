import 'package:equatable/equatable.dart';

import '../paraderos/geo.dart';
import 'pico_y_placa.dart';

/// A station farther than this from the phone is outside the covered area.
const aireCoverageMeters = 25000.0;

/// The ICA category of a reading, as the API names it.
enum AireCategoria {
  buena('buena', 'Buena', 'Puedes salir y hacer ejercicio al aire libre.'),
  aceptable(
    'aceptable',
    'Aceptable',
    'Si tienes problemas para respirar, evita el ejercicio fuerte al aire libre.',
  ),
  daninaGruposSensibles(
    'danina-grupos-sensibles',
    'Dañina para grupos sensibles',
    'Si eres mayor, tienes asma o problemas del corazón, evita el ejercicio al aire libre.',
  ),
  danina(
    'danina',
    'Dañina',
    'Evita el ejercicio al aire libre y, si puedes, quédate en casa con las ventanas cerradas.',
  ),
  muyDanina(
    'muy-danina',
    'Dañina',
    'No hagas ejercicio al aire libre. Quédate en casa con las ventanas cerradas.',
  ),
  peligrosa(
    'peligrosa',
    'Dañina',
    'No hagas ejercicio al aire libre. Quédate en casa con las ventanas cerradas.',
  );

  const AireCategoria(this.clave, this.label, this.consejo);

  final String clave;

  /// One of the four plain words shown to the person.
  final String label;

  /// One sentence of advice.
  final String consejo;

  /// The category the API calls [clave], or null when it is not one.
  static AireCategoria? deClave(Object? clave) {
    for (final categoria in values) {
      if (categoria.clave == clave) return categoria;
    }
    return null;
  }
}

/// An air quality station with its latest PM2.5 reading.
class AireEstacion extends Equatable {
  const AireEstacion({
    required this.id,
    required this.nombre,
    required this.punto,
    required this.pm25,
    required this.hora,
    required this.categoria,
  });

  final String id;
  final String nombre;
  final GeoPoint punto;
  final double pm25;
  final DateTime hora;
  final AireCategoria categoria;

  @override
  List<Object?> get props => [id, nombre, punto, pm25, hora, categoria];
}

/// One PM2.5 reading and the category it falls in.
class AireLectura extends Equatable {
  const AireLectura({
    required this.hora,
    required this.pm25,
    required this.categoria,
  });

  final DateTime hora;
  final double pm25;
  final AireCategoria categoria;

  @override
  List<Object?> get props => [hora, pm25, categoria];
}

/// A station with how far it is from where the person is.
class AireCerca extends Equatable {
  const AireCerca(this.estacion, this.metros);

  final AireEstacion estacion;
  final double metros;

  /// The readings the server gives for the station: only the latest one.
  List<AireLectura> get lecturas => [
    AireLectura(
      hora: estacion.hora,
      pm25: estacion.pm25,
      categoria: estacion.categoria,
    ),
  ];

  @override
  List<Object?> get props => [estacion, metros];
}

/// The station closest to [origin], or null when there is none within
/// [aireCoverageMeters].
AireCerca? estacionMasCercana(List<AireEstacion> estaciones, GeoPoint origin) {
  AireCerca? best;
  for (final e in estaciones) {
    final metros = haversineMeters(origin, e.punto);
    final better =
        best == null ||
        metros < best.metros ||
        (metros == best.metros && e.id.compareTo(best.estacion.id) < 0);
    if (better) best = AireCerca(e, metros);
  }
  if (best == null || best.metros > aireCoverageMeters) return null;
  return best;
}

/// "Medido a las 7:00 p. m." for a reading taken at [hora], in Bogotá time.
String medidoA(DateTime hora) {
  final local = hora.toUtc().subtract(const Duration(hours: 5));
  final hh = local.hour.toString().padLeft(2, '0');
  final mm = local.minute.toString().padLeft(2, '0');
  final articulo = local.hour % 12 == 1 ? 'a la' : 'a las';
  return 'Medido $articulo ${horaCorta('$hh:$mm')}';
}

/// Reads the `GET /v1/aire` body. Stations it cannot place or whose category
/// it does not know are skipped; anything that is not the answer throws a
/// [FormatException].
List<AireEstacion> parseAire(Object? json) {
  if (json is! Map || json['estaciones'] is! List) {
    throw const FormatException('not an air answer');
  }
  return [
    for (final raw in json['estaciones'] as List)
      if (_estacion(raw) case final AireEstacion e) e,
  ];
}

AireEstacion? _estacion(Object? raw) {
  if (raw is! Map) return null;
  final id = raw['id'];
  final nombre = raw['nombre'];
  final lat = raw['lat'];
  final lon = raw['lon'];
  final pm25 = raw['pm25'];
  final hora = raw['hora'];
  final categoria = AireCategoria.deClave(raw['categoria']);
  if (id is! String || id.isEmpty) return null;
  if (nombre is! String || nombre.trim().isEmpty) return null;
  if (lat is! num || lon is! num || pm25 is! num) return null;
  if (!lat.isFinite || !lon.isFinite || !pm25.isFinite) return null;
  if (lat.abs() > 90 || lon.abs() > 180) return null;
  if (hora is! String || categoria == null) return null;
  final cuando = DateTime.tryParse(hora);
  if (cuando == null) return null;
  return AireEstacion(
    id: id,
    nombre: nombre.trim(),
    punto: GeoPoint(lat.toDouble(), lon.toDouble()),
    pm25: pm25.toDouble(),
    hora: cuando.toUtc(),
    categoria: categoria,
  );
}
