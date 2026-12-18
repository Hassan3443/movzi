import '../api/api_client.dart';
import '../models/json_utils.dart';

/// One driver waiting to be reviewed, with the papers he sent.
class KycSubmission {
  const KycSubmission({
    required this.driverId,
    required this.name,
    required this.phone,
    required this.plate,
    required this.vehicleCode,
    required this.status,
    required this.submittedAt,
    required this.documents,
    this.reason,
  });

  final String driverId;
  final String name;
  final String phone;
  final String plate;
  final String vehicleCode;
  final String status;
  final DateTime submittedAt;
  final Map<String, String?> documents;
  final String? reason;

  factory KycSubmission.fromJson(Map<String, Object?> json) {
    final Map<String, Object?> docs = readMap(json['documents']);
    return KycSubmission(
      driverId: readString(json['driverId']),
      name: readString(json['name']),
      phone: readString(json['phone']),
      plate: readString(json['plate']),
      vehicleCode: readString(json['vehicleCode']),
      status: readString(json['status']),
      submittedAt: readDateOr(json['submittedAt'], DateTime.now().toUtc()),
      documents: <String, String?>{
        for (final String key in <String>[
          'idFront',
          'idBack',
          'licence',
          'vehicleRegistration',
          'vehiclePhoto',
        ])
          key: readStringOrNull(docs[key]),
      },
      reason: readStringOrNull(json['reason']),
    );
  }
}

/// The ops side of the product: the queue of drivers waiting, and the two
/// decisions on them. The server gates every route to `ops` and `admin`; this
/// class adds no rule of its own, it just carries them.
class OpsRepository {
  OpsRepository(this._api);

  final ApiClient _api;

  Future<List<KycSubmission>> kycQueue({String status = 'submitted'}) async {
    final Map<String, Object?> body =
        await _api.get('/ops/kyc', query: <String, String>{'status': status});
    final List<Object?> queue = (body['queue'] as List<Object?>?) ?? const <Object?>[];
    return queue
        .whereType<Map<String, Object?>>()
        .map(KycSubmission.fromJson)
        .toList(growable: false);
  }

  Future<void> approve(String driverId) async {
    await _api.post('/ops/kyc/$driverId/approve');
  }

  /// [paper] names the document the reason is about, so the driver's screen can
  /// say which one to retake instead of marking all five.
  Future<void> reject(String driverId, String reason, {String? paper}) async {
    await _api.post('/ops/kyc/$driverId/reject', body: <String, Object?>{
      'reason': reason,
      if (paper != null) 'paper': paper,
    });
  }
}
