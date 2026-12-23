import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/api_exception.dart';
import '../../core/formatting/cairo_date.dart';
import '../models/job.dart';
import '../models/paginated.dart';
import '../models/rating.dart';
import '../repositories/job_repository.dart';
import 'providers.dart';

class JobListState {
  const JobListState({
    this.jobs = const <Job>[],
    this.loading = false,
    this.loadingMore = false,
    this.error,
    this.nextCursor,
    this.statusFilter,
    this.loadedOnce = false,
    this.lastLoadedAt,
  });

  final List<Job> jobs;
  final bool loading;
  final bool loadingMore;
  final Object? error;
  final String? nextCursor;
  final String? statusFilter;

  /// Distinguishes "empty because there is nothing" from "empty because it
  /// has not loaded yet", which is the difference between the empty state and
  /// the loading state on every list screen.
  final bool loadedOnce;

  /// When this list last came back from the server. The feed shows it so a
  /// driver can tell a quiet street from a dead connection without guessing.
  final DateTime? lastLoadedAt;

  bool get isEmpty => loadedOnce && jobs.isEmpty && error == null;
  bool get hasMore => nextCursor != null && nextCursor!.isNotEmpty;

  /// Offered to this driver and not yet accepted.
  List<Job> get offered =>
      jobs.where((Job job) => job.status == JobStatus.requested).toList(growable: false);

  /// Accepted and not finished: what the driver is actually working on.
  List<Job> get active => jobs
      .where((Job job) => job.status.isActive || job.staysForCancelledDriver)
      .toList(growable: false);

  List<Job> get history => jobs.where((Job job) => job.status.isTerminal).toList(growable: false);

  JobListState copyWith({
    List<Job>? jobs,
    bool? loading,
    bool? loadingMore,
    Object? error,
    String? nextCursor,
    String? statusFilter,
    bool? loadedOnce,
    DateTime? lastLoadedAt,
    bool clearError = false,
    bool clearCursor = false,
  }) {
    return JobListState(
      jobs: jobs ?? this.jobs,
      loading: loading ?? this.loading,
      loadingMore: loadingMore ?? this.loadingMore,
      error: clearError ? null : (error ?? this.error),
      nextCursor: clearCursor ? null : (nextCursor ?? this.nextCursor),
      statusFilter: statusFilter ?? this.statusFilter,
      loadedOnce: loadedOnce ?? this.loadedOnce,
      lastLoadedAt: lastLoadedAt ?? this.lastLoadedAt,
    );
  }
}

/// One list controller serves both apps: the server already scopes the list
/// by role, so the shipper provider and the driver provider differ only in
/// which widget reads them.
class JobListController extends StateNotifier<JobListState> {
  JobListController(this._jobs, {String? filter, this.includeCurrent = false})
      : super(JobListState(statusFilter: filter));
  final bool includeCurrent;
  /// Cancelled rides along: a job cancelled after pickup still owes the driver
  /// his compensation, and the card that says so has to be reachable. Which of
  /// those he still needs to see is decided by `staysForCancelledDriver`.
  static final activeFilter = <String>[
    ...JobStatus.values.where((value) => value.isActive).map(jobStatusToWire),
    jobStatusToWire(JobStatus.cancelled),
  ].join(',');

  final JobRepository _jobs;

  Future<void> refresh({String? status}) async {
    state = state.copyWith(
      loading: true,
      clearError: true,
      statusFilter: status,
    );
    try {
      final Paginated<Job> page = await _jobs.listJobs(
        status: status ?? state.statusFilter,
        limit: 20,
      );
      // A full first page of history does not prove there is no live job.
      final items = [...page.items];
      if (includeCurrent &&
          page.hasMore &&
          !items.any((job) => job.status.isActive || job.status == JobStatus.requested)) {
        final current = await _jobs.listJobs(status: '$activeFilter,requested');
        items.insertAll(0,
            current.items.where((job) => job.status.isActive || job.status == JobStatus.requested));
      }
      state = JobListState(
        jobs: items,
        nextCursor: page.nextCursor,
        statusFilter: status ?? state.statusFilter,
        loadedOnce: true,
        lastLoadedAt: CairoDate.now,
      );
    } on ApiException catch (error) {
      state = state.copyWith(loading: false, error: error);
    } on Object catch (error) {
      state = state.copyWith(loading: false, error: error);
    }
  }

