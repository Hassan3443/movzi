import 'driver_profile.dart';
import 'json_utils.dart';

enum UserRole { shipper, driver, ops, admin }

UserRole userRoleFromWire(String? wire) {
  switch (wire) {
    case 'driver':
      return UserRole.driver;
    case 'ops':
      return UserRole.ops;
    case 'admin':
      return UserRole.admin;
    case 'shipper':
    default:
      return UserRole.shipper;
  }
}

String userRoleToWire(UserRole role) {
  switch (role) {
    case UserRole.driver:
      return 'driver';
    case UserRole.ops:
      return 'ops';
    case UserRole.admin:
      return 'admin';
    case UserRole.shipper:
      return 'shipper';
  }
}

class User {
  const User({
    required this.id,
    required this.phone,
    required this.role,
    this.name,
    this.email,
    this.driverProfile,
  });

  final String id;
  final String phone;
  final String? name;

  /// Optional, and the address support replies to. The phone is the login.
  final String? email;
  final UserRole role;

  /// Present only when the API includes it, which is when the role is driver.
  final DriverProfile? driverProfile;

  String get displayName => (name == null || name!.trim().isEmpty) ? phone : name!;

  factory User.fromJson(Map<String, Object?> json) {
    final Map<String, Object?>? profile = json['driverProfile'] == null
        ? null
        : readMap(json['driverProfile']);
    return User(
      id: readString(json['id']),
      phone: readString(json['phone']),
      name: readStringOrNull(json['name']),
      email: readStringOrNull(json['email']),
      role: userRoleFromWire(readStringOrNull(json['role'])),
      driverProfile: profile == null ? null : DriverProfile.fromJson(profile),
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'id': id,
        'phone': phone,
        'name': name,
        'email': email,
        'role': userRoleToWire(role),
        if (driverProfile != null) 'driverProfile': driverProfile!.toJson(),
      };

  User copyWith({String? name, String? email, DriverProfile? driverProfile}) {
    return User(
      id: id,
      phone: phone,
      role: role,
      name: name ?? this.name,
      email: email ?? this.email,
      driverProfile: driverProfile ?? this.driverProfile,
    );
  }
}
