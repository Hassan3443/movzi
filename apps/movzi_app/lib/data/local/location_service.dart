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
    // On the web none of these three calls is a plugin method: geolocator answers them
    // through the browser's Permissions API, and an engine that does not implement one
    // throws instead of answering. A throw here used to escape the trip screen's ping and
    // take the timer with it, so every failure below is a state, never an exception: an
    // unsupported service check counts as enabled, and the position call that follows is
    // what actually fails, with a reason the driver can act on.
    bool serviceEnabled = true;
    try {
      serviceEnabled = await Geolocator.isLocationServiceEnabled();
    } on Object {
      serviceEnabled = true;
    }
    if (!serviceEnabled) {
      return LocationPermissionState.serviceOff;
    }
    LocationPermission permission;
    try {
      permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
    } on Object {
      // No Permissions API: let the position call decide, and report a refusal as a denial.
      permission = LocationPermission.whileInUse;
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

  /// The control behind a location error: an error that names a fix should be
  /// able to open the setting it names. Best effort - a platform that cannot
  /// answer leaves the driver with the instruction, which is where he started.
  Future<void> openSettings() async {
    try {
      await Geolocator.openLocationSettings();
      return;
    } on Object {
      // fall through to the app's own page
    }
    try {
      await Geolocator.openAppSettings();
    } on Object {
      // nothing more to offer
    }
  }

  Future<LocationFix?> current() async {
    final LocationPermissionState state = await ensurePermission();
    if (state != LocationPermissionState.granted) {
      return null;
    }
    try {
      final Position position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
        timeLimit: const Duration(seconds: 20),
      );
      return _toFix(position);
    } on Object {
      // A timeout, a refusal the browser reports late, or a platform that cannot answer:
      // fall back to the last known fix, and otherwise report no fix. Never throw at the
      // caller, which is a timer.
      try {
        final Position? last = await Geolocator.getLastKnownPosition();
        return last == null ? null : _toFix(last);
      } on Object {
        return null;
      }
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
