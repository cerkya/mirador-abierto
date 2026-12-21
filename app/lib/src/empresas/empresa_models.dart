import 'package:equatable/equatable.dart';

/// What the registries say about a company, from the safest outcome to the worst.
enum Veredicto { sfc, sol, noacc, norenov, cancelada, none }

/// How one source answered.
enum FuenteEstado { ok, alerta, noAparece, pendiente }

Veredicto _veredicto(Object? raw) => switch (raw) {
  'sfc' => Veredicto.sfc,
  'sol' => Veredicto.sol,
  'noacc' => Veredicto.noacc,
  'norenov' => Veredicto.norenov,
  'cancelada' => Veredicto.cancelada,
  _ => Veredicto.none,
};

FuenteEstado _estado(Object? raw) => switch (raw) {
  'ok' => FuenteEstado.ok,
  'alerta' => FuenteEstado.alerta,
  'no_aparece' => FuenteEstado.noAparece,
  _ => FuenteEstado.pendiente,
};

String? _text(Object? raw) {
  if (raw == null) return null;
  final text = raw.toString().trim();
  return text.isEmpty ? null : text;
}

int? _year(Object? raw) {
  if (raw is int) return raw;
  final match = RegExp(r'\d{4}').firstMatch(raw?.toString() ?? '');
  return match == null ? null : int.parse(match.group(0)!);
}

Map<String, Object?> _map(Object? raw) =>
    raw is Map ? raw.cast<String, Object?>() : const {};

class Empresa extends Equatable {
  const Empresa({
    required this.nit,
    required this.nombre,
    this.dv,
    this.ciudad,
    this.desde,
    this.estado,
    this.renovado,
  });

  factory Empresa.fromJson(Map<String, Object?> json) => Empresa(
    nit: _text(json['nit']) ?? '',
    dv: _text(json['dv']),
    nombre: _text(json['nombre']) ?? '',
    ciudad: _text(json['ciudad']),
    desde: _year(json['desde']),
    estado: _text(json['estado']),
    renovado: json['renovado'] is bool ? json['renovado'] as bool : null,
  );

  final String nit;
  final String? dv;
  final String nombre;
  final String? ciudad;
  final int? desde;
  final String? estado;
  final bool? renovado;

  /// The NIT with dots every three digits, for example 890.903.938.
  String get nitFormateado {
    final digits = nit.replaceAll(RegExp(r'\D'), '');
    return digits.replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '.');
  }

  /// City and founding year for a candidate row, for example Medellín · desde 1944.
  String get detalle =>
      [?ciudad, if (desde != null) 'desde $desde'].join(' · ');

  @override
  List<Object?> get props => [nit, dv, nombre, ciudad, desde, estado, renovado];
}

class Fuente extends Equatable {
  const Fuente({
    required this.id,
    required this.nombre,
    required this.estado,
    this.detalle,
  });

  factory Fuente.fromJson(Map<String, Object?> json) => Fuente(
    id: _text(json['id']) ?? '',
    nombre: _text(json['nombre']) ?? '',
    estado: _estado(json['estado']),
    detalle: _text(json['detalle']),
  );

  final String id;
  final String nombre;
  final FuenteEstado estado;
  final String? detalle;

  @override
  List<Object?> get props => [id, nombre, estado, detalle];
}

class Verificacion extends Equatable {
  const Verificacion({
    required this.veredicto,
    required this.fuentes,
    this.empresa,
  });

  factory Verificacion.fromJson(Map<String, Object?> json) {
    final empresa = json['empresa'];
    final fuentes = json['fuentes'];
    return Verificacion(
      empresa: empresa is Map ? Empresa.fromJson(_map(empresa)) : null,
      veredicto: _veredicto(json['veredicto']),
      fuentes: fuentes is List
          ? [for (final f in fuentes) Fuente.fromJson(_map(f))]
          : const [],
    );
  }

  final Empresa? empresa;
  final Veredicto veredicto;
  final List<Fuente> fuentes;

  @override
  List<Object?> get props => [empresa, veredicto, fuentes];
}

/// Parses the body of `GET /v1/empresas?q=`.
List<Empresa> empresasFromSearch(Map<String, Object?> json) {
  final resultados = json['resultados'];
  if (resultados is! List) return const [];
  return [for (final r in resultados) Empresa.fromJson(_map(r))];
}
