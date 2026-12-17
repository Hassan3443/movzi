import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config/env.dart';
import '../local/offline_queue.dart';
import 'providers.dart';
import 'sync_service.dart';

class SyncState {
  const SyncState({
    this.pending = 0,
    this.syncing = false,
    this.lastOutcome,
    this.lastFlushAt,
  });

  /// Queued operations still waiting for a network.
  final int pending;
  final bool syncing;
  final SyncOutcome? lastOutcome;
  final DateTime? lastFlushAt;

  bool get hasPending => pending > 0;

  SyncState copyWith({
    int? pending,
    bool? syncing,
    SyncOutcome? lastOutcome,
    DateTime? lastFlushAt,
  }) {
    return SyncState(
      pending: pending ?? this.pending,
      syncing: syncing ?? this.syncing,
      lastOutcome: lastOutcome ?? this.lastOutcome,
      lastFlushAt: lastFlushAt ?? this.lastFlushAt,
    );
  }
}

/// Owns the offline queue's visible state and the retry loop.
///
/// There is no connectivity plugin in this client: the app learns it is back
/// online when a request succeeds. The loop is slow on purpose (see
/// [Env.offlineRetryInterval]) and stops itself when the queue is empty.
class SyncController extends StateNotifier<SyncState> {
  SyncController({
    required SyncService service,
    required OfflineQueue queue,
  })  : _service = service,
        _queue = queue,
        super(const SyncState()) {
    refreshCount();
  }

  final SyncService _service;
  final OfflineQueue _queue;
  Timer? _timer;

  Future<void> refreshCount() async {
    await _queue.load();
    state = state.copyWith(pending: _queue.length);
  }

  /// Sends everything queued. Safe to call on every app resume, every
  /// successful screen load, and from the "send now" button.
  Future<SyncOutcome?> flush() async {
    if (state.syncing) {
      return null;
    }
    state = state.copyWith(syncing: true);
    final SyncOutcome outcome = await _service.flush();
    state = state.copyWith(
      syncing: false,
      pending: outcome.remaining,
      lastOutcome: outcome,
      lastFlushAt: DateTime.now().toUtc(),
    );
    if (outcome.remaining > 0) {
      startLoop();
    } else {
      stopLoop();
    }
    return outcome;
  }

  /// The driver has seen what could not be sent. The count stays in the
  /// outcome's history; only the banner notice is cleared.
  void acknowledgeFailures() {
    final SyncOutcome? last = state.lastOutcome;
    if (last == null || last.failed == 0) {
      return;
    }
    state = state.copyWith(
      lastOutcome: SyncOutcome(
        sent: last.sent,
        remaining: last.remaining,
        stoppedOffline: last.stoppedOffline,
      ),
    );
  }

  void startLoop() {
    if (_timer != null) {
      return;
    }
    _timer = Timer.periodic(Env.offlineRetryInterval, (_) {
      if (_queue.isEmpty) {
        stopLoop();
        return;
      }
      unawaited(flush());
    });
  }

  void stopLoop() {
    _timer?.cancel();
    _timer = null;
  }

  @override
  void dispose() {
    stopLoop();
    super.dispose();
  }
}

final StateNotifierProvider<SyncController, SyncState> syncProvider =
    StateNotifierProvider<SyncController, SyncState>((Ref ref) {
  return SyncController(
    service: ref.watch(syncServiceProvider),
    queue: ref.watch(offlineQueueProvider),
  );
});
