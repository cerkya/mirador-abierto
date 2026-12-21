import 'dart:convert';
import 'dart:typed_data';

import 'package:equatable/equatable.dart';

import '../paraderos/geo.dart';

/// How many free wifi points the card shows.
const wifiShown = 3;

/// A point farther than this is not "cerca".
const wifiNearMeters = 2000.0;

/// A free public wifi point.
class WifiPunto extends Equatable {
  const WifiPunto({
    required this.id,
    required this.nombre,
    required this.punto,
    this.direccion,
    this.fuente,
  });

  final String id;
  final String nombre;
  final GeoPoint punto;
  final String? direccion;

  /// Who published the point, such as "Alcaldía de Pereira".
  final String? fuente;

  @override
  List<Object?> get props => [id, nombre, punto, direccion, fuente];
}

/// A point with how far it is from where the person is.
class WifiCerca extends Equatable {
  const WifiCerca(this.punto, this.metros);

  final WifiPunto punto;
  final double metros;

  @override
  List<Object?> get props => [punto, metros];
}

/// The wifi file as it is on the phone.
class WifiIndex {
  const WifiIndex({required this.puntos, this.generado});

  final DateTime? generado;
  final List<WifiPunto> puntos;

  /// The nearest [count] points within [maxMeters] of [origin], nearest first.
  List<WifiCerca> nearest(
    GeoPoint origin, {
    int count = wifiShown,
    double maxMeters = wifiNearMeters,
  }) {
    final found = <WifiCerca>[
      for (final p in puntos)
        if (haversineMeters(origin, p.punto) <= maxMeters)
          WifiCerca(p, haversineMeters(origin, p.punto)),
    ];
    found.sort((a, b) {
      final byDistance = a.metros.compareTo(b.metros);
      return byDistance != 0 ? byDistance : a.punto.id.compareTo(b.punto.id);
    });
    return found.take(count).toList();
  }
}

/// Reads the `GET /v1/wifi` body. Entries it cannot place are skipped;
/// anything that is not the file throws a [FormatException].
Future<WifiIndex> parseWifi(Uint8List bytes) async {
  final json = jsonDecode(utf8.decode(bytes));
  if (json is! Map || json['puntos'] is! List) {
    throw const FormatException('not a wifi file');
  }
  final generado = json['generado'];
  return WifiIndex(
    generado: generado is String ? DateTime.tryParse(generado)?.toUtc() : null,
    puntos: [
      for (final raw in json['puntos'] as List)
        if (_punto(raw) case final WifiPunto p) p,
    ],
  );
}

WifiPunto? _punto(Object? raw) {
  if (raw is! Map) return null;
  final id = raw['id'];
  final nombre = raw['nombre'];
  final lat = raw['lat'];
  final lon = raw['lon'];
  if (id is! String || id.isEmpty) return null;
  if (nombre is! String || nombre.trim().isEmpty) return null;
  if (lat is! num || lon is! num) return null;
  if (!lat.isFinite || !lon.isFinite) return null;
  if (lat.abs() > 90 || lon.abs() > 180) return null;
  final direccion = raw['direccion'];
  final fuente = raw['fuente'];
  return WifiPunto(
    id: id,
    nombre: nombre.trim(),
    punto: GeoPoint(lat.toDouble(), lon.toDouble()),
    direccion: direccion is String && direccion.trim().isNotEmpty
        ? direccion.trim()
        : null,
    fuente: fuente is String && fuente.trim().isNotEmpty ? fuente.trim() : null,
  );
}
