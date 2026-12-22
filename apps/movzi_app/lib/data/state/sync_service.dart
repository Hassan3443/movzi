import 'dart:convert';

import '../../core/config/env.dart';
import '../../core/platform/local_file.dart';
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
    this.failedProofJobIds = const <String>[],
  });

  final int sent;
  final int remaining;

  /// True when the flush stopped because the network was still gone, as
  /// opposed to a server rejection. The banner stays "waiting to send".
  final bool stoppedOffline;
  final int failed;

  /// Jobs whose proof was refused for good. The photos are still on the phone,
  /// so the driver can capture the proof again on that job.
  final List<String> failedProofJobIds;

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
    final List<String> failedProofs = <String>[];

    // Snapshot: the queue mutates while this runs.
    final List<QueuedOp> work = _queue.pending;
    for (final QueuedOp op in work) {
      if (op.kind == QueuedOpKind.locationPing && _isStalePing(op)) {
        await _queue.remove(op.id);
        continue;
      }
      // A queued proof must not overtake a condition photo in backoff.
      if (op.kind == QueuedOpKind.pod &&
          _queue.pending
              .any((other) => other.kind == QueuedOpKind.condition && other.jobId == op.jobId)) {
        continue;
      }
      if (!op.isReady) {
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
          final List<Object?> queued =
              op.payload['photoPaths'] as List<Object?>? ?? const <Object?>[];
          final List<String> photoPaths =
              queued.map((Object? e) => '$e').where(localFileExists).toList(growable: false);
          // A file the OS cleared is not a file we can send. Uploading the ones that are
          // left would hand the server a proof that looks complete and is not - the
          // driver only finds out when someone asks for the missing photo, long after he
          // left the address (audit page 9). The op is dropped and the job is reported
          // as needing a retake instead.
          if (photoPaths.isEmpty || photoPaths.length < queued.length) {
            await _queue.remove(op.id);
            failed += 1;
            failedProofs.add(op.jobId);
            continue;
          }
          await _jobs.submitConditionPhotos(
            jobId: op.jobId,
            photoPaths: photoPaths,
            lat: _num(op.payload['lat']),
            lng: _num(op.payload['lng']),
            capturedAt: DateTime.tryParse('${op.payload['capturedAt']}') ?? op.createdAt,
            idempotencyKey: op.id,
          );
        } else {
          final List<Object?> queued =
              op.payload['photoPaths'] as List<Object?>? ?? const <Object?>[];
          final List<String> photoPaths =
              queued.map((Object? e) => '$e').where(localFileExists).toList(growable: false);
          if (photoPaths.isEmpty || photoPaths.length < queued.length) {
            // The OS cleared some or all of the cache. The proof cannot be rebuilt, so
            // the driver is sent back to capture it rather than sending a lie: a proof
            // with two of three photos is a proof nobody can tell is incomplete.
            await _queue.remove(op.id);
            failed += 1;
            failedProofs.add(op.jobId);
            continue;
          }
          final String? signature = op.payload['signature'] as String?;
          if (signature == null || signature.isEmpty) {
            await _queue.remove(op.id);
            failed += 1;
            failedProofs.add(op.jobId);
            continue;
          }
          await _jobs.submitPod(
            jobId: op.jobId,
            photoPaths: photoPaths,
            signaturePng: base64Decode(signature),
            lat: _num(op.payload['lat']),
            lng: _num(op.payload['lng']),
            // Ops queued before this was recorded fall back to when the record
            // was written, which for an offline capture is the capture moment.
            capturedAt: DateTime.tryParse('${op.payload['capturedAt']}') ?? op.createdAt,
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
        if (_isPermanentRejection(error)) {
          // The API will never take this one, however often it is sent: a
          // rejected body, a job that moved on, a job that is gone.
          await _queue.remove(op.id);
          failed += 1;
          if (op.kind != QueuedOpKind.locationPing) {
            failedProofs.add(op.jobId);
          }
          continue;
        }
        // A 5xx, an expired token, an unmapped status: the evidence is still
        // good. It stays queued and counted in the banner, and backs off so a
        // dead API is not hammered every twenty seconds.
        await _queue.markAttempt(op.id, nextAttemptAt: _nextAttemptAt(op.attempts));
      }
    }

    return SyncOutcome(
      sent: sent,
      remaining: _queue.length,
      stoppedOffline: stoppedOffline,
      failed: failed,
      failedProofJobIds: failedProofs,
    );
  }

  /// A rejection the API will never accept, however many times it is sent.
  bool _isPermanentRejection(ApiException error) {
    switch (error.failure) {
      case ApiFailure.validation:
      case ApiFailure.conflict:
      case ApiFailure.notFound:
      case ApiFailure.forbidden:
        return true;
      case ApiFailure.network:
      case ApiFailure.timeout:
      case ApiFailure.server:
      case ApiFailure.unauthorized:
      case ApiFailure.unknown:
        return false;
    }
  }

  /// One minute, then five, then fifteen, then hourly. A driver's shift is long
  /// and the queue is small, so a proof can wait out a dead network or a
  /// re-login without being thrown away.
  DateTime _nextAttemptAt(int attempts) {
    const List<int> minutes = <int>[1, 5, 15, 60];
    final int index = attempts < minutes.length ? attempts : minutes.length - 1;
    return DateTime.now().toUtc().add(Duration(minutes: minutes[index]));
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
