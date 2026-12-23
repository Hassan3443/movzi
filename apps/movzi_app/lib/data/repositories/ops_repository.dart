import '../api/api_client.dart';
import '../models/json_utils.dart';

/// One driver waiting to be reviewed, with the papers he sent.
class KycSubmission {
  const KycSubmission({
    this.submissionId,
    required this.driverId,
    required this.name,
    required this.phone,
    required this.plate,
    required this.vehicleCode,
    required this.status,
    required this.submittedAt,
    required this.documents,
    this.documentsState = const <String, String>{},
    this.reason,
  });

  final String? submissionId;
  final String driverId;
  final String name;
  final String phone;
  final String plate;
  final String vehicleCode;
  final String status;
  final DateTime submittedAt;
  final Map<String, String?> documents;

  /// Each paper's own review state, when the server keeps one: approved,
  /// pending, or rejected with a reason. Absent on older submissions.
  final Map<String, String> documentsState;
  final String? reason;

  /// True when every paper the review needs is present in the payload. A
  /// missing paper is not the same fact as a paper that would not load.
  bool get hasAllPapers => documents.values.every((String? path) => path != null);

  int get missingPapers => documents.values.where((String? path) => path == null).length;

  factory KycSubmission.fromJson(Map<String, Object?> json) {
    final Map<String, Object?> docs = readMap(json['documents']);
    final Map<String, Object?> state = readMap(json['documentsState']);
    return KycSubmission(
      submissionId: readStringOrNull(json['submissionId']),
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
      documentsState: <String, String>{
        for (final MapEntry<String, Object?> entry in state.entries)
          entry.key: readString(readMap(entry.value)['status']),
      },
      reason: readStringOrNull(json['reason']),
    );
  }
}

/// A job whose shipper says something went wrong. Ops reads his sentence, the
/// photos he attached, and decides what happens to the move.
/// One set of photographs on a move: what the driver shot at pickup, or at the
/// door. [captured] is the fact the screen must not guess - no record at all is
/// not the same as a record whose photos failed to load.
class DisputeEvidenceSet {
  const DisputeEvidenceSet({required this.captured, this.at, this.photos = const <String>[]});

  final bool captured;
  final DateTime? at;
  final List<String> photos;

  factory DisputeEvidenceSet.fromJson(Map<String, Object?> json) => DisputeEvidenceSet(
        captured: readBool(json['captured']),
        at: readDate(json['at']),
        photos: readStringList(json['photos']),
      );
}

/// The evidence a reviewer compares on a complaint, straight from the move.
class DisputeEvidence {
  const DisputeEvidence({
    required this.beforeLoading,
    required this.afterDelivery,
    this.signature,
    this.codeVerified,
    this.cashStatus,
    this.cashAmount,
    this.cashCollected,
  });

  final DisputeEvidenceSet beforeLoading;
  final DisputeEvidenceSet afterDelivery;
  final String? signature;

  /// Null when no delivery was recorded at all, which is not the same fact as a
  /// delivery whose code was never verified.
  final bool? codeVerified;
  final String? cashStatus;
  final int? cashAmount;
  final int? cashCollected;

  factory DisputeEvidence.fromJson(Map<String, Object?> json) {
    final Map<String, Object?> cash = readMap(json['cash']);
    return DisputeEvidence(
      beforeLoading: DisputeEvidenceSet.fromJson(readMap(json['beforeLoading'])),
      afterDelivery: DisputeEvidenceSet.fromJson(readMap(json['afterDelivery'])),
      signature: readStringOrNull(json['signature']),
      codeVerified: json['codeVerified'] is bool ? json['codeVerified'] as bool : null,
      cashStatus: cash.isEmpty ? null : readStringOrNull(cash['status']),
      cashAmount: cash.isEmpty ? null : readIntOrNull(cash['amount']),
      cashCollected: cash.isEmpty ? null : readIntOrNull(cash['collectedAmount']),
    );
  }
}

/// One recorded event on the move, for the case timeline.
class DisputeEvent {
  const DisputeEvent({required this.type, this.at, this.actorRole});

