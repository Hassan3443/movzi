import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Work the driver did with no signal. Two kinds, because those are the two
/// things that must not be lost: tracking pings while driving, and the proof
/// of delivery at the door.
enum QueuedOpKind { locationPing, pod, condition }

QueuedOpKind queuedOpKindFromWire(String? wire) {
  switch (wire) {
    case 'pod':
      return QueuedOpKind.pod;
    case 'condition':
      return QueuedOpKind.condition;
    default:
      return QueuedOpKind.locationPing;
  }
}

class QueuedOp {
  const QueuedOp({
    required this.id,
    required this.kind,
    required this.jobId,
    required this.payload,
    required this.createdAt,
    this.attempts = 0,
    this.nextAttemptAt,
  });

  final String id;
  final QueuedOpKind kind;
  final String jobId;
  final Map<String, Object?> payload;
  final DateTime createdAt;
  final int attempts;

  /// When a transient rejection makes this op due again. Null means now.
  final DateTime? nextAttemptAt;

  /// False while a backoff is running: the op stays queued, it is just not due.
  bool get isReady =>
      nextAttemptAt == null || !nextAttemptAt!.isAfter(DateTime.now().toUtc());

  factory QueuedOp.locationPing({
    required String jobId,
    required double lat,
    required double lng,
    required DateTime at,
  }) {
    return QueuedOp(
      id: 'ping-$jobId-${at.microsecondsSinceEpoch}',
      kind: QueuedOpKind.locationPing,
      jobId: jobId,
      payload: <String, Object?>{'lat': lat, 'lng': lng, 'at': at.toUtc().toIso8601String()},
      createdAt: at.toUtc(),
    );
  }

  /// The proof is kept with its local photo paths and the signature bytes
  /// encoded in the payload. The photos are already on disk in the app's
  /// cache, so nothing large is copied into preferences.
  factory QueuedOp.proof({
    required String jobId,
    required List<String> photoPaths,
    required String signaturePngBase64,
    required double lat,
    required double lng,
    DateTime? capturedAt,
  }) {
    final DateTime captured = (capturedAt ?? DateTime.now()).toUtc();
    return QueuedOp(
      id: 'pod-$jobId-${DateTime.now().microsecondsSinceEpoch}',
      kind: QueuedOpKind.pod,
      jobId: jobId,
      payload: <String, Object?>{
        'photoPaths': photoPaths,
        'signature': signaturePngBase64,
        'lat': lat,
        'lng': lng,
        // When the driver actually captured it, not when this record was
        // written: the API judges a replayed proof against the capture time.
        'capturedAt': captured.toIso8601String(),
      },
      createdAt: captured,
    );
  }

  /// The goods at pickup, captured with no signal. Same shape as the proof: the
  /// paths point at photos already in the app's cache, and the capture time
  /// travels with them so a late replay is judged against when it happened.
  factory QueuedOp.condition({
    required String jobId,
    required List<String> photoPaths,
    required double lat,
    required double lng,
    required DateTime capturedAt,
  }) {
    return QueuedOp(
      id: 'cond-$jobId-${capturedAt.microsecondsSinceEpoch}',
      kind: QueuedOpKind.condition,
      jobId: jobId,
      payload: <String, Object?>{
        'photoPaths': photoPaths,
        'lat': lat,
        'lng': lng,
        'capturedAt': capturedAt.toUtc().toIso8601String(),
      },
      createdAt: capturedAt.toUtc(),
    );
  }

  QueuedOp withAttempt({DateTime? nextAttemptAt}) {
    return QueuedOp(
      id: id,
      kind: kind,
      jobId: jobId,
      payload: payload,
      createdAt: createdAt,
      attempts: attempts + 1,
      nextAttemptAt: nextAttemptAt,
    );
  }

  factory QueuedOp.fromJson(Map<String, Object?> json) {
    final Object? rawPayload = json['payload'];
    return QueuedOp(
      id: (json['id'] ?? '').toString(),
      kind: queuedOpKindFromWire(json['kind']?.toString()),
      jobId: (json['jobId'] ?? '').toString(),
      payload: rawPayload is Map
          ? rawPayload.map<String, Object?>(
              (Object? key, Object? value) => MapEntry<String, Object?>(key.toString(), value),
            )
          : const <String, Object?>{},
      createdAt: DateTime.tryParse((json['createdAt'] ?? '').toString()) ??
          DateTime.now().toUtc(),
      attempts: int.tryParse((json['attempts'] ?? '0').toString()) ?? 0,
      nextAttemptAt: DateTime.tryParse((json['nextAttemptAt'] ?? '').toString())?.toUtc(),
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'id': id,
        'kind': kind.name,
        'jobId': jobId,
        'payload': payload,
        'createdAt': createdAt.toUtc().toIso8601String(),
        'attempts': attempts,
        if (nextAttemptAt != null)
          'nextAttemptAt': nextAttemptAt!.toUtc().toIso8601String(),
      };
}

/// A durable FIFO of unsent work, stored as one JSON string. Small by
/// design: pings are throttled and a proof is one record, so the list never
/// grows past a few dozen entries on a normal shift.
class OfflineQueue {
  static const String _key = 'movzi.offline.queue';

  OfflineQueue();

  final List<QueuedOp> _items = <QueuedOp>[];
  bool _loaded = false;

  List<QueuedOp> get pending => List<QueuedOp>.unmodifiable(_items);
  int get length => _items.length;
  bool get isEmpty => _items.isEmpty;

  Future<void> load() async {
    if (_loaded) {
      return;
    }
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? raw = prefs.getString(_key);
    _items.clear();
    if (raw != null && raw.isNotEmpty) {
      try {
        final Object? decoded = jsonDecode(raw);
        if (decoded is List) {
          for (final Object? item in decoded) {
            if (item is Map) {
              final QueuedOp op = QueuedOp.fromJson(
                item.map<String, Object?>(
                  (Object? key, Object? value) => MapEntry<String, Object?>(key.toString(), value),
                ),
              );
              if (op.id.isNotEmpty) {
                _items.add(op);
              }
            }
          }
        }
      } on FormatException {
        _items.clear();
      }
    }
    _loaded = true;
  }

  Future<void> enqueue(QueuedOp op) async {
    await load();
    _items.add(op);
    await _persist();
  }

  Future<void> remove(String id) async {
    await load();
    _items.removeWhere((QueuedOp op) => op.id == id);
    await _persist();
  }

  Future<void> markAttempt(String id, {DateTime? nextAttemptAt}) async {
    await load();
    for (int i = 0; i < _items.length; i++) {
      if (_items[i].id == id) {
        _items[i] = _items[i].withAttempt(nextAttemptAt: nextAttemptAt);
      }
    }
    await _persist();
  }

  Future<void> clear() async {
    await load();
    _items.clear();
    await _persist();
  }

  /// Ops queued for one job, oldest first. The active-job screen uses this to
  /// show "2 updates waiting to send".
  List<QueuedOp> forJob(String jobId) {
    return _items.where((QueuedOp op) => op.jobId == jobId).toList(growable: false);
  }

  Future<void> _persist() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final List<Map<String, Object?>> serialized =
        _items.map((QueuedOp op) => op.toJson()).toList(growable: false);
    await prefs.setString(_key, jsonEncode(serialized));
  }
}
