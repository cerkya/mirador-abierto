import 'dart:convert';
import 'dart:typed_data';

import 'package:equatable/equatable.dart';

/// Who published a figure and where.
class DineroFuente extends Equatable {
  const DineroFuente({required this.nombre, this.url});

  final String nombre;
  final String? url;

  @override
  List<Object?> get props => [nombre, url];
}

/// The dollar's TRM from [fecha] to [vigenteHasta]; a weekend or holiday TRM
/// covers several days.
class Trm extends Equatable {
  const Trm({
    required this.valor,
    required this.fecha,
    required this.vigenteHasta,
    required this.fuente,
  });

  /// Pesos per dollar.
  final double valor;

  /// The first day it applies to, as a UTC midnight.
  final DateTime fecha;

  /// The last day it applies to, as a UTC midnight.
  final DateTime vigenteHasta;
  final DineroFuente fuente;

  @override
  List<Object?> get props => [valor, fecha, vigenteHasta, fuente];
}

/// The interest ceilings of one kind of credit, in percent.
class TasaModalidad extends Equatable {
  const TasaModalidad({
    required this.modalidad,
    required this.interesBancarioCorriente,
    required this.usura,
  });

  /// The name as Superfinanciera writes it, such as `CONSUMO Y ORDINARIO`.
  final String modalidad;
  final double interesBancarioCorriente;
  final double usura;

  /// Whether this is the consumer and ordinary credit the card leads with.
  bool get esConsumo =>
      modalidad.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ') ==
      'consumo y ordinario';

  @override
  List<Object?> get props => [modalidad, interesBancarioCorriente, usura];
}

/// The ceilings certified for one period.
class Tasas extends Equatable {
  const Tasas({
    required this.resolucion,
    required this.vigenciaDesde,
    required this.vigenciaHasta,
    required this.fuente,
    required this.modalidades,
  });

  final String resolucion;
  final DateTime vigenciaDesde;
  final DateTime vigenciaHasta;
  final DineroFuente fuente;
  final List<TasaModalidad> modalidades;

  /// Consumer and ordinary credit, or null when the period does not list it.
  TasaModalidad? get consumo {
    for (final m in modalidades) {
      if (m.esConsumo) return m;
    }
    return null;
  }

  /// Every kind of credit but [consumo].
  List<TasaModalidad> get otras => [
    for (final m in modalidades)
      if (!m.esConsumo) m,
  ];

  @override
  List<Object?> get props => [
    resolucion,
    vigenciaDesde,
    vigenciaHasta,
    fuente,
    modalidades,
  ];
}

/// The `GET /v1/dinero` answer: either part is null when its source failed.
class Dinero extends Equatable {
  const Dinero({required this.revisado, this.trm, this.tasas});

  /// When the server last checked its sources.
  final DateTime revisado;
  final Trm? trm;
  final Tasas? tasas;

  @override
  List<Object?> get props => [revisado, trm, tasas];
}

/// Reads the `GET /v1/dinero` body; anything that is not that body throws a
/// [FormatException], so a bad download never replaces a good copy.
Future<Dinero> parseDinero(Uint8List bytes) async =>
    parseDineroJson(jsonDecode(utf8.decode(bytes)));

/// [parseDinero] for an already decoded body.
Dinero parseDineroJson(Object? json) {
  if (json is! Map) throw const FormatException('not a dinero body');
  final revisado = json['revisado'];
  final cuando = revisado is String ? DateTime.tryParse(revisado) : null;
  if (cuando == null) throw const FormatException('no revisado');
  if (!json.containsKey('trm') || !json.containsKey('tasas')) {
    throw const FormatException('no trm or tasas');
  }
  return Dinero(
    revisado: cuando.toUtc(),
    trm: _opcional(json['trm'], _trm),
    tasas: _opcional(json['tasas'], _tasas),
  );
}

T? _opcional<T>(Object? raw, T Function(Map<Object?, Object?> raw) leer) {
  if (raw == null) return null;
  if (raw is! Map<Object?, Object?>) {
    throw const FormatException('not an object');
  }
  return leer(raw);
}

Trm _trm(Map<Object?, Object?> raw) {
  final valor = raw['valor'];
  if (valor is! num || !valor.isFinite || valor <= 0) {
    throw const FormatException('bad trm valor');
  }
  final fecha = _fecha(raw['fecha']);
  final hasta = raw['vigenteHasta'] == null
      ? null
      : _fecha(raw['vigenteHasta']);
  return Trm(
    valor: valor.toDouble(),
    fecha: fecha,
    vigenteHasta: hasta == null || hasta.isBefore(fecha) ? fecha : hasta,
    fuente: _fuente(raw['fuente']),
  );
}

Tasas _tasas(Map<Object?, Object?> raw) {
  final resolucion = raw['resolucion'];
  final modalidades = raw['modalidades'];
  if (resolucion is! String || modalidades is! List) {
    throw const FormatException('bad tasas');
  }
  return Tasas(
    resolucion: resolucion,
    vigenciaDesde: _fecha(raw['vigenciaDesde']),
    vigenciaHasta: _fecha(raw['vigenciaHasta']),
    fuente: _fuente(raw['fuente']),
    modalidades: [
      for (final m in modalidades)
        if (_modalidad(m) case final TasaModalidad leida) leida,
    ],
  );
}

TasaModalidad? _modalidad(Object? raw) {
  if (raw is! Map) return null;
  final nombre = raw['modalidad'];
  final ibc = raw['interesBancarioCorriente'];
  final usura = raw['usura'];
  if (nombre is! String || nombre.trim().isEmpty) return null;
  if (ibc is! num || usura is! num || !ibc.isFinite || !usura.isFinite) {
    return null;
  }
  return TasaModalidad(
    modalidad: nombre.trim(),
    interesBancarioCorriente: ibc.toDouble(),
    usura: usura.toDouble(),
  );
}

DineroFuente _fuente(Object? raw) {
  if (raw is! Map) throw const FormatException('no fuente');
  final nombre = raw['nombre'];
  final url = raw['url'];
  if (nombre is! String || nombre.trim().isEmpty) {
    throw const FormatException('no fuente nombre');
  }
  return DineroFuente(
    nombre: nombre.trim(),
    url: url is String && url.isNotEmpty ? url : null,
  );
}

DateTime _fecha(Object? raw) {
  final parsed = raw is String && RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(raw)
      ? DateTime.tryParse(raw)
      : null;
  if (parsed == null) throw const FormatException('bad fecha');
  return DateTime.utc(parsed.year, parsed.month, parsed.day);
}
