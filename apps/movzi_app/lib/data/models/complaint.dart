import 'appeal.dart';
import 'json_utils.dart';

/// One complaint as the customer reads it (coverage spec §9).
///
/// This is the customer's own case, not the ops desk's row: the server scopes it
/// to the shipper who booked the move, and it carries only what the customer may
/// see. There is no separate complaint reference in MOVZI, so the move the
/// complaint is about is what the screen names it by.
class Complaint {
  const Complaint({
    required this.jobId,
    required this.state,
    required this.reason,
    this.category,
    this.photos = const <String>[],
    this.raisedAt,
    this.updatedAt,
    this.outcome,
    this.note,
    this.resolvedAt,
    this.compensation,
    this.appealStatus,
    this.canAppeal = false,
    this.appealDeadline,
    this.reference,
    this.shipmentReference,
    this.infoRequest,
    this.pickup,
    this.dropoff,
    this.pickupAddress,
    this.dropoffAddress,
    this.jobStatus,
    this.scheduledAt,
    this.priceTotal = 0,
  });

  final String jobId;

  /// open | resolved | appealed. What the system actually records; there is no
  /// "under review" state in the data, so the screen does not offer one.
  final String state;

  final String reason;

  /// The problem type the customer picked, when they picked one.
  final String? category;

  final List<String> photos;
  final DateTime? raisedAt;
  final DateTime? updatedAt;
  final String? outcome;
  final String? note;
  final DateTime? resolvedAt;
  final Compensation? compensation;

  /// open | upheld | overturned, when an appeal was raised.
  final String? appealStatus;

  final bool canAppeal;
  final DateTime? appealDeadline;

  /// CMP-1024: what the customer quotes when he calls. Null on a row from a server
  /// that predates references, which the screen then simply does not print.
  final String? reference;
  final String? shipmentReference;

  /// What ops asked and is waiting for. Present only while the customer has to act.
  final ComplaintInfoRequest? infoRequest;

  final String? pickup;
  final String? dropoff;
  final String? pickupAddress;
  final String? dropoffAddress;
  final String? jobStatus;
  final DateTime? scheduledAt;
  final int priceTotal;

  bool get isOpen => state == 'open';
  bool get isAwaitingInfo => state == 'awaiting_info';
  bool get needsCustomerAction => isAwaitingInfo;
  bool get isResolved => state == 'resolved';
  bool get isAppealed => state == 'appealed';

  factory Complaint.fromJson(Map<String, Object?> json) {
    final Object? money = json['compensation'];
    final Object? appeal = json['appeal'];
    return Complaint(
      jobId: readString(json['jobId']),
      state: readString(json['state'], fallback: 'open'),
      reference: readStringOrNull(json['reference']),
      shipmentReference: readStringOrNull(json['shipmentReference']),
      infoRequest: json['infoRequest'] == null
          ? null
          : ComplaintInfoRequest.fromJson(readMap(json['infoRequest'])),
      reason: readStringOrNull(json['reason']) ?? '',
      category: readStringOrNull(json['category']),
      photos: readStringList(json['photos']),
      raisedAt: readDate(json['raisedAt']),
      updatedAt: readDate(json['updatedAt']),
      outcome: readStringOrNull(json['outcome']),
      note: readStringOrNull(json['note']),
      resolvedAt: readDate(json['resolvedAt']),
      compensation: money is Map<String, Object?> ? Compensation.fromJson(money) : null,
      appealStatus: appeal is Map<String, Object?> ? readStringOrNull(appeal['status']) : null,
      canAppeal: json['canAppeal'] == true,
      appealDeadline: readDate(json['appealDeadline']),
      pickup: readStringOrNull(json['pickup']),
      dropoff: readStringOrNull(json['dropoff']),
      pickupAddress: readStringOrNull(json['pickupAddress']),
      dropoffAddress: readStringOrNull(json['dropoffAddress']),
      jobStatus: readStringOrNull(json['jobStatus']),
      scheduledAt: readDate(json['scheduledAt']),
      priceTotal: readInt(json['priceTotal']),
    );
  }
}

