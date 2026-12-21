import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../hoy/hoy_http.dart';
import 'geo.dart';

/// The bike lanes file download. It is the same fixed request for everyone:
/// no query, no body, nothing about the person or where they are.
class HttpCiclorrutasApi {
  HttpCiclorrutasApi({
    http.Client? client,
    String baseUrl = miradorApiBase,
    Duration timeout = const Duration(seconds: 60),
  }) : _http = HoyHttp(client: client, baseUrl: baseUrl, timeout: timeout);

  final HoyHttp _http;

  /// Asks for the file, sending [etag] so an unchanged one is not sent again.
  Future<HoyFileResponse> fetch({String? etag}) =>
      _http.getFile('/v1/ciclorrutas', etag: etag);
}

/// One bike lane: its points and the box around them.
class Ciclorruta {
  Ciclorruta({required this.id, required this.puntos})
    : sur = puntos.map((p) => p.latitude).reduce(math.min),
      norte = puntos.map((p) => p.latitude).reduce(math.max),
      oeste = puntos.map((p) => p.longitude).reduce(math.min),
      este = puntos.map((p) => p.longitude).reduce(math.max);

  final String id;
  final List<GeoPoint> puntos;
  final double sur;
  final double norte;
  final double oeste;
  final double este;
}

/// Bogotá's bike lane network as kept on the phone.
class RedCiclorrutas {
  RedCiclorrutas({required this.lineas, this.generado});

  final List<Ciclorruta> lineas;
  final DateTime? generado;

  /// The lanes whose box touches the area between the given edges.
  List<Ciclorruta> en({
    required double sur,
    required double oeste,
    required double norte,
    required double este,
  }) => [
    for (final l in lineas)
      if (l.sur <= norte &&
          l.norte >= sur &&
          l.oeste <= este &&
          l.este >= oeste)
        l,
  ];
}

/// Reads the `GET /v1/ciclorrutas` body. Lanes with fewer than two readable
/// points are skipped; anything that is not the file throws a
/// [FormatException].
Future<RedCiclorrutas> parseCiclorrutas(Uint8List bytes) async {
  final json = jsonDecode(utf8.decode(bytes));
  if (json is! Map || json['ciclorrutas'] is! List) {
    throw const FormatException('not a bike lanes file');
  }
  final generado = json['generado'];
  return RedCiclorrutas(
    generado: generado is String ? DateTime.tryParse(generado)?.toUtc() : null,
    lineas: [
      for (final raw in json['ciclorrutas'] as List)
        if (_ciclorruta(raw) case final Ciclorruta l) l,
    ],
  );
}

Ciclorruta? _ciclorruta(Object? raw) {
  if (raw is! Map) return null;
  final id = raw['id'];
  final coordenadas = raw['coordenadas'];
  if (id is! String || coordenadas is! List || coordenadas.length < 2) {
    return null;
  }
  final puntos = <GeoPoint>[];
  for (final c in coordenadas) {
    if (c is! List || c.length != 2) return null;
    final [lon, lat] = c;
    if (lon is! num || lat is! num || !lon.isFinite || !lat.isFinite) {
      return null;
    }
    puntos.add(GeoPoint(lat.toDouble(), lon.toDouble()));
  }
  return Ciclorruta(id: id, puntos: puntos);
}
