import 'package:flutter_test/flutter_test.dart';
import 'package:mirador/src/paraderos/geo.dart';

void main() {
  group('haversineMeters', () {
    test('is zero for the same point and symmetric', () {
      const a = GeoPoint(4.6, -74.1);
      const b = GeoPoint(4.7, -74.0);
      expect(haversineMeters(a, a), 0);
      expect(haversineMeters(a, b), closeTo(haversineMeters(b, a), 1e-6));
    });

    test('one degree of latitude is about 111.2 km', () {
      final d = haversineMeters(const GeoPoint(4, -74), const GeoPoint(5, -74));
      expect(d, closeTo(111195, 100));
    });

    test('Portal Norte to Portal Sur in Bogotá is about 23.8 km', () {
      final d = haversineMeters(
        const GeoPoint(4.754623, -74.046045),
        const GeoPoint(4.5946, -74.1888),
      );
      expect(d, closeTo(23810, 50));
    });

    test('a block north-south and east-west at 4.6 N', () {
      final ns = haversineMeters(
        const GeoPoint(4.6, -74.1),
        const GeoPoint(4.601, -74.1),
      );
      final ew = haversineMeters(
        const GeoPoint(4.6, -74.1),
        const GeoPoint(4.6, -74.101),
      );
      expect(ns, closeTo(111.2, 0.5));
      expect(ew, closeTo(110.9, 0.5));
    });
  });

  group('walkingMinutes', () {
    test('is 80 metres a minute, rounded, and never under one', () {
      expect(walkingMinutes(0), 1);
      expect(walkingMinutes(30), 1);
      expect(walkingMinutes(350), 4);
      expect(walkingMinutes(560), 7);
      expect(walkingMinutes(700), 9);
      expect(walkingMinutes(1000), 13);
    });
  });

  group('distance text', () {
    test('under a kilometre it is metres to the nearest ten', () {
      expect(distanceText(347), '350 m');
      expect(distanceText(0), '10 m');
      expect(distanceText(994), '990 m');
    });

    test('from a kilometre it is kilometres with a decimal comma', () {
      expect(distanceText(1000), '1,0 km');
      expect(distanceText(1249), '1,2 km');
      expect(distanceText(12840), '12,8 km');
    });

    test('spoken distance says metres or kilometres in full', () {
      expect(distanceSpoken(347), '350 metros');
      expect(distanceSpoken(1249), '1,2 kilómetros');
    });

    test('spoken minutes agree in number', () {
      expect(minutesSpoken(1), '1 minuto');
      expect(minutesSpoken(4), '4 minutos');
    });
  });
}
