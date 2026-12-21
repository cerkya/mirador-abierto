import 'dart:math' as math;

import 'package:equatable/equatable.dart';

const double _earthRadiusMeters = 6371008.8;
const double _metersPerMinute = 80;

/// A latitude and longitude in degrees.
class GeoPoint extends Equatable {
  const GeoPoint(this.latitude, this.longitude);

  final double latitude;
  final double longitude;

  @override
  List<Object?> get props => [latitude, longitude];
}

/// The straight-line distance in metres between two points on the earth.
double haversineMeters(GeoPoint a, GeoPoint b) {
  final lat1 = _radians(a.latitude);
  final lat2 = _radians(b.latitude);
  final dLat = lat2 - lat1;
  final dLon = _radians(b.longitude - a.longitude);
  final h =
      math.pow(math.sin(dLat / 2), 2) +
      math.cos(lat1) * math.cos(lat2) * math.pow(math.sin(dLon / 2), 2);
  return 2 * _earthRadiusMeters * math.asin(math.sqrt(h));
}

double _radians(double degrees) => degrees * math.pi / 180;

/// Minutes on foot for [meters] at 80 metres a minute, never under one.
int walkingMinutes(double meters) =>
    math.max(1, (meters / _metersPerMinute).round());

/// "350 m" under a kilometre, "1,2 km" from a kilometre.
String distanceText(double meters) {
  if (meters >= 1000) return '${_kilometers(meters)} km';
  return '${_roundedMeters(meters)} m';
}

/// The distance as it is read aloud.
String distanceSpoken(double meters) {
  if (meters >= 1000) return '${_kilometers(meters)} kilómetros';
  return '${_roundedMeters(meters)} metros';
}

/// "1 minuto" or "4 minutos".
String minutesSpoken(int minutes) =>
    minutes == 1 ? '1 minuto' : '$minutes minutos';

int _roundedMeters(double meters) => math.max(10, (meters / 10).round() * 10);

String _kilometers(double meters) =>
    (meters / 1000).toStringAsFixed(1).replaceFirst('.', ',');
