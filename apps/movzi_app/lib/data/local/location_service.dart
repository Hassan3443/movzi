import 'dart:async';

import 'package:geolocator/geolocator.dart';

/// A position reading the app can store. [at] is device time in UTC.
class LocationFix {
  const LocationFix({
    required this.lat,
    required this.lng,
    required this.at,
    this.accuracyM,
  });

  final double lat;
  final double lng;
  final DateTime at;
  final double? accuracyM;
}

enum LocationPermissionState { granted, denied, deniedForever, serviceOff }

/// Thin wrapper over geolocator so the rest of the app never imports it and
/// the permission story lives in one place. A driver who refuses location can
/// still use the app; they just cannot be tracked or pass the POD geofence.
class LocationService {
  const LocationService();

  Future<LocationPermissionState> ensurePermission() async {
    final bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      return LocationPermissionState.serviceOff;
    }
    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    switch (permission) {
      case LocationPermission.always:
      case LocationPermission.whileInUse:
        return LocationPermissionState.granted;
      case LocationPermission.deniedForever:
        return LocationPermissionState.deniedForever;
      case LocationPermission.denied:
      case LocationPermission.unableToDetermine:
        return LocationPermissionState.denied;
    }
  }

  Future<LocationFix?> current() async {
    final LocationPermissionState state = await ensurePermission();
    if (state != LocationPermissionState.granted) {
      return null;
    }
    try {
      final Position position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 20),
        ),
      );
      return _toFix(position);
    } on TimeoutException {
      final Position? last = await Geolocator.getLastKnownPosition();
      return last == null ? null : _toFix(last);
    }
  }

  /// A stream for the active job. [distanceFilterMeters] keeps the ping count
  /// sane on a long trip: a stationary van sends nothing.
  Stream<LocationFix> watch({int distanceFilterMeters = 50}) {
    return Geolocator.getPositionStream(
      locationSettings: LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: distanceFilterMeters,
      ),
    ).map(_toFix);
  }

  /// Metres between two points, on the WGS-84 ellipsoid.
  double distanceMeters({
    required double fromLat,
    required double fromLng,
    required double toLat,
    required double toLng,
  }) {
    return Geolocator.distanceBetween(fromLat, fromLng, toLat, toLng);
  }

  LocationFix _toFix(Position position) {
    return LocationFix(
      lat: position.latitude,
      lng: position.longitude,
      at: position.timestamp.toUtc(),
      accuracyM: position.accuracy,
    );
  }
}
