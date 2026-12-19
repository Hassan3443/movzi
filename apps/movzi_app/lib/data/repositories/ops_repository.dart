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

/// A job whose shipper says something went wrong. Ops reads his sentence, the
/// photos he attached, and decides what happens to the move.
class DisputeRow {
  const DisputeRow({
    required this.jobId,
    required this.route,
    required this.status,
    required this.reason,
    required this.photos,
    required this.shipper,
    required this.driver,
    required this.amount,
    required this.open,
    this.raisedAt,
    this.outcome,
    this.note,
    this.stars,
    this.comment,
  });

  final String jobId;

  /// The move as a reviewer says it: «مدينة نصر → مصر الجديدة». The row id is
  /// an internal name and never the title of a card.
  final String route;
  final String status;
  final String reason;
  final List<String> photos;
  final String? shipper;
  final String? driver;
  final int amount;
  final bool open;
  final DateTime? raisedAt;
  final String? outcome;
  final String? note;
  final int? stars;
  final String? comment;

  factory DisputeRow.fromJson(Map<String, Object?> json) => DisputeRow(
        jobId: readString(json['jobId']),
        route: <String?>[readStringOrNull(json['pickup']), readStringOrNull(json['dropoff'])]
            .whereType<String>()
            .join(' → '),
        status: readString(json['status']),
        reason: readStringOrNull(json['reason']) ?? '',
        photos: readStringList(json['photos']),
        shipper: readStringOrNull(json['shipper']),
        driver: readStringOrNull(json['driver']),
        amount: readInt(json['amount']),
        open: readBool(json['open'], fallback: true),
        raisedAt: readDate(json['raisedAt']),
        outcome: readStringOrNull(json['outcome']),
        note: readStringOrNull(json['note']),
        stars: json['stars'] == null ? null : readInt(json['stars']),
        comment: readStringOrNull(json['comment']),
      );
}

/// The ops side of the product: the queue of drivers waiting, and the two
/// decisions on them. The server gates every route to `ops` and `admin`; this
/// class adds no rule of its own, it just carries them.
class OpsRepository {
  OpsRepository(this._api);

  final ApiClient _api;

  /// Moves cancelled after pickup: the goods are with the driver until he takes
  /// them back, and this is where a dispute about that starts.
  Future<List<ReturnRow>> returns() async {
    final Map<String, Object?> body = await _api.get('/ops/returns');
    final List<Object?> rows = (body['returns'] as List<Object?>?) ?? const <Object?>[];
    return rows
        .whereType<Map<String, Object?>>()
        .map(ReturnRow.fromJson)
        .toList(growable: false);
  }

  Future<List<KycSubmission>> kycQueue({String status = 'submitted'}) async {
    final Map<String, Object?> body =
        await _api.get('/ops/kyc', query: <String, String>{'status': status});
    final List<Object?> queue = (body['queue'] as List<Object?>?) ?? const <Object?>[];
    return queue
        .whereType<Map<String, Object?>>()
        .map(KycSubmission.fromJson)
        .toList(growable: false);
  }

  /// Approving states that someone looked at every paper. The server refuses an
  /// approval that leaves one out, so the screen sends the papers whose image it
  /// actually showed.
  Future<void> approve(String driverId, {required List<String> reviewedPapers}) async {
    await _api.post(
      '/ops/kyc/$driverId/approve',
      body: <String, Object?>{'reviewedPapers': reviewedPapers},
    );
  }

  /// Open disputes first: the list is a work queue, not an archive.
  Future<List<DisputeRow>> disputes({int limit = 50}) async {
    final Map<String, Object?> body =
        await _api.get('/ops/disputes', query: <String, String>{'limit': '$limit'});
    final List<Object?> rows = (body['disputes'] as List<Object?>?) ?? const <Object?>[];
    return rows
        .whereType<Map<String, Object?>>()
        .map(DisputeRow.fromJson)
        .toList(growable: false);
  }

  /// Deciding a dispute is ops' call alone, and the note is what the two sides
  /// are told: an outcome with no words is the same dead end in reverse.
  Future<void> resolveDispute(String jobId, {required String outcome, required String note}) async {
    await _api.post('/ops/jobs/$jobId/resolve', body: <String, Object?>{
      'outcome': outcome,
      'note': note,
    });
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


/// One move waiting for its goods to come back.
class ReturnRow {
  const ReturnRow({
    required this.id,
    required this.driverName,
    required this.pickupAddress,
    required this.cancelledAt,
    required this.returnedAt,
    required this.payout,
  });

  final String id;
  final String? driverName;
  final String? pickupAddress;
  final DateTime? cancelledAt;

  /// Null until the driver records the return. That gap is the whole point of
  /// the board: a move whose goods are still in a van looks like a move whose
  /// goods came back unless the screen says which one it is.
  final DateTime? returnedAt;
  final int? payout;

  bool get isBack => returnedAt != null;

  factory ReturnRow.fromJson(Map<String, Object?> json) {
    return ReturnRow(
      id: readString(json['id']),
      driverName: readStringOrNull(json['driverName']),
      pickupAddress: readStringOrNull(json['pickupAddress']),
      cancelledAt: readDate(json['cancelledAt']),
      returnedAt: readDate(json['returnedAt']),
      payout: readIntOrNull(json['payout']),
    );
  }
}
