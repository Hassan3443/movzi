import 'json_utils.dart';

/// KYC lifecycle for a driver account. `pendingKyc` is the state a new driver
/// lands in at OTP verify; `submitted` is after the papers are uploaded;
/// `approved` is the only state that can take jobs.
enum KycStatus { pendingKyc, submitted, approved, rejected }

KycStatus kycStatusFromWire(String? wire) {
  switch (wire) {
    case 'submitted':
      return KycStatus.submitted;
    case 'approved':
      return KycStatus.approved;
    case 'rejected':
      return KycStatus.rejected;
    case 'pending_kyc':
    case 'pendingKyc':
    default:
      return KycStatus.pendingKyc;
  }
}

String kycStatusToWire(KycStatus status) {
  switch (status) {
    case KycStatus.submitted:
      return 'submitted';
    case KycStatus.approved:
      return 'approved';
    case KycStatus.rejected:
      return 'rejected';
    case KycStatus.pendingKyc:
      return 'pending_kyc';
  }
}

class DriverProfile {
  const DriverProfile({
    required this.id,
    required this.kycStatus,
    this.vehicleCode,
    this.plate,
    this.photoUrl,
    this.ratingAvg = 0,
    this.jobsCompleted = 0,
    this.rejectionReason,
    this.available = false,
    this.zoneId,
  });

  final String id;
  final KycStatus kycStatus;
  final String? vehicleCode;
  final String? plate;
  final String? photoUrl;

  /// Mean of the last ratings, 0 when the driver has none yet.
  final double ratingAvg;
  final int jobsCompleted;
  final String? rejectionReason;
  final bool available;
  final String? zoneId;

  bool get canTakeJobs => kycStatus == KycStatus.approved;

  factory DriverProfile.fromJson(Map<String, Object?> json) {
    return DriverProfile(
      id: readString(json['id'] ?? json['driverId']),
      kycStatus: kycStatusFromWire(readStringOrNull(json['kycStatus'])),
      vehicleCode: readStringOrNull(json['vehicleCode']),
      plate: readStringOrNull(json['plate']),
      photoUrl: readStringOrNull(json['photoUrl'] ?? json['photo']),
      ratingAvg: readDouble(json['ratingAvg']),
      jobsCompleted: readInt(json['jobsCompleted']),
      rejectionReason: readStringOrNull(json['rejectionReason']),
      available: readBool(json['available']),
      zoneId: readStringOrNull(json['zoneId']),
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'id': id,
        'kycStatus': kycStatusToWire(kycStatus),
        'vehicleCode': vehicleCode,
        'plate': plate,
        'photoUrl': photoUrl,
        'ratingAvg': ratingAvg,
        'jobsCompleted': jobsCompleted,
        'rejectionReason': rejectionReason,
        'available': available,
        'zoneId': zoneId,
      };

  DriverProfile copyWith({
    KycStatus? kycStatus,
    String? vehicleCode,
    String? plate,
    String? photoUrl,
    String? rejectionReason,
    bool? available,
    String? zoneId,
  }) {
    return DriverProfile(
      id: id,
      kycStatus: kycStatus ?? this.kycStatus,
      vehicleCode: vehicleCode ?? this.vehicleCode,
      plate: plate ?? this.plate,
      photoUrl: photoUrl ?? this.photoUrl,
      ratingAvg: ratingAvg,
      jobsCompleted: jobsCompleted,
      rejectionReason: rejectionReason ?? this.rejectionReason,
      available: available ?? this.available,
      zoneId: zoneId ?? this.zoneId,
    );
  }
}
