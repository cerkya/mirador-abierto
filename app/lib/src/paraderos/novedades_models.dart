import 'dart:convert';

import 'package:equatable/equatable.dart';

/// The heading of the service news block.
const novedadesTitulo = 'Novedades del servicio';

/// What an item with more to read says before it opens.
const novedadesVerMas = 'Toca para leer más';

/// What an open item says.
const novedadesVerMenos = 'Toca para cerrar';

/// Said before the routes an item touches.
const novedadesRutas = 'Rutas:';

/// One service notice in force at a stop: a closure, a detour or a delay.
class Novedad extends Equatable {
  const Novedad({
    required this.titulo,
    required this.efecto,
    required this.rutas,
    this.detalle,
    this.desde,
    this.hasta,
  });

  final String titulo;
  final String? detalle;

  /// The GTFS-RT effect as the server sends it, such as `DETOUR`.
  final String efecto;

  /// The route codes it touches; empty when it is about the stop itself.
  final List<String> rutas;
  final DateTime? desde;
  final DateTime? hasta;

  @override
  List<Object?> get props => [titulo, detalle, efecto, rutas, desde, hasta];
}

/// The service news the server gave for one stop.
class NovedadesParada extends Equatable {
  const NovedadesParada(this.paraderoId, this.novedades);

  final String paraderoId;
  final List<Novedad> novedades;

  @override
  List<Object?> get props => [paraderoId, novedades];
}

DateTime? _fecha(Object? raw) =>
    raw is String ? DateTime.tryParse(raw)?.toLocal() : null;

String? _texto(Object? raw) =>
    raw is String && raw.trim().isNotEmpty ? raw.trim() : null;

/// Reads the `GET /v1/paraderos/:id/novedades` body in the server's order.
/// Items it cannot read are skipped; anything that is not that answer throws
/// a [FormatException].
List<Novedad> parseNovedades(String body) {
  final json = jsonDecode(body);
  if (json is! Map || json['novedades'] is! List) {
    throw const FormatException('not a service news answer');
  }
  return [
    for (final raw in json['novedades'] as List)
      if (raw is Map)
        if (_texto(raw['titulo']) case final String titulo)
          Novedad(
            titulo: titulo,
            detalle: _texto(raw['detalle']),
            efecto: _texto(raw['efecto']) ?? 'UNKNOWN_EFFECT',
            rutas: [
              if (raw['rutas'] case final List<Object?> rutas)
                for (final ruta in rutas)
                  if (_texto(ruta) case final String codigo) codigo,
            ],
            desde: _fecha(raw['desde']),
            hasta: _fecha(raw['hasta']),
          ),
  ];
}
