import 'json_utils.dart';

/// One appeal already raised against a complaint.
class Appeal {
  const Appeal({
    required this.id,
    required this.status,
    required this.reason,
    this.evidence = const <String>[],
    this.createdAt,
    this.decidedAt,
    this.decidedBy,
    this.decisionNote,
    this.reviewedByOriginalOperator = false,
  });

  /// open | upheld | overturned
  final String status;
  final String id;
  final String reason;
  final List<String> evidence;
  final DateTime? createdAt;
  final DateTime? decidedAt;
  final String? decidedBy;
  final String? decisionNote;
  final bool reviewedByOriginalOperator;

  bool get isOpen => status == 'open';
  bool get isOverturned => status == 'overturned';

  factory Appeal.fromJson(Map<String, Object?> json) => Appeal(
        id: readString(json['id']),
        status: readString(json['status']),
        reason: readStringOrNull(json['reason']) ?? '',
        evidence: readStringList(json['evidence']),
        createdAt: readDate(json['createdAt']),
        decidedAt: readDate(json['decidedAt']),
        decidedBy: readStringOrNull(json['decidedBy']),
        decisionNote: readStringOrNull(json['decisionNote']),
        reviewedByOriginalOperator: json['reviewedByOriginalOperator'] == true,
      );
}

/// Whether this customer can appeal a decided complaint, and why not when he
/// cannot. The server answers this; the app never decides it for itself.
class AppealState {
  const AppealState({
    required this.eligible,
    this.reason,
    required this.windowHours,
    this.deadline,
    this.resolvedAt,
    this.appealsUsed = 0,
    this.perComplaint = 1,
    this.appeal,
  });

  final bool eligible;

  /// no_complaint | not_resolved | already_appealed | window_closed
  final String? reason;
  final int windowHours;
  final DateTime? deadline;
  final DateTime? resolvedAt;
  final int appealsUsed;
  final int perComplaint;
  final Appeal? appeal;

  factory AppealState.fromJson(Map<String, Object?> json) {
    final Object? raw = json['appeal'];
    return AppealState(
      eligible: json['eligible'] == true,
      reason: readStringOrNull(json['reason']),
      windowHours: readInt(json['windowHours'], fallback: 72),
      deadline: readDate(json['deadline']),
      resolvedAt: readDate(json['resolvedAt']),
      appealsUsed: readInt(json['appealsUsed']),
      perComplaint: readInt(json['perComplaint'], fallback: 1),
      appeal: raw is Map<Object?, Object?> ? Appeal.fromJson(readMap(raw)) : null,
    );
  }
}