  Future<void> loadMore() async {
    if (!state.hasMore || state.loadingMore || state.loading) {
      return;
    }
    state = state.copyWith(loadingMore: true, clearError: true);
    try {
      final Paginated<Job> page = await _jobs.listJobs(
        status: state.statusFilter,
        cursor: state.nextCursor,
        limit: 20,
      );
      state = state.copyWith(
        jobs: <Job>[
          ...state.jobs,
          ...page.items.where((item) => !state.jobs.any((job) => job.id == item.id))
        ],
        nextCursor: page.nextCursor,
        clearCursor: !page.hasMore,
        loadingMore: false,
      );
    } on Object catch (error) {
      state = state.copyWith(loadingMore: false, error: error);
    }
  }

  /// Refreshes only the moves that can change under the user's feet, and merges them
  /// into the list it already has. The old timer called `refresh()`, which replaced the
  /// whole list with page one: a shipper who had paged through 40 moves lost the pages
  /// every 15 seconds, so the timer was disabled once the list grew past one page and
  /// the home screen then showed a stale move for ever (audit page 5).
  Future<void> refreshLive() async {
    try {
      final Paginated<Job> live = await _jobs.listJobs(
        status: '$activeFilter,${jobStatusToWire(JobStatus.requested)}',
        limit: 20,
      );
      if (live.items.isEmpty && !state.loadedOnce) return;
      final Map<String, Job> byId = <String, Job>{for (final Job job in live.items) job.id: job};
      final List<Job> merged = <Job>[
        for (final Job job in state.jobs) byId[job.id] ?? job,
      ];
      // A live move the list has never seen (a new booking, or one assigned elsewhere)
      // belongs at the top; the pages already loaded stay exactly where they were.
      for (final Job job in live.items) {
        if (!merged.any((Job existing) => existing.id == job.id)) merged.insert(0, job);
      }
      state = state.copyWith(jobs: merged, loadedOnce: true, lastLoadedAt: CairoDate.now);
    } on Object {
      // A dropped refresh keeps what is on screen; the screen already says how old it is.
    }
  }

  /// One move, re-read by id. Used when a screen knows which move it is showing.
  Future<void> refreshJob(String jobId) async {
    try {
      final Job job = await _jobs.getJob(jobId);
      replace(job);
    } on Object {
      // Same rule: a failed read never blanks a live move.
    }
  }

  /// Puts a freshly updated job at the top of the list without a round trip.
  void replace(Job job) {
    final List<Job> next = <Job>[
      job,
      ...state.jobs.where((Job existing) => existing.id != job.id),
    ];
    state = state.copyWith(jobs: next);
  }

  void remove(String jobId) {
    state = state.copyWith(
      jobs: state.jobs.where((Job job) => job.id != jobId).toList(growable: false),
    );
  }
}

final StateNotifierProvider<JobListController, JobListState> shipperJobsProvider =
    StateNotifierProvider<JobListController, JobListState>(
  (Ref ref) => JobListController(ref.watch(jobRepositoryProvider), includeCurrent: true),
);

/// The driver's open offers: unassigned jobs in their class. The feed filters this
/// to `status=requested`, so it is the only list that may carry a status filter.
final StateNotifierProvider<JobListController, JobListState> driverJobsProvider =
    StateNotifierProvider<JobListController, JobListState>(
  (Ref ref) => JobListController(ref.watch(jobRepositoryProvider)),
);

/// Query only active states so recent offers cannot hide an older assignment.
final StateNotifierProvider<JobListController, JobListState> activeJobsProvider =
    StateNotifierProvider<JobListController, JobListState>(
  (Ref ref) =>
      JobListController(ref.watch(jobRepositoryProvider), filter: JobListController.activeFilter),
);

/// One job, with the actions the two apps are allowed to take on it. The
/// server enforces the same rules; this class only surfaces the results.
class JobDetailController extends StateNotifier<AsyncValue<Job>> {
  JobDetailController({
    required this.jobId,
    required JobRepository jobs,
  })  : _jobs = jobs,
        super(const AsyncValue<Job>.loading()) {
    refresh();
  }

  final String jobId;
  final JobRepository _jobs;

  /// The last failed action's message, so a screen can show the real reason
  /// instead of a generic conflict.
  ApiException? lastError;