/// The money a decision promised, and whether it has been paid. Two different
/// facts: the screen shows them separately rather than calling an approved
/// amount money received.
class Compensation {
  const Compensation({required this.amount, required this.status, this.paidTo});

  final int amount;

  /// pending | paid
  final String status;
  final String? paidTo;

  bool get isPaid => status == 'paid';

  factory Compensation.fromJson(Map<String, Object?> json) => Compensation(
        amount: readInt(json['amount']),
        status: readString(json['status'], fallback: 'pending'),
        paidTo: readStringOrNull(json['paidTo']),
      );
}

/// The counts behind the filter chips. Scoped on the server to the same set the
/// list is, so a chip never promises a case the list will not show.
class ComplaintCounts {
  const ComplaintCounts({this.all = 0, this.open = 0, this.resolved = 0, this.appealed = 0});

  final int all;
  final int open;
  final int resolved;
  final int appealed;

  factory ComplaintCounts.fromJson(Map<String, Object?> json) => ComplaintCounts(
        all: readInt(json['all']),
        open: readInt(json['open']),
        resolved: readInt(json['resolved']),
        appealed: readInt(json['appealed']),
      );
}

/// One step of the complaint timeline. `pending` is a step that has not
/// happened yet: it is drawn as open, never as done.
class ComplaintStep {
  const ComplaintStep({required this.type, required this.state, this.at});

  /// dispute_raised | dispute_opened | dispute_resolved | dispute_settlement |
  /// appeal_raised | appeal_decided | dispute_decision
  final String type;

  /// done | pending
  final String state;

  final DateTime? at;

  bool get isDone => state == 'done';

  factory ComplaintStep.fromJson(Map<String, Object?> json) => ComplaintStep(
        type: readString(json['type']),
        state: readString(json['state'], fallback: 'done'),
        at: readDate(json['at']),
      );
}

/// The tracking screen's payload: the complaint, what the system recorded on it,
/// and whether the customer can still appeal.
class ComplaintDetail {
  const ComplaintDetail({
    required this.complaint,
    this.timeline = const <ComplaintStep>[],
    required this.appeal,
  });

  final Complaint complaint;
  final List<ComplaintStep> timeline;
  final AppealState appeal;

  factory ComplaintDetail.fromJson(Map<String, Object?> json) => ComplaintDetail(
        complaint: Complaint.fromJson(readMap(json['complaint'])),
        timeline: readMapList(json['timeline']).map(ComplaintStep.fromJson).toList(growable: false),
        appeal: AppealState.fromJson(readMap(json['appeal'])),
      );
}

/// The question ops asked, while it is waiting on the customer.
class ComplaintInfoRequest {
  const ComplaintInfoRequest({
    required this.id,
    required this.body,
    this.requestedAt,
    this.status = 'open',
    this.replies = const <ComplaintInfoReply>[],
  });

  final String id;
  final String body;
  final DateTime? requestedAt;

  /// open | answered | cancelled.
  final String status;
  final List<ComplaintInfoReply> replies;

  factory ComplaintInfoRequest.fromJson(Map<String, Object?> json) => ComplaintInfoRequest(
        id: readString(json['id']),
        body: readStringOrNull(json['body']) ?? '',
        requestedAt: readDate(json['requestedAt']),
        status: readString(json['status'], fallback: 'open'),
        replies: readMapList(json['replies'])
            .map(ComplaintInfoReply.fromJson)
            .toList(growable: false),
      );
}

/// What the customer sent back.
class ComplaintInfoReply {
  const ComplaintInfoReply({
    required this.id,
    required this.body,
    this.photos = const <String>[],
    this.createdAt,
  });

  final String id;
  final String body;
  final List<String> photos;
  final DateTime? createdAt;

  factory ComplaintInfoReply.fromJson(Map<String, Object?> json) => ComplaintInfoReply(
        id: readString(json['id']),
        body: readStringOrNull(json['body']) ?? '',
        photos: readStringList(json['photos']),
        createdAt: readDate(json['createdAt']),
      );
}
