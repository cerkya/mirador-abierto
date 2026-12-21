import 'dart:async';

import 'package:geolocator/geolocator.dart';

import 'geo.dart';

/// Where the permission and the GPS stand when the person asks for stops.
enum LocationAccess { granted, denied, deniedForever, serviceOff }

/// The phone's location, asked only when the person taps for it.
abstract interface class DeviceLocation {
  /// Asks for the permission if it was not given and reports where it stands.
  Future<LocationAccess> request();

  /// Reports where the permission stands without ever asking for it.
  Future<LocationAccess> check();

  /// The current position, or null when the phone cannot give one in time.
  Future<GeoPoint?> current();

  /// Opens the phone's settings for this app.
  Future<void> openSettings();
}

/// Maps the plugin's permission and the GPS switch to a [LocationAccess].
LocationAccess accessFor(
  LocationPermission permission, {
  required bool serviceEnabled,
}) => switch (permission) {
  LocationPermission.deniedForever => LocationAccess.deniedForever,
  LocationPermission.denied ||
  LocationPermission.unableToDetermine => LocationAccess.denied,
  LocationPermission.whileInUse || LocationPermission.always =>
    serviceEnabled ? LocationAccess.granted : LocationAccess.serviceOff,
};

class GeolocatorDeviceLocation implements DeviceLocation {
  const GeolocatorDeviceLocation({
    this.timeLimit = const Duration(seconds: 15),
    this.maxLastKnownAge = const Duration(minutes: 30),
    this.currentPosition = _currentPosition,
    this.lastKnownPosition = Geolocator.getLastKnownPosition,
    this.now = DateTime.now,
    this.checkPermission = Geolocator.checkPermission,
    this.requestPermission = Geolocator.requestPermission,
    this.serviceEnabled = Geolocator.isLocationServiceEnabled,
  });

  final Duration timeLimit;

  /// How old the phone's last known position may be when no fresh fix
  /// arrives in [timeLimit], for example indoors where GPS cannot see the sky.
  final Duration maxLastKnownAge;

  final Future<Position> Function(LocationSettings settings) currentPosition;
  final Future<Position?> Function() lastKnownPosition;
  final DateTime Function() now;
  final Future<LocationPermission> Function() checkPermission;
  final Future<LocationPermission> Function() requestPermission;
  final Future<bool> Function() serviceEnabled;

  static Future<Position> _currentPosition(LocationSettings settings) =>
      Geolocator.getCurrentPosition(locationSettings: settings);

  @override
  Future<LocationAccess> request() async {
    var permission = await checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await requestPermission();
    }
    return accessFor(permission, serviceEnabled: await serviceEnabled());
  }

  @override
  Future<LocationAccess> check() async => accessFor(
    await checkPermission(),
    serviceEnabled: await serviceEnabled(),
  );

  @override
  Future<GeoPoint?> current() async {
    try {
      final position = await currentPosition(
        LocationSettings(accuracy: LocationAccuracy.high, timeLimit: timeLimit),
      );
      return GeoPoint(position.latitude, position.longitude);
    } on Object {
      return _recentLastKnown();
    }
  }

  Future<GeoPoint?> _recentLastKnown() async {
    try {
      final position = await lastKnownPosition();
      if (position == null) return null;
      if (now().difference(position.timestamp) > maxLastKnownAge) return null;
      return GeoPoint(position.latitude, position.longitude);
    } on Object {
      return null;
    }
  }

  @override
  Future<void> openSettings() async {
    await Geolocator.openAppSettings();
  }
}