  /// When the newest refresh failed while a good job was already on screen, or
  /// null when what is on screen came back from the server. Keeping the last
  /// good job is right mid-trip, but the customer then reads a price and a
  /// stage as current when they are only the last confirmed ones, so the screen
  /// says how old they are instead of pretending the connection held.
  DateTime? staleSince;

  /// When this screen last heard from the server successfully. It is a third
  /// fact, not the order's last update and not the driver's last position: it
  /// says whether what is on screen is being kept current, which is the only
  /// thing a poll can promise.
  DateTime? lastSyncAt;

  Future<void> refresh() async {
    if (!state.hasValue) {
      state = const AsyncValue<Job>.loading();
    }
    try {
      final Job job = await _jobs.getJob(jobId);
      staleSince = null;
      lastSyncAt = CairoDate.now;
      state = AsyncValue<Job>.data(job);
    } on ApiException catch (error, stack) {
      // Keep the last good job on screen when there is one: a dropped refresh
      // must not replace a live job with an error page mid-trip.
      if (!state.hasValue) {
        state = AsyncValue<Job>.error(error, stack);
      } else {
        staleSince = CairoDate.now;
        // Re-emit the job so the screens watching it redraw with the new
        // staleness; the value itself did not change.
        state = AsyncValue<Job>.data(state.requireValue);
      }
    }
  }

  Future<Job?> accept() => _mutate(() => _jobs.accept(jobId));
  Future<Job?> bid(int amount) => _mutate(() => _jobs.bid(jobId, amount));
  Future<Job?> advance(JobStatus to) => _mutate(() => _jobs.advance(jobId, to));
  Future<Job?> cancelQuoted(String reason, String revision) =>
      _mutate(() => _jobs.cancelQuoted(jobId, reason, revision));

  Future<Job?> cancel(String reason) => _mutate(() => _jobs.cancel(jobId, reason));

  /// The driver saying the goods went back after a cancellation.
  Future<Job?> recordReturn() => _mutate(() => _jobs.recordReturn(jobId));

  Future<bool> verifyOtp(String code) async {
    lastError = null;
    try {
      return await _jobs.verifyPodOtp(jobId, code);
    } on ApiException catch (error) {
      lastError = error;
      return false;
    }
  }

  Future<Job?> submitProof({
    required List<String> photoPaths,
    required List<int> signaturePng,
    required double lat,
    required double lng,
    required DateTime capturedAt,
    bool photosWaived = false,
    String? waiverReason,
  }) {
    return _mutate(
      () => _jobs.submitPod(
        jobId: jobId,
        photoPaths: photoPaths,
        signaturePng: signaturePng,
        lat: lat,
        lng: lng,
        capturedAt: capturedAt,
        photosWaived: photosWaived,
        waiverReason: waiverReason,
      ),
    );
  }

  Future<JobRating?> rate({
    required int stars,
    required List<String> tags,
    String? comment,
  }) async {
    try {
      final JobRating rating = await _jobs.rate(jobId, stars: stars, tags: tags, comment: comment);
      final Job? current = state.valueOrNull;
      if (current != null) {
        state = AsyncValue<Job>.data(current.copyWith(rating: rating));
      }
      return rating;
    } on ApiException catch (error, stack) {
      if (!state.hasValue) state = AsyncValue<Job>.error(error, stack);
      return null;
    }
  }

  Future<Job?> _mutate(Future<Job> Function() action) async {
    lastError = null;
    try {
      final Job job = await action();
      state = AsyncValue<Job>.data(job);
      return job;
    } on ApiException catch (error, stack) {
      lastError = error;
      // A failed action must not replace a job that is on screen: the driver
      // needs the address and the phone number even when the tap failed.
      if (!state.hasValue) {
        state = AsyncValue<Job>.error(error, stack);
      }
      return null;
    }
  }
}

final jobDetailProvider =
    StateNotifierProvider.autoDispose.family<JobDetailController, AsyncValue<Job>, String>(
  (Ref ref, String jobId) => JobDetailController(
    jobId: jobId,
    jobs: ref.watch(jobRepositoryProvider),
  ),
);

/// The driver's track for a job, read by the shipper's map. Invalidated on a
/// timer by the tracking screen while it is on screen.
final jobTrackProvider = FutureProvider.autoDispose.family<List<JobLocation>, String>(
  (Ref ref, String jobId) => ref.watch(jobRepositoryProvider).track(jobId),
);