  final String type;
  final DateTime? at;
  final String? actorRole;

  factory DisputeEvent.fromJson(Map<String, Object?> json) => DisputeEvent(
        type: readString(json['type']),
        at: readDate(json['at']),
        actorRole: readStringOrNull(json['actorRole']),
      );
}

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
    this.settlementAmount,
    this.settlementPaidTo,
    this.settlementStatus,
    this.evidence,
    this.timeline = const <DisputeEvent>[],
    this.reference,
    this.shipmentReference,
    this.reviewer,
    this.assignedAt,
    this.infoRequest,
  });

  final String jobId;

  /// The move as a reviewer says it: pickup and drop-off, never the row id.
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

  /// What a decision moved, tracked until it is paid.
  /// Null on a server that predates the evidence fields; the screen then shows
  /// the complaint's own photos only, which is what it had before.
  final DisputeEvidence? evidence;
  final List<DisputeEvent> timeline;

  /// CMP-1024 for the case and MVZ-2481 for the move it is about, as the customer
  /// was told them. Null on a server that predates references.
  final String? reference;
  final String? shipmentReference;

  /// Who holds the case, and since when. Null means nobody has picked it up, which
  /// is a different fact from "assigned to someone we cannot name".
  final String? reviewer;
  final DateTime? assignedAt;

  /// What ops asked and is waiting for, when a question is open on this case.
  final DisputeInfoRequest? infoRequest;

  final int? settlementAmount;
  final String? settlementPaidTo;
  final String? settlementStatus;

  bool get hasSettlement => settlementAmount != null && settlementAmount! > 0;

  factory DisputeRow.fromJson(Map<String, Object?> json) {
    final Map<String, Object?> settlement = readMap(json['settlement']);
    return DisputeRow(
      jobId: readString(json['jobId']),
      route: <String?>[readStringOrNull(json['pickup']), readStringOrNull(json['dropoff'])]
          .whereType<String>()
          .join(' · '),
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
      settlementAmount: settlement.isEmpty ? null : readIntOrNull(settlement['amount']),
      settlementPaidTo: settlement.isEmpty ? null : readStringOrNull(settlement['paidTo']),
      settlementStatus: settlement.isEmpty ? null : readStringOrNull(settlement['status']),
      evidence: json['evidence'] == null
          ? null
          : DisputeEvidence.fromJson(readMap(json['evidence'])),
      reference: readStringOrNull(json['reference']),
      shipmentReference: readStringOrNull(json['shipmentReference']),
      reviewer: json['assignment'] == null
          ? null
          : readStringOrNull(readMap(json['assignment'])['reviewerName']),
      assignedAt: json['assignment'] == null
          ? null
          : readDate(readMap(json['assignment'])['assignedAt']),
      infoRequest: json['infoRequest'] == null
          ? null
          : DisputeInfoRequest.fromJson(readMap(json['infoRequest'])),
      timeline: (json['timeline'] as List<Object?>? ?? const <Object?>[])
          .whereType<Map<Object?, Object?>>()
          .map((Map<Object?, Object?> event) => DisputeEvent.fromJson(readMap(event)))
          .toList(growable: false),
    );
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
    this.dropoffAddress,
    this.pickedUpAt,
    this.charge = 0,
    this.compensation = 0,
    this.compensationStatus = 'not_due',
    this.platformFee = 0,
    this.returnedBy,
    this.receiver,
    this.proof,
    this.open = true,
  });

  final String id;
  final String? driverName;
  final String? pickupAddress;
  final String? dropoffAddress;
  final DateTime? cancelledAt;

  /// When the van was loaded. A return only exists because this happened, and
  /// the detail says it so nobody has to infer it from a payout.
  final DateTime? pickedUpAt;
  final int charge;
  final int compensation;
  final String compensationStatus;
  final int platformFee;

  /// Null until someone records the return. That gap is the whole point of the
  /// board: a move whose goods are still in a van looks like a move whose
  /// goods came back unless the screen says which one it is.
  final DateTime? returnedAt;
  final String? returnedBy;
  final String? receiver;
  final String? proof;
  final bool open;
  final int? payout;

  bool get isBack => returnedAt != null;

  factory ReturnRow.fromJson(Map<String, Object?> json) {
    return ReturnRow(
      id: readString(json['id']),
      driverName: readStringOrNull(json['driverName']),
      pickupAddress: readStringOrNull(json['pickupAddress']),
      dropoffAddress: readStringOrNull(json['dropoffAddress']),
      cancelledAt: readDate(json['cancelledAt']),
      pickedUpAt: readDate(json['pickedUpAt']),
      charge: readIntOrNull(json['charge']) ?? 0,
      compensation: readIntOrNull(json['compensation']) ?? 0,
      compensationStatus: readStringOrNull(json['compensationStatus']) ?? 'not_due',
      platformFee: readIntOrNull(json['platformFee']) ?? 0,
      returnedAt: readDate(json['returnedAt']),
      returnedBy: readStringOrNull(json['returnedBy']),
      receiver: readStringOrNull(json['receiver']),
      proof: readStringOrNull(json['proof']),
      open: readBool(json['open'], fallback: readDate(json['returnedAt']) == null),
      payout: readIntOrNull(json['payout']),
    );
  }
}

