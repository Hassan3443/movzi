import 'dart:convert';
import 'dart:io';

import '../../core/config/env.dart';
import '../api/api_exception.dart';
import '../local/offline_queue.dart';
import '../models/requests.dart';
import '../repositories/job_repository.dart';

/// What one flush achieved, for the banner the driver sees.
class SyncOutcome {
  const SyncOutcome({
    required this.sent,
    required this.remaining,
    this.stoppedOffline = false,
    this.failed = 0,
  });

  final int sent;
  final int remaining;

  /// True when the flush stopped because the network was still gone, as
  /// opposed to a server rejection. The banner stays "waiting to send".
  final bool stoppedOffline;
  final int failed;

  bool get isClean => remaining == 0;
}

/// Drains the offline queue in order. Pings first because they are cheap and
/// ordered; the proof is sent whenever it comes up, and a success there is
/// what flips the driver's screen to "delivered".
class SyncService {
  SyncService({required JobRepository jobs, required OfflineQueue queue})
      : _jobs = jobs,
        _queue = queue;

  final JobRepository _jobs;
  final OfflineQueue _queue;

  Future<SyncOutcome> flush() async {
    await _queue.load();
    if (_queue.isEmpty) {
      return const SyncOutcome(sent: 0, remaining: 0);
    }

    int sent = 0;
    int failed = 0;
    bool stoppedOffline = false;

    // Snapshot: the queue mutates while this runs.
    final List<QueuedOp> work = _queue.pending;
    for (final QueuedOp op in work) {
      if (op.kind == QueuedOpKind.locationPing && _isStalePing(op)) {
        await _queue.remove(op.id);
        continue;
      }
      try {
        if (op.kind == QueuedOpKind.locationPing) {
          await _jobs.postLocation(
            op.jobId,
            LocationPingBody(
              lat: _num(op.payload['lat']),
              lng: _num(op.payload['lng']),
              at: DateTime.tryParse('${op.payload['at']}') ?? op.createdAt,
            ),
            idempotencyKey: op.id,
          );
        } else if (op.kind == QueuedOpKind.condition) {
          final List<String> photoPaths = (op.payload['photoPaths'] as List<Object?>? ?? const <Object?>[])
              .map((Object? e) => '$e')
              .where((String path) => File(path).existsSync())
              .toList(growable: false);
          if (photoPaths.isEmpty) {
            await _queue.remove(op.id);
            failed += 1;
            continue;
          }
          await _jobs.submitConditionPhotos(
            jobId: op.jobId,
            photoPaths: photoPaths,
            lat: _num(op.payload['lat']),
            lng: _num(op.payload['lng']),
            capturedAt:
                DateTime.tryParse('${op.payload['capturedAt']}') ?? op.createdAt,
            idempotencyKey: op.id,
          );
        } else {
          final List<String> photoPaths = (op.payload['photoPaths'] as List<Object?>? ?? const <Object?>[])
              .map((Object? e) => '$e')
              .where((String path) => File(path).existsSync())
              .toList(growable: false);
          if (photoPaths.isEmpty) {
            // The OS cleared the cache. The proof cannot be rebuilt, so the
            // driver is sent back to capture it rather than sending a lie.
            await _queue.remove(op.id);
            failed += 1;
            continue;
          }
          await _jobs.submitPod(
            jobId: op.jobId,
            photoPaths: photoPaths,
            signaturePng: base64Decode('${op.payload['signature']}'),
            lat: _num(op.payload['lat']),
            lng: _num(op.payload['lng']),
            idempotencyKey: op.id,
          );
        }
        await _queue.remove(op.id);
        sent += 1;
      } on ApiException catch (error) {
        if (error.failure == ApiFailure.network || error.failure == ApiFailure.timeout) {
          stoppedOffline = true;
          break;
        }
        // A rejected op is retried once more, then dropped: keeping it would
        // block every later op behind it.
        await _queue.markAttempt(op.id);
        if (op.attempts >= 1) {
          await _queue.remove(op.id);
          failed += 1;
        }
      }
    }

    return SyncOutcome(
      sent: sent,
      remaining: _queue.length,
      stoppedOffline: stoppedOffline,
      failed: failed,
    );
  }

  bool _isStalePing(QueuedOp op) {
    return DateTime.now().toUtc().difference(op.createdAt) > Env.stalePingCutoff;
  }

  double _num(Object? value) {
    if (value is num) {
      return value.toDouble();
    }
    return double.tryParse('$value') ?? 0;
  }
}
