import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:mirador/src/paraderos/device_location.dart';
import 'package:mirador/src/paraderos/geo.dart';

void main() {
  group('accessFor', () {
    test('while in use and always are granted when the GPS is on', () {
      for (final p in [
        LocationPermission.whileInUse,
        LocationPermission.always,
      ]) {
        expect(
          accessFor(p, serviceEnabled: true),
          LocationAccess.granted,
          reason: '$p',
        );
      }
    });

    test('a granted permission with the GPS off is serviceOff', () {
      expect(
        accessFor(LocationPermission.whileInUse, serviceEnabled: false),
        LocationAccess.serviceOff,
      );
    });

    test('denied and undetermined are denied', () {
      for (final p in [
        LocationPermission.denied,
        LocationPermission.unableToDetermine,
      ]) {
        expect(accessFor(p, serviceEnabled: true), LocationAccess.denied);
      }
    });

    test('deniedForever is its own answer, GPS or not', () {
      for (final on in [true, false]) {
        expect(
          accessFor(LocationPermission.deniedForever, serviceEnabled: on),
          LocationAccess.deniedForever,
        );
      }
    });

    test('no permission wins over a GPS that is off', () {
      expect(
        accessFor(LocationPermission.denied, serviceEnabled: false),
        LocationAccess.denied,
      );
    });
  });

  group('GeolocatorDeviceLocation.current', () {
    final now = DateTime(2026, 12, 1, 12);

    Position at(double lat, double lon, DateTime when) => Position(
      latitude: lat,
      longitude: lon,
      timestamp: when,
      accuracy: 300,
      altitude: 0,
      altitudeAccuracy: 0,
      heading: 0,
      headingAccuracy: 0,
      speed: 0,
      speedAccuracy: 0,
    );

    Future<Position> timesOut() => Future.error(TimeoutException('no fix'));

    test('a fresh fix is used as is', () async {
      final location = GeolocatorDeviceLocation(
        currentPosition: (_) async => at(4.61, -74.08, now),
        lastKnownPosition: () async => at(1, 1, now),
        now: () => now,
      );

      expect(await location.current(), const GeoPoint(4.61, -74.08));
    });

    test(
      'without a fresh fix in time, a last known position under 30 minutes old is used',
      () async {
        final location = GeolocatorDeviceLocation(
          currentPosition: (_) => timesOut(),
          lastKnownPosition: () async =>
              at(4.6, -74.07, now.subtract(const Duration(minutes: 29))),
          now: () => now,
        );

        expect(await location.current(), const GeoPoint(4.6, -74.07));
      },
    );

    test('a last known position older than 30 minutes is not used', () async {
      final location = GeolocatorDeviceLocation(
        currentPosition: (_) => timesOut(),
        lastKnownPosition: () async =>
            at(4.6, -74.07, now.subtract(const Duration(minutes: 31))),
        now: () => now,
      );

      expect(await location.current(), isNull);
    });

    test('no fresh fix and no last known position gives null', () async {
      final failing = GeolocatorDeviceLocation(
        currentPosition: (_) => timesOut(),
        lastKnownPosition: () => Future.error(Exception('no service')),
        now: () => now,
      );
      final empty = GeolocatorDeviceLocation(
        currentPosition: (_) => timesOut(),
        lastKnownPosition: () async => null,
        now: () => now,
      );

      expect(await failing.current(), isNull);
      expect(await empty.current(), isNull);
    });

    test('the fresh fix asks for high accuracy within 15 seconds', () async {
      LocationSettings? asked;
      final location = GeolocatorDeviceLocation(
        currentPosition: (settings) async {
          asked = settings;
          return at(4.61, -74.08, now);
        },
        lastKnownPosition: () async => null,
        now: () => now,
      );

      await location.current();

      expect(asked?.accuracy, LocationAccuracy.high);
      expect(asked?.timeLimit, const Duration(seconds: 15));
    });
  });

  group('GeolocatorDeviceLocation.check', () {
    test('reports the permission and never asks for it', () async {
      var asked = 0;
      GeolocatorDeviceLocation con(LocationPermission permission) =>
          GeolocatorDeviceLocation(
            checkPermission: () async => permission,
            requestPermission: () async {
              asked++;
              return LocationPermission.whileInUse;
            },
            serviceEnabled: () async => true,
          );

      expect(
        await con(LocationPermission.denied).check(),
        LocationAccess.denied,
      );
      expect(
        await con(LocationPermission.whileInUse).check(),
        LocationAccess.granted,
      );
      expect(asked, 0);
    });

    test('request still asks when the permission was not given', () async {
      var asked = 0;
      final location = GeolocatorDeviceLocation(
        checkPermission: () async => LocationPermission.denied,
        requestPermission: () async {
          asked++;
          return LocationPermission.whileInUse;
        },
        serviceEnabled: () async => true,
      );

      expect(await location.request(), LocationAccess.granted);
      expect(asked, 1);
    });
  });
}