/// The returns board and its counts, which the queue header prints. A count of
/// open returns taken from the page on screen is a count of the page.
class ReturnsBoard {
  const ReturnsBoard({required this.rows, this.open = 0, this.closed = 0});

  final List<ReturnRow> rows;
  final int open;
  final int closed;
}

/// The ops side of the product: the queue of drivers waiting, the disputes, and
/// the goods that have to go back. The server gates every route to `ops` and
/// `admin`; this class adds no rule of its own, it just carries them.
class OpsRepository {
  OpsRepository(this._api);

  final ApiClient _api;

  /// Moves cancelled after pickup: the goods are with the driver until he takes
  /// them back, and this is where a dispute about that starts.
  Future<OpsPage<ReturnRow>> returns({
    String status = 'all',
    int page = 1,
    int pageSize = 20,
    String? search,
  }) async {
    final Map<String, Object?> body = await _api.get('/ops/returns', query: <String, String>{
      'status': status,
      'page': '$page',
      'pageSize': '$pageSize',
      if (search != null && search.trim().isNotEmpty) 'q': search.trim(),
    });
    return OpsPage<ReturnRow>.fromJson(body, 'returns', ReturnRow.fromJson);
  }

  /// Ops recording the return for a driver who could not record it himself.
  Future<void> recordReturn(
    String jobId, {
    String? receiver,
    String? note,
    String? proof,
  }) async {
    await _api.post('/ops/jobs/$jobId/return', body: <String, Object?>{
      if (receiver != null && receiver.trim().isNotEmpty) 'receiver': receiver.trim(),
      if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
      if (proof != null && proof.trim().isNotEmpty) 'proof': proof.trim(),
    });
  }

  Future<OpsPage<KycSubmission>> kycQueue({
    String status = 'all',
    int page = 1,
    int pageSize = 20,
    String? search,
  }) async {
    final Map<String, Object?> body = await _api.get('/ops/kyc', query: <String, String>{
      'status': status,
      'page': '$page',
      'pageSize': '$pageSize',
      if (search != null && search.trim().isNotEmpty) 'q': search.trim(),
    });
    return OpsPage<KycSubmission>.fromJson(body, 'queue', KycSubmission.fromJson);
  }

  /// Approving states that someone looked at every paper. The server refuses an
  /// approval that leaves one out, so the screen sends the papers whose image it
  /// actually showed.
  Future<void> approve(String driverId, {required List<String> reviewedPapers}) =>
      approveReview(driverId, null, reviewedPapers);

  Future<void> approveReview(String driverId, String? submissionId, List<String> reviewedPapers) async {
    await _api.post(
      '/ops/kyc/$driverId/approve',
      body: <String, Object?>{'reviewedPapers': reviewedPapers, if (submissionId != null) 'submissionId': submissionId},
    );
  }

