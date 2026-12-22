import 'package:url_launcher/url_launcher.dart';

import '../../data/local/driver_prefs.dart';

/// Opens a turn in the maps app the driver chose on this phone.
///
/// The choice is a phone habit, so it is read here at the moment of use rather
/// than passed down through the widget tree: a driver who switched to Waze in
/// settings expects the next turn to open in Waze, including from a screen that
/// was already on screen when they switched.
Future<Uri?> navigationUri({
  String? address,
  double? lat,
  double? lng,
  bool directions = true,
}) async {
  final String app = await DriverPrefs().navApp();
  final bool hasPoint = lat != null && lng != null;
  final String? query = (address == null || address.trim().isEmpty) ? null : address.trim();
  if (!hasPoint && query == null) {
    return null;
  }
  switch (app) {
    case 'waze':
      return hasPoint
          ? Uri.parse('https://waze.com/ul?ll=$lat,$lng&navigate=yes')
          : Uri.parse('https://waze.com/ul?q=${Uri.encodeComponent(query!)}&navigate=yes');
    case 'apple':
      return hasPoint
          ? Uri.parse('https://maps.apple.com/?daddr=$lat,$lng&dirflg=d')
          : Uri.parse('https://maps.apple.com/?q=${Uri.encodeComponent(query!)}&dirflg=d');
    case 'google':
    case 'system':
    default:
      // No preference, or the phone's own default: a Google Maps link is the
      // one address every phone and browser knows how to hand on.
      if (hasPoint) {
        return Uri.parse(directions
            ? 'https://www.google.com/maps/dir/?api=1&destination=$lat,$lng'
            : 'https://www.google.com/maps/search/?api=1&query=$lat,$lng');
      }
      return Uri.parse(
          'https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent(query!)}');
  }
}

/// True when a maps app took the route; false means the phone had nothing to
/// open it with, which the caller says out loud instead of doing nothing.
Future<bool> openNavigation({
  String? address,
  double? lat,
  double? lng,
  bool directions = true,
}) async {
  final Uri? uri = await navigationUri(address: address, lat: lat, lng: lng, directions: directions);
  if (uri == null) {
    return false;
  }
  return launchUrl(uri, mode: LaunchMode.externalApplication);
}
