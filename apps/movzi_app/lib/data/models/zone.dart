import 'json_utils.dart';

/// A named service area. The API seeds 14 of them across Greater Cairo and
/// Alexandria; the app never invents one.
class Zone {
  const Zone({
    required this.id,
    required this.name,
    this.nameAr,
    required this.city,
    required this.lat,
    required this.lng,
  });

  final String id;
  final String name;
  final String? nameAr;
  String displayName(bool arabic) => arabic && nameAr?.trim().isNotEmpty == true ? nameAr! : name;

  /// The city in the language of the screen.
  ///
  /// The zone's own name is translated by the server, but the city it belongs to is
  /// a plain string, so the Arabic interface was printing "Cairo" and "Alexandria"
  /// under Arabic area names. These are system-defined labels, not anything a user
  /// typed: a customer's own address text is never touched by this.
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
  final String city;
  final double lat;
  final double lng;

  factory Zone.fromJson(Map<String, Object?> json) {
    return Zone(
      id: readString(json['id']),
      name: readString(json['name']),
      nameAr: readStringOrNull(json['nameAr']),
      city: readString(json['city']),
      lat: readDouble(json['lat']),
      lng: readDouble(json['lng']),
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'id': id,
        'name': name,
        if (nameAr != null) 'nameAr': nameAr,
        'city': city,
        'lat': lat,
        'lng': lng,
      };

  /// Zones are shown as "Name, City" so two Sheikh Zayeds are distinguishable.
  String label({required bool arabic}) =>
      // The city is stored in Latin and was being printed inside an Arabic
      // label: "المعادي، Cairo". In Arabic the zone name already says the city,
      // so the Latin half is dropped rather than transliterated.
      arabic || city.isEmpty
          ? displayName(arabic)
          : '${displayName(arabic)}, $city';

  @override
  bool operator ==(Object other) => other is Zone && other.id == id;

  @override
  int get hashCode => id.hashCode;
}