  /// Open disputes first: the list is a work queue, not an archive.
  /// The complaint queue, a page at a time. The desk's filter and search run on
  /// the server, so the count beside them is the queue's count and not the
  /// count of the page the phone happens to be holding.
  Future<OpsPage<DisputeRow>> disputes({
    String state = 'all',
    int page = 1,
    int pageSize = 20,
    String? search,
    String mine = 'all',
  }) async {
    final Map<String, Object?> body = await _api.get('/ops/disputes', query: <String, String>{
      'state': state,
      'page': '$page',
      'pageSize': '$pageSize',
      // all | mine | unassigned, answered by the query so the count beside the
      // chip is the count of what the chip shows.
      if (mine != 'all') 'mine': mine,
      if (search != null && search.trim().isNotEmpty) 'q': search.trim(),
    });
    return OpsPage<DisputeRow>.fromJson(body, 'disputes', DisputeRow.fromJson);
  }

  /// The appeal queue, a page at a time. The search runs on the server so the
  /// desk never filters a page it happens to hold and calls the result a total.
  Future<OpsPage<OpsAppeal>> appeals({
    String status = 'open',
    int page = 1,
    int pageSize = 20,
    String? search,
  }) async {
    final Map<String, Object?> body = await _api.get('/ops/appeals', query: <String, String>{
      'status': status,
      'page': '$page',
      'pageSize': '$pageSize',
      if (search != null && search.trim().isNotEmpty) 'q': search.trim(),
    });
    return OpsPage<OpsAppeal>.fromJson(body, 'appeals', OpsAppeal.fromJson);
  }

  /// A second look at a decided complaint. The note is required on an overturn:
  /// the customer is told what changed and why.
  Future<void> decideAppeal(
    String appealId, {
    required String outcome,
    String? note,
    int? settlementAmount,
    String? settlementPaidTo,
  }) async {
    await _api.post('/ops/appeals/$appealId/decide', body: <String, Object?>{
      'outcome': outcome,
      if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
      if (settlementAmount != null && settlementAmount > 0)
        'settlement': <String, Object?>{
          'amount': settlementAmount,
          'paidTo': settlementPaidTo ?? 'shipper',
        },
    });
  }

  /// Deciding a dispute is ops' call alone, and the note is what the two sides
  /// are told: an outcome with no words is the same dead end in reverse.
  Future<void> resolveDispute(String jobId, {required String outcome, required String note}) async {
    await _api.post('/ops/jobs/$jobId/resolve', body: <String, Object?>{
      'outcome': outcome,
      'note': note,
    });
  }

  /// Ops asking the customer for more information (decision 9). The case goes to a
  /// waiting-on-customer state and the customer gets the question in the app.
  Future<void> requestInfo(String jobId, String body) async {
    await _api.post('/ops/disputes/$jobId/request-info', body: <String, Object?>{'body': body});
  }

  /// Taking a case, handing it to someone else, or putting it back on the desk.
  Future<void> assignCase(String jobId, {String? reviewerId}) async {
    await _api.post('/ops/cases/complaint/$jobId/assign', body: <String, Object?>{
      if (reviewerId != null) 'reviewerId': reviewerId,
    });
  }

  Future<void> releaseCase(String jobId) async {
    await _api.post('/ops/cases/complaint/$jobId/release', body: const <String, Object?>{});
  }

  /// [paper] names the document the reason is about, so the driver's screen can
  /// say which one to retake instead of marking all five.
  Future<void> reject(String driverId, String reason, {String? paper}) =>
      rejectReview(driverId, null, reason, paper);

  Future<void> rejectReview(String driverId, String? submissionId, String reason, String? paper) async {
    await _api.post('/ops/kyc/$driverId/reject', body: <String, Object?>{
      if (submissionId != null) 'submissionId': submissionId,
      'reason': reason,
      if (paper != null) 'paper': paper,
    });
  }
}


/// One page of a queue, with the counts the desk shows beside it. The server owns
/// both numbers, so the page and the total can never disagree.
class OpsPage<T> {
  const OpsPage({
    required this.items,
    required this.page,
    required this.pageSize,
    required this.total,
    required this.pages,
    required this.hasMore,
    this.counts = const <String, int>{},
  });

