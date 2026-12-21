import 'package:equatable/equatable.dart';

String? _texto(Object? v) => switch (v) {
  final String s when s.trim().isNotEmpty => s,
  _ => null,
};

int? _monto(Object? v) => switch (v) {
  final num n when n >= 0 && n.isFinite => n.round(),
  _ => null,
};

/// The name shown for an entity the SECOP left blank.
const entidadSinNombre = 'Entidad sin nombre';

/// A line of a breakdown, such as one type of contract or one entity.
class PlataGrupo extends Equatable {
  const PlataGrupo({
    required this.nombre,
    required this.total,
    required this.contratos,
  });

  final String nombre;
  final int total;
  final int contratos;

  /// Reads the entry whose name is under [clave], or null when malformed.
  static PlataGrupo? tryFromJson(Object? raw, String clave, {String? siFalta}) {
    if (raw is! Map) return null;
    final nombre = _texto(raw[clave]) ?? (raw[clave] == null ? siFalta : null);
    final total = _monto(raw['total']);
    final contratos = _monto(raw['contratos']);
    if (nombre == null || total == null || contratos == null) return null;
    return PlataGrupo(nombre: nombre, total: total, contratos: contratos);
  }

  @override
  List<Object?> get props => [nombre, total, contratos];
}

/// One of the largest contracts the town's entities signed.
class PlataContrato extends Equatable {
  const PlataContrato({
    required this.id,
    required this.objeto,
    required this.valor,
    this.entidad,
    this.contratista,
    this.firma,
    this.url,
  });

  final String id;
  final String objeto;
  final int valor;
  final String? entidad;
  final String? contratista;
  final String? firma;
  final String? url;

  static PlataContrato? tryFromJson(Object? raw) {
    if (raw is! Map) return null;
    final id = _texto(raw['id']);
    final objeto = _texto(raw['objeto']);
    final valor = _monto(raw['valor']);
    if (id == null || objeto == null || valor == null) return null;
    return PlataContrato(
      id: id,
      objeto: objeto,
      valor: valor,
      entidad: _texto(raw['entidad']),
      contratista: _texto(raw['contratista']),
      firma: _texto(raw['firma']),
      url: _texto(raw['url']),
    );
  }

  @override
  List<Object?> get props => [
    id,
    objeto,
    valor,
    entidad,
    contratista,
    firma,
    url,
  ];
}

/// What the local entities of a town contracted in a year, from SECOP.
class Plata extends Equatable {
  const Plata({
    required this.ciudad,
    required this.anio,
    required this.total,
    required this.contratos,
    this.departamento,
    this.porTipo = const [],
    this.porEntidad = const [],
    this.mayores = const [],
    this.otras = const [],
  });

  final String ciudad;
  final String? departamento;
  final int anio;
  final int total;
  final int contratos;
  final List<PlataGrupo> porTipo;
  final List<PlataGrupo> porEntidad;
  final List<PlataContrato> mayores;

  /// Other towns whose name looks like the one searched.
  final List<String> otras;

  /// Reads the `plata` object and the `otras` list of the API answer, or
  /// returns null when [raw] is malformed.
  static Plata? tryFromJson(Object? raw, {Object? otras}) {
    if (raw is! Map) return null;
    final ciudad = _texto(raw['ciudad']);
    final anio = raw['anio'];
    final total = _monto(raw['total']);
    final contratos = _monto(raw['contratos']);
    if (ciudad == null || anio is! int || total == null || contratos == null) {
      return null;
    }
    List<T> lista<T>(Object? v, T? Function(Object?) leer) => [
      if (v is List)
        for (final e in v) ?leer(e),
    ];
    return Plata(
      ciudad: ciudad,
      departamento: _texto(raw['departamento']),
      anio: anio,
      total: total,
      contratos: contratos,
      porTipo: lista(raw['porTipo'], (e) => PlataGrupo.tryFromJson(e, 'tipo')),
      porEntidad: lista(
        raw['porEntidad'],
        (e) => PlataGrupo.tryFromJson(e, 'entidad', siFalta: entidadSinNombre),
      ),
      mayores: lista(raw['mayores'], PlataContrato.tryFromJson),
      otras: lista(otras, _texto),
    );
  }

  @override
  List<Object?> get props => [
    ciudad,
    departamento,
    anio,
    total,
    contratos,
    porTipo,
    porEntidad,
    mayores,
    otras,
  ];
}
