import 'package:equatable/equatable.dart';

/// A health provider site registered in the REPS, as the Clínica screen
/// shows it. It never holds a person's ID number.
class Clinica extends Equatable {
  const Clinica({
    required this.id,
    required this.prestador,
    this.sede,
    this.nit,
    this.direccion,
    this.municipio,
    this.departamento,
    this.clase,
    this.naturaleza,
    this.ese = false,
    this.latitud,
    this.longitud,
    this.telefono,
  });

  /// The 12-digit site code in the REPS.
  final String id;
  final String prestador;
  final String? sede;

  /// The company NIT; null for independent professionals.
  final String? nit;
  final String? direccion;
  final String? municipio;
  final String? departamento;
  final String? clase;
  final String? naturaleza;

  /// Whether the provider is a public Empresa Social del Estado.
  final bool ese;
  final double? latitud;
  final double? longitud;
  final String? telefono;

  bool get tieneUbicacion => latitud != null && longitud != null;

  /// Reads one site from the API, or null when it is unreadable.
  static Clinica? tryFromJson(Object? raw) {
    if (raw is! Map) return null;
    String? texto(String key) {
      final v = raw[key];
      return v is String && v.trim().isNotEmpty ? v.trim() : null;
    }

    double? coordenada(String key, double limite) {
      final v = raw[key];
      return v is num && v.isFinite && v.abs() <= limite ? v.toDouble() : null;
    }

    final latitud = coordenada('latitud', 90);
    final longitud = coordenada('longitud', 180);
    final ubicada = latitud != null && longitud != null;
    final id = texto('id');
    final prestador = texto('prestador');
    if (id == null || prestador == null) return null;
    return Clinica(
      id: id,
      prestador: prestador,
      sede: texto('sede'),
      nit: texto('nit'),
      direccion: texto('direccion'),
      municipio: texto('municipio'),
      departamento: texto('departamento'),
      clase: texto('clase'),
      naturaleza: texto('naturaleza'),
      ese: raw['ese'] == true,
      latitud: ubicada ? latitud : null,
      longitud: ubicada ? longitud : null,
      telefono: texto('telefono'),
    );
  }

  Map<String, Object> toJson() => {
    'id': id,
    'prestador': prestador,
    'sede': ?sede,
    'nit': ?nit,
    'direccion': ?direccion,
    'municipio': ?municipio,
    'departamento': ?departamento,
    'clase': ?clase,
    'naturaleza': ?naturaleza,
    'ese': ese,
    'latitud': ?latitud,
    'longitud': ?longitud,
    'telefono': ?telefono,
  };

  @override
  List<Object?> get props => [
    id,
    prestador,
    sede,
    nit,
    direccion,
    municipio,
    departamento,
    clase,
    naturaleza,
    ese,
    latitud,
    longitud,
    telefono,
  ];
}

/// What the REPS answered for one search.
class BusquedaClinicas extends Equatable {
  const BusquedaClinicas({
    required this.fechaCorte,
    required this.urlReps,
    required this.resultados,
  });

  /// The REPS cut-off date the data comes from, as `YYYY-MM-DD`.
  final String? fechaCorte;

  /// The Ministerio de Salud page where anyone can look a site up.
  final String urlReps;
  final List<Clinica> resultados;

  @override
  List<Object?> get props => [fechaCorte, urlReps, resultados];
}