  final List<T> items;
  final int page;
  final int pageSize;
  final int total;
  final int pages;
  final bool hasMore;

  /// Counts the server keeps for the whole queue beside the page, such as how
  /// many returns are waiting and how many came back.
  final Map<String, int> counts;

  OpsPage<T> append(OpsPage<T> next) => OpsPage<T>(
        items: <T>[...items, ...next.items],
        page: next.page,
        pageSize: next.pageSize,
        total: next.total,
        pages: next.pages,
        hasMore: next.hasMore,
        counts: next.counts,
      );

  factory OpsPage.fromJson(
    Map<String, Object?> json,
    String key,
    T Function(Map<String, Object?>) map,
  ) {
    final List<Object?> rows = (json[key] as List<Object?>?) ?? const <Object?>[];
    return OpsPage<T>(
      items: rows
          .whereType<Map<String, Object?>>()
          .map(map)
          .toList(growable: false),
      page: readInt(json['page'], fallback: 1),
      pageSize: readInt(json['pageSize'], fallback: 20),
      total: readInt(json['total']),
      pages: readInt(json['pages'], fallback: 1),
      hasMore: json['hasMore'] == true,
      counts: readMap(json['counts']).map(
        (String key, Object? value) => MapEntry<String, int>(key, readInt(value)),
      ),
    );
  }
}

/// An appeal against a decided complaint, as the desk reads it: who raised it,
/// why, what the decision they are appealing said, and where it stands.
class OpsAppeal {
  const OpsAppeal({
    required this.id,
    required this.jobId,
    required this.status,
    required this.reason,
    required this.shipper,
    this.shipperPhone,
    required this.amount,
    this.evidence = const <String>[],
    this.createdAt,
    this.decidedAt,
    this.decisionNote,
    this.originalOutcome,
    this.originalNote,
    this.originalDecidedAt,
    this.originalDecidedBy,
    this.reviewedByOriginalOperator = false,
  });

  final String id;
  final String jobId;
  /// open | upheld | overturned
  final String status;
  final String reason;
  final String shipper;
  final String? shipperPhone;
  final int amount;
  final List<String> evidence;
  final DateTime? createdAt;
  final DateTime? decidedAt;
  final String? decisionNote;
  final String? originalOutcome;
  final String? originalNote;
  final DateTime? originalDecidedAt;
  final String? originalDecidedBy;
  final bool reviewedByOriginalOperator;

  bool get open => status == 'open';

  factory OpsAppeal.fromJson(Map<String, Object?> json) {
    final Object? original = json['original'];
    final Map<String, Object?> o = original is Map<Object?, Object?> ? readMap(original) : const <String, Object?>{};
    return OpsAppeal(
      id: readString(json['id']),
      jobId: readString(json['jobId']),
      status: readString(json['status']),
      reason: readStringOrNull(json['reason']) ?? '',
      shipper: readStringOrNull(json['shipper']) ?? '',
      shipperPhone: readStringOrNull(json['shipperPhone']),
      amount: readInt(json['amount']),
      evidence: readStringList(json['evidence']),
      createdAt: readDate(json['createdAt']),
      decidedAt: readDate(json['decidedAt']),
      decisionNote: readStringOrNull(json['decisionNote']),
      originalOutcome: readStringOrNull(o['outcome']),
      originalNote: readStringOrNull(o['note']),
      originalDecidedAt: readDate(o['decidedAt']),
      originalDecidedBy: readStringOrNull(o['decidedBy']),
      reviewedByOriginalOperator: json['reviewedByOriginalOperator'] == true,
    );
  }
}

/// The question ops asked on a case, while it is open.
class DisputeInfoRequest {
  const DisputeInfoRequest({required this.id, required this.body, this.requestedAt});

  final String id;
  final String body;
  final DateTime? requestedAt;

  factory DisputeInfoRequest.fromJson(Map<String, Object?> json) => DisputeInfoRequest(
        id: readString(json['id']),
        body: readStringOrNull(json['body']) ?? '',
        requestedAt: readDate(json['requestedAt']),
      );
}
