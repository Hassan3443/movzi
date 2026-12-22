import 'json_utils.dart';

/// One supported service area, as the driver's preferences list it.
///
/// This is not the booking [Zone]: the preferences endpoint sends the name and
/// the city, not a map pin, because nothing on this screen draws a map.
class AreaZone {
  const AreaZone({required this.id, required this.name, this.nameAr, required this.city});

  final String id;
  final String name;
  final String? nameAr;
  final String city;

  String displayName(bool arabic) =>
      arabic && nameAr?.trim().isNotEmpty == true ? nameAr! : name;

  /// The city in the language of the screen: the area names are translated by the
  /// server, but the city was a plain string, so the Arabic interface printed
  /// "Cairo" and "Alexandria" under Arabic area names.
  String displayCity(bool arabic) {
    if (!arabic) return city;
    const Map<String, String> arabicNames = <String, String>{
      'Cairo': 'القاهرة',
      'Giza': 'الجيزة',
      'Alexandria': 'الإسكندرية',
      'Qalyubia': 'القليوبية',
    };
    return arabicNames[city] ?? city;
  }

  factory AreaZone.fromJson(Map<String, Object?> json) {
    return AreaZone(
      id: readString(json['id']),
      name: readString(json['name']),
      nameAr: readStringOrNull(json['nameAr']),
      city: readString(json['city']),
    );
  }
}

/// The areas a driver takes work in.
///
/// `all` is the default and means every supported area, which is what every
/// driver had before the preference existed. When it is false, [zoneIds] holds
/// the chosen areas and only offers picked up inside them reach the driver.
class DriverAreas {
  const DriverAreas({
    required this.all,
    required this.zoneIds,
    required this.zones,
  });

  final bool all;
  final Set<String> zoneIds;
  final List<AreaZone> zones;

  factory DriverAreas.fromJson(Map<String, Object?> json) {
    final List<Object?> rawZones =
        (json['zones'] as List<Object?>?) ?? const <Object?>[];
    final List<Object?> rawIds =
        (json['zoneIds'] as List<Object?>?) ?? const <Object?>[];
    return DriverAreas(
      all: json['all'] == true,
      zoneIds: rawIds.map((Object? e) => e.toString()).toSet(),
      zones: rawZones
          .whereType<Map<Object?, Object?>>()
          .map((Map<Object?, Object?> e) => AreaZone.fromJson(readMap(e)))
          .toList(growable: false),
    );
  }
}
