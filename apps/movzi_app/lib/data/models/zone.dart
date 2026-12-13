import 'json_utils.dart';

/// A named service area. The API seeds 14 of them across Greater Cairo and
/// Alexandria; the app never invents one.
class Zone {
  const Zone({
    required this.id,
    required this.name,
    required this.city,
    required this.lat,
    required this.lng,
  });

  final String id;
  final String name;
  final String city;
  final double lat;
  final double lng;

  factory Zone.fromJson(Map<String, Object?> json) {
    return Zone(
      id: readString(json['id']),
      name: readString(json['name']),
      city: readString(json['city']),
      lat: readDouble(json['lat']),
      lng: readDouble(json['lng']),
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'id': id,
        'name': name,
        'city': city,
        'lat': lat,
        'lng': lng,
      };

  /// Zones are shown as "Name, City" so two Sheikh Zayeds are distinguishable.
  String label({required bool arabic}) => city.isEmpty ? name : '$name، $city';

  @override
  bool operator ==(Object other) => other is Zone && other.id == id;

  @override
  int get hashCode => id.hashCode;
}
