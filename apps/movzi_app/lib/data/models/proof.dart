import 'json_utils.dart';

/// The record that makes a delivery decidable in a dispute: the receiver's
/// OTP was accepted, photos exist, a signature exists, and the phone was
/// inside the dropoff geofence.
class JobProof {
  const JobProof({
    required this.id,
    required this.photoUrls,
    required this.capturedAt,
    this.signatureUrl,
    this.lat,
    this.lng,
    this.otpVerified = false,
    this.withinGeofence = false,
    this.distanceMeters,
    this.photosWaived = false,
    this.photosWaivedReason,
  });

  final String id;
  final List<String> photoUrls;
  final DateTime capturedAt;
  final String? signatureUrl;
  final double? lat;
  final double? lng;
  final bool otpVerified;
  final bool withinGeofence;

  /// Distance from the dropoff zone centre when the proof was taken.
  final double? distanceMeters;

  /// True when the delivery was closed without a photo because the phone could
  /// not take one. The customer sees this rather than an empty grid.
  final bool photosWaived;
  final String? photosWaivedReason;

  factory JobProof.fromJson(Map<String, Object?> json) {
    return JobProof(
      id: readString(json['id']),
      photoUrls: readStringList(json['photos'] ?? json['photoUrls']),
      capturedAt: readDateOr(json['capturedAt'] ?? json['createdAt'], DateTime.now().toUtc()),
      signatureUrl: readStringOrNull(json['signature'] ?? json['signatureUrl']),
      lat: readDoubleOrNull(json['lat']),
      lng: readDoubleOrNull(json['lng']),
      otpVerified: readBool(json['otpVerified']),
      withinGeofence: readBool(json['withinGeofence']),
      distanceMeters: readDoubleOrNull(json['distanceMeters']),
      photosWaived: readBool(json['photosWaived']),
      photosWaivedReason: readStringOrNull(json['photosWaivedReason']),
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'id': id,
        'photos': photoUrls,
        'capturedAt': capturedAt.toUtc().toIso8601String(),
        'signature': signatureUrl,
        'lat': lat,
        'lng': lng,
        'otpVerified': otpVerified,
        'withinGeofence': withinGeofence,
        'distanceMeters': distanceMeters,
        'photosWaived': photosWaived,
        'photosWaivedReason': photosWaivedReason,
      };
}
