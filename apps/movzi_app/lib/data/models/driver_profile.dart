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

/// One paper's own state, from the submission: approved, pending, or rejected
/// with the reviewer's reason.
class KycPaperState {
  const KycPaperState({required this.status, this.reason});

  final String status;
  final String? reason;

  bool get isRejected => status == 'rejected';
  bool get isApproved => status == 'approved';

  factory KycPaperState.fromJson(Map<String, Object?> json) => KycPaperState(
        status: readString(json['status']),
        reason: readStringOrNull(json['reason']),
      );
}

class DriverProfile {
  const DriverProfile({
    required this.id,
    required this.kycStatus,
    this.kycReason,
    this.vehicleCode,
    this.plate,
    this.photoUrl,
    this.ratingAvg = 0,
    this.jobsCompleted = 0,
    this.rejectionReason,
    this.available = false,
    this.zoneId,
    this.papers = const <String, KycPaperState>{},
    this.paperUrls = const <String, String>{},
  });

  final String id;
  final KycStatus kycStatus;

  /// What the reviewer wrote when he rejected the papers. The driver reads it:
  /// a rejection with no reason is a wall, not a next step.
  final String? kycReason;
  final String? vehicleCode;
  final String? plate;
  final String? photoUrl;

  /// Mean of the last ratings, 0 when the driver has none yet.
  final double ratingAvg;
  final int jobsCompleted;
  final String? rejectionReason;
  final bool available;
  final String? zoneId;

  /// Per-paper state, keyed by the wire name of the document.
  final Map<String, KycPaperState> papers;

  /// The papers already submitted, so the form can reopen with the accepted
  /// ones in place and only the rejected one to redo.
  final Map<String, String> paperUrls;

  bool get canTakeJobs => kycStatus == KycStatus.approved;

  factory DriverProfile.fromJson(Map<String, Object?> json) {
    return DriverProfile(
      id: readString(json['id'] ?? json['driverId']),
      kycStatus: kycStatusFromWire(readStringOrNull(json['kycStatus'])),
      kycReason: readStringOrNull(json['kycReason']),
      vehicleCode: readStringOrNull(json['vehicleCode']),
      plate: readStringOrNull(json['plate']),
      photoUrl: readStringOrNull(json['photoUrl'] ?? json['photo']),
      ratingAvg: readDouble(json['ratingAvg']),
      jobsCompleted: readInt(json['jobsCompleted']),
      rejectionReason: readStringOrNull(json['rejectionReason']),
      available: readBool(json['available']),
      zoneId: readStringOrNull(json['zoneId']),
      papers: _papersFromJson(json['kycSubmission']),
      paperUrls: _paperUrlsFromJson(json['kycSubmission']),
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
        'kycSubmission': <String, Object?>{
          'documents': <String, Object?>{
            for (final MapEntry<String, KycPaperState> e in papers.entries)
              paperWireName(e.key): <String, Object?>{'status': e.value.status, 'reason': e.value.reason},
          },
        },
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

/// The review names a paper one way (`idFront`) and the upload form and its
/// stored URLs name it another (`id_front`). One key space, or a paper's state
/// is looked up under a name it was never filed under and reads as missing.
const Map<String, String> kPaperWireKeys = <String, String>{
  'idFront': 'id_front',
  'idBack': 'id_back',
  'licence': 'licence',
  'vehicleRegistration': 'vehicle_registration',
  'vehiclePhoto': 'vehicle_photo',
};

String paperWireName(String formKey) {
  for (final MapEntry<String, String> e in kPaperWireKeys.entries) {
    if (e.value == formKey) return e.key;
  }
  return formKey;
}

/// Reads `kycSubmission.documents` when the API sends it. Absent means the
/// submission predates per-paper states, which is not an error.
Map<String, KycPaperState> _papersFromJson(Object? submission) {
  if (submission is! Map<String, Object?>) return const <String, KycPaperState>{};
  final Object? documents = submission['documents'];
  if (documents is! Map<String, Object?>) return const <String, KycPaperState>{};
  return <String, KycPaperState>{
    for (final MapEntry<String, Object?> e in documents.entries)
      if (e.value is Map<String, Object?>)
        kPaperWireKeys[e.key] ?? e.key: KycPaperState.fromJson(e.value! as Map<String, Object?>),
  };
}

Map<String, String> _paperUrlsFromJson(Object? submission) {
  if (submission is! Map<String, Object?>) return const <String, String>{};
  final Object? urls = submission['paperUrls'];
  if (urls is! Map<String, Object?>) return const <String, String>{};
  return <String, String>{
    for (final MapEntry<String, Object?> e in urls.entries)
      if (e.value is String && (e.value! as String).isNotEmpty) e.key: e.value! as String,
  };
}
