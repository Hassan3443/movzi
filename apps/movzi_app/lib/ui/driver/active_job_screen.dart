import '../shared/job_card.dart';
import 'dart:async';

import 'package:movzi_app/core/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/nav/nav_launcher.dart';

import '../../core/config/vehicle_classes.dart';
import '../../core/formatting/cairo_date.dart';
import '../../core/formatting/money_format.dart';
import '../../core/theme/tokens.dart';
import '../../data/api/api_exception.dart';
import '../../data/local/location_service.dart';
import '../../data/local/offline_queue.dart';
import '../../data/models/job.dart';
import '../../data/models/requests.dart';
import '../../data/models/zone.dart';
import '../../data/state/driver_controller.dart';
import '../../data/state/jobs_controller.dart';
import '../../data/state/providers.dart';
import '../../data/state/sync_controller.dart';
import '../../data/state/zones_controller.dart';
import '../../l10n/app_localizations.dart';
import '../shared/async_state_view.dart';
import '../shared/wide_page.dart';
import '../shared/desktop_patterns.dart';
import '../shared/job_status_labels.dart';
import '../shared/offline_banner.dart';
import '../shared/photo_picker.dart';
import '../shared/policy_content.dart';
import '../shared/policy_screens.dart';
import '../shared/stage_tracker.dart';
import '../shared/status_timeline.dart';
import '../shared/vehicle_class_icon.dart';
import '../shared/primary_action_button.dart';
import '../shared/bidi.dart';
import '../shared/zone_label.dart';
import '../shared/section_card.dart';
import '../shared/status_timeline.dart';
import '../shared/tracking_map.dart';
import 'pod_screen.dart';
import 'widgets/move_panels.dart';
import '../shared/contact_screen.dart';

/// The load in hand. One screen, one next step, and the two phone numbers
/// that matter.
///
/// While this screen is open the driver's position is sent every thirty
/// seconds. If there is no network the ping goes into the offline queue and
/// is replayed later, so the shipper's map has a line even through a dead
/// patch.
class ActiveJobScreen extends ConsumerStatefulWidget {
  const ActiveJobScreen({required this.jobId, super.key});

  final String jobId;

  @override
  ConsumerState<ActiveJobScreen> createState() => _ActiveJobScreenState();
}

class _ActiveJobScreenState extends ConsumerState<ActiveJobScreen> {
  Timer? _pingTimer;
  Timer? _clockTimer;
  bool _busy = false;
  bool _cashBusy = false;
  bool _trackingStarted = false;

  /// The last fix this device took, which is also the ping it sent: the marker
  /// and the server's track cannot disagree.
  LocationFix? _lastFix;

  /// True while a manual ping is in flight, so the button cannot be tapped twice.
  bool _pinging = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _startTracking());
    _clockTimer = Timer.periodic(AppContent.clockTick, (_) {
      if (mounted) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _pingTimer?.cancel();
    _clockTimer?.cancel();
    super.dispose();
  }

  Future<void> _startTracking() async {
    if (_trackingStarted) {
      return;
    }
    _trackingStarted = true;
    // The timer goes up first. When the first ping threw, the line that starts the timer
    // was never reached, so one bad permission answer meant no ping for the rest of the
    // trip - which is what a driver on the web saw: an empty track and no error.
    _pingTimer = Timer.periodic(AppContent.ping, (_) => _sendPing());
    await _sendPing();
  }

  /// Sends one position. Returns false when no fix could be taken, so a caller can say so.
  Future<bool> _sendPing() async {
    final LocationService location = ref.read(locationServiceProvider);
    LocationFix? fix;
    try {
      fix = await location.current();
    } on Object {
      fix = null;
    }
    if (fix == null || !mounted) {
      return false;
    }
    setState(() => _lastFix = fix);
    final String key = 'ping-${widget.jobId}-${fix.at.microsecondsSinceEpoch}';
    try {
      await ref.read(jobRepositoryProvider).postLocation(
            widget.jobId,
            LocationPingBody(lat: fix.lat, lng: fix.lng, at: fix.at),
            idempotencyKey: key,
          );
      // That ping is a new point on the same track the shipper's map reads, so
      // refresh it from the same provider instead of keeping a second copy.
      ref.invalidate(jobTrackProvider(widget.jobId));
      // A successful ping is proof the network is back: drain anything queued.
      final SyncState sync = ref.read(syncProvider);
      if (sync.hasPending) {
        await ref.read(syncProvider.notifier).flush();
      }
    } on ApiException catch (error) {
      if (error.failure == ApiFailure.network || error.failure == ApiFailure.timeout) {
        await ref.read(offlineQueueProvider).enqueue(
              QueuedOp.locationPing(
                jobId: widget.jobId,
                lat: fix.lat,
                lng: fix.lng,
                at: fix.at,
              ),
            );
        await ref.read(syncProvider.notifier).refreshCount();
        ref.read(syncProvider.notifier).startLoop();
      }
    }
    return true;
  }

  Future<void> _call(String? phone) async {
    if (phone == null || phone.isEmpty) {
      return;
    }
    await launchUrl(Uri(scheme: 'tel', path: phone));
  }

  Future<void> _openMaps(String? address) async {
    if (address == null || address.isEmpty) {
      return;
    }
    // The maps app is the driver's own choice, read when the turn is opened.
    await openNavigation(address: address);
  }

  String _nextLabel(AppLocalizations l10n, JobStatus status) {
    switch (status) {
      case JobStatus.assigned:
        return l10n.advanceToEnRoute;
      case JobStatus.enRoutePickup:
        return l10n.advanceToAtPickup;
      case JobStatus.atPickup:
        return l10n.advanceToLoaded;
      case JobStatus.loaded:
        return l10n.advanceToInTransit;
      case JobStatus.inTransit:
        return l10n.advanceToAtDropoff;
      case JobStatus.atDropoff:
        return l10n.podStart;
      default:
        return l10n.statusLocked;
    }
  }

  IconData _nextIcon(JobStatus status) {
    switch (status) {
      case JobStatus.assigned:
        return Icons.navigation_rounded;
      case JobStatus.enRoutePickup:
        return Icons.place_rounded;
      case JobStatus.atPickup:
        return Icons.inventory_2_rounded;
      case JobStatus.loaded:
        return Icons.local_shipping_rounded;
      case JobStatus.inTransit:
        return Icons.flag_rounded;
      case JobStatus.atDropoff:
        return Icons.verified_rounded;
      default:
        return Icons.lock_rounded;
    }
  }

  /// The goods at pickup, before loading. Kept on this screen rather than in a
  /// wizard: the driver is standing at the load and should not have to find it.
  final List<String> _conditionPhotos = <String>[];

  bool _conditionBusy = false;

  Future<void> _addConditionPhoto() async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    if (_conditionPhotos.length >= AppLimits.photos) {
      _notify(l10n.conditionMaxReached);
      return;
    }
    final String? path = await const PhotoPicker().pickFromCamera();
    if (!mounted) {
      return;
    }
    if (path == null) {
      _notify(l10n.podPhotoUnavailable);
      return;
    }
    setState(() => _conditionPhotos.add(path));
  }

  /// The same photo from the gallery, as its own tap: a picker started after an
  /// await has lost the gesture that lets it open, so the two paths cannot be
  /// chained behind one button. A denied camera must not be a dead end.
  Future<void> _addConditionPhotoFromGallery() async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    if (_conditionPhotos.length >= AppLimits.photos) {
      _notify(l10n.conditionMaxReached);
      return;
    }
    final String? path = await const PhotoPicker().pickFromGallery();
    if (!mounted) {
      return;
    }
    if (path == null) {
      _notify(l10n.podPhotoUnavailable);
      return;
    }
    setState(() => _conditionPhotos.add(path));
  }

  void _notify(String message) {
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _saveCondition() async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    if (_conditionPhotos.length < AppLimits.minConditionPhotos) {
      _notify(l10n.conditionNeedTwo);
      return;
    }
    setState(() => _conditionBusy = true);
    final LocationFix? fix = await ref.read(locationServiceProvider).current();
    if (!mounted) {
      return;
    }
    if (fix == null) {
      setState(() => _conditionBusy = false);
      _notify(l10n.errLocationDenied);
      return;
    }
    final DateTime capturedAt = DateTime.now().toUtc();
    final List<String> photos = List<String>.from(_conditionPhotos);
    try {
      await ref.read(jobRepositoryProvider).submitConditionPhotos(
            jobId: widget.jobId,
            photoPaths: photos,
            lat: fix.lat,
            lng: fix.lng,
            capturedAt: capturedAt,
          );
      if (!mounted) {
        return;
      }
      setState(() {
        _conditionPhotos.clear();
        _conditionBusy = false;
        _conditionUploaded = true;
      });
      ref.invalidate(jobDetailProvider(widget.jobId));
      _notify(l10n.conditionSaved);
    } on ApiException catch (error) {
      if (!mounted) {
        return;
      }
      if (error.failure == ApiFailure.network || error.failure == ApiFailure.timeout) {
        // Still standing at the pickup with no signal: keep the photos on the
        // phone and let the queue send them.
        await ref.read(offlineQueueProvider).enqueue(
              QueuedOp.condition(
                jobId: widget.jobId,
                photoPaths: photos,
                lat: fix.lat,
                lng: fix.lng,
                capturedAt: capturedAt,
              ),
            );
        await ref.read(syncProvider.notifier).refreshCount();
        ref.read(syncProvider.notifier).startLoop();
        if (!mounted) {
          return;
        }
        setState(() {
          _conditionPhotos.clear();
          _conditionBusy = false;
          _conditionUploaded = false;
        });

        _notify(l10n.conditionQueued);
        return;
      }
      setState(() => _conditionBusy = false);
      _notify(errorMessage(context, error));
    }
  }

  bool _returnRecorded = false;

  /// True once the photos in this panel have reached the server, false while they
  /// are still only on the phone. The screen shows the difference in words: the
  /// audit found a driver with no signal told "saved", with nothing saying whether
  /// the office could see the damage yet (page 9).
  bool _conditionUploaded = false;

  Future<void> _openRoute(double? lat, double? lng, String? address) async {
    await openNavigation(lat: lat, lng: lng, address: address);
  }

  /// The driver says he took the cash. The dialog names the exact amount, because
  /// this is the number the platform holds him to, and it is the job's, not
  /// something he types.
  Future<void> _confirmCash(Job job) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final bool arabic = l10n.isArabic;
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: Text(l10n.cashConfirmTitle),
        content: Text(l10n.cashConfirmBody(MoneyFormat.egp(job.total, arabic: arabic))),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.cashCollectedAction),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await _sendCash(job, status: 'collected', key: 'cash-${job.id}-collected');
  }

  /// Something went wrong at the door. The three answers the backend knows are
  /// offered here, and a note is required because ops has to read what happened.
  Future<void> _reportCashProblem(Job job) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final _CashProblem? result = await showModalBottomSheet<_CashProblem>(
      context: context,
      isScrollControlled: true,
      builder: (BuildContext context) => _CashProblemSheet(job: job, l10n: l10n),
    );
    if (result == null || !mounted) return;
    await _sendCash(
      job,
      status: result.status,
      collectedAmount: result.collectedAmount,
      note: result.note,
      key: 'cash-${job.id}-${result.status}',
    );
  }

  Future<void> _sendCash(
    Job job, {
    required String status,
    int? collectedAmount,
    String? note,
    required String key,
  }) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    setState(() => _cashBusy = true);
    try {
      await ref.read(driverRepositoryProvider).recordCashCollection(
            jobId: job.id,
            status: status,
            collectedAmount: collectedAmount,
            note: note,
            key: key,
          );
      await ref.read(jobDetailProvider(job.id).notifier).refresh();
      if (!mounted) return;
      setState(() => _cashBusy = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.cashRecordedSnack)));
    } catch (error) {
      if (!mounted) return;
      setState(() => _cashBusy = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.toString())));
    }
  }

  Future<void> _recordReturn(Job job) async {
    setState(() => _busy = true);
    final Job? updated = await ref.read(jobDetailProvider(job.id).notifier).recordReturn();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _returnRecorded = updated != null;
    });
    if (updated == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).errUnknown)),
      );
    }
  }

  Future<void> _advance(Job job) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    if (job.status == JobStatus.atDropoff) {
      final bool? done = await Navigator.of(context).push<bool>(
        MaterialPageRoute<bool>(
          builder: (_) => PodScreen(jobId: job.id),
        ),
      );
      if (!mounted) return;
      ref.read(jobDetailProvider(job.id).notifier).refresh();
      if (done == true) {
        ref.read(activeJobsProvider.notifier).refresh();
        ref.read(driverJobsProvider.notifier).refresh(status: 'requested');
        ref.invalidate(walletProvider);
      }
      return;
    }
    final JobStatus? target = job.status.nextDriverState;
    if (target == null) {
      return;
    }
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: Text(l10n.confirmAdvanceTitle),
        content: Text('${l10n.confirmAdvanceBody}\n\n${jobStatusLabel(l10n, target)}'),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.confirm),
          ),
        ],
      ),
    );
    if (confirmed != true) {
      return;
    }
    setState(() => _busy = true);
    final Job? updated = await ref.read(jobDetailProvider(job.id).notifier).advance(target);
    if (!mounted) {
      return;
    }
    setState(() => _busy = false);
    if (updated == null) {
      final reason = ref.read(jobDetailProvider(job.id).notifier).lastError;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(reason == null ? l10n.errConflict : errorMessage(context, reason))),
      );
      return;
    }
    // The job is in both lists: the active tab shows it, the feed stops offering it.
    ref.read(activeJobsProvider.notifier).replace(updated);
    ref.read(driverJobsProvider.notifier).replace(updated);
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    ref.listen(syncProvider, (SyncState? previous, SyncState next) {
      if (previous?.syncing == true && !next.syncing && next.lastOutcome != null) {
        ref.read(jobDetailProvider(widget.jobId).notifier).refresh();
      }
    });
    final SyncState sync = ref.watch(syncProvider);
    final bool queuedCondition = ref.read(offlineQueueProvider).pending.any(
        (QueuedOp op) => op.kind == QueuedOpKind.condition && op.jobId == widget.jobId);
    final AsyncValue<Job> jobAsync = ref.watch(jobDetailProvider(widget.jobId));
    final Job? current = jobAsync.valueOrNull;

    return Scaffold(
      appBar: AppBar(
        // The title and the reference share one line, and at a large text scale
        // they cannot both keep their natural width: the pair scales down
        // together rather than pushing the app bar's actions off the screen.
        title: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(l10n.activeJobTitle),
              const SizedBox(width: AppSpacing.sm),
              MoveRef(id: widget.jobId),
            ],
          ),
        ),
        actions: <Widget>[
          IconButton(
            onPressed: () => ref.read(jobDetailProvider(widget.jobId).notifier).refresh(),
            icon: const Icon(Icons.refresh_rounded),
            tooltip: l10n.retry,
          ),
          if (current != null && !current.status.isTerminal)
            IconButton(
              onPressed: () => _reportProblem(context, current),
              icon: const Icon(Icons.report_outlined),
              tooltip: l10n.reportProblem,
            ),
        ],
      ),
      body: AsyncStateView<Job>(
        value: jobAsync,
        onRetry: () => ref.read(jobDetailProvider(widget.jobId).notifier).refresh(),
        builder: (BuildContext context, Job job) => _body(context, job, l10n, theme, sync, queuedCondition),
      ),
      bottomNavigationBar: current == null ? null : _actionBar(context, current, queuedCondition),
    );
  }

  Widget _body(BuildContext context, Job job, AppLocalizations l10n, ThemeData theme,
      SyncState sync, bool queuedCondition) {
    final bool finished =
        job.status == JobStatus.delivered || job.status == JobStatus.completed;
    final bool cancelled = job.status == JobStatus.cancelled;
    final bool collecting = job.status == JobStatus.atDropoff || finished;
    final bool conditionStage = job.status == JobStatus.atPickup ||
        job.status == JobStatus.loaded ||
        job.status == JobStatus.inTransit ||
        job.status == JobStatus.atDropoff;
    final bool showCondition =
        !queuedCondition && !job.hasCondition && conditionStage && !cancelled;
    final bool conditionOnDevice = sync.hasPending &&
        ref.read(offlineQueueProvider).pending.any(
            (QueuedOp op) => op.jobId == widget.jobId && op.kind == QueuedOpKind.condition);

    final AsyncValue<List<JobLocation>> track = ref.watch(jobTrackProvider(widget.jobId));
    final List<JobLocation> points = track.valueOrNull ?? const <JobLocation>[];
    final AsyncValue<List<Zone>> zones = ref.watch(zonesProvider);
    final LatLng? myPosition = _lastFix == null ? null : LatLng(_lastFix!.lat, _lastFix!.lng);
    final String? nextStep = job.status.nextDriverState == null ? null : _nextLabel(l10n, job.status);

    final List<Widget> blocks = <Widget>[
      const OfflineBanner(),
      DriverStageHeader(job: job, nextStep: nextStep),
      const SizedBox(height: AppSpacing.sm),
      JobStageTracker(status: job.status, arabic: l10n.isArabic, asDriver: true),
      if (job.dispute != null) ...<Widget>[
        const SizedBox(height: AppSpacing.md),
        _DisputeNotice(dispute: job.dispute!),
      ],
      if (cancelled && job.cancellation != null && job.cancellation!.compensation > 0) ...<Widget>[
        const SizedBox(height: AppSpacing.md),
        _CancelledNotice(
          amount: job.cancellation!.compensation,
          pickupAddress: job.pickupAddress,
        ),
      ],
      if (cancelled) ...<Widget>[
        const SizedBox(height: AppSpacing.md),
        _ReturnCard(
          job: job,
          l10n: l10n,
          busy: _busy,
          recorded: _returnRecorded || job.cancellation?.returnedAt != null,
          onOpenRoute: () => _openRoute(job.pickupLat, job.pickupLng, job.pickupAddress),
          onRecord: () => _recordReturn(job),
        ),
      ] else ...<Widget>[
        const SizedBox(height: AppSpacing.md),
        DriverDestinationCard(job: job, arabic: l10n.isArabic),
        // The money sits directly under the destination, where the screen has
        // room for the whole card. Under the contact row it was the last thing
        // before the pinned action and the bar cut it in half - cash on delivery
        // and the net fare are the two numbers a driver cannot afford to have
        // half-drawn (Hassan, section 13).
        if (job.isCashOnDelivery || collecting || finished) ...<Widget>[
          const SizedBox(height: AppSpacing.sm),
          DriverCashCard(
            job: job,
            arabic: l10n.isArabic,
            busy: _cashBusy,
            // The two answers are offered only while the door is open and nothing
            // has been recorded: a completed job shows what was recorded instead.
            onCollect: job.status == JobStatus.atDropoff && job.cash == null
                ? () => _confirmCash(job)
                : null,
            onProblem: job.status == JobStatus.atDropoff && job.cash == null
                ? () => _reportCashProblem(job)
                : null,
          ),
        ],
        const SizedBox(height: AppSpacing.sm),
        DriverContactTile(job: job, arabic: l10n.isArabic),
      ],
      if (showCondition) ...<Widget>[
        const SizedBox(height: AppSpacing.sm),
        CargoPhotoGrid(
          photos: _conditionPhotos,
          busy: _conditionBusy,
          uploaded: _conditionUploaded,
          savedOnDevice: conditionOnDevice,
          hint: job.status == JobStatus.atPickup ? l10n.cargoPhotosHint : l10n.conditionRecovery,
          onAddCamera: _addConditionPhoto,
          onAddGallery: _addConditionPhotoFromGallery,
          onRemove: (String path) => setState(() => _conditionPhotos.remove(path)),
        ),
        const SizedBox(height: AppSpacing.xs),
        PrimaryActionButton(
          label: l10n.conditionSave,
          busy: _conditionBusy,
          onPressed: _conditionPhotos.length < AppLimits.minConditionPhotos || _conditionBusy
              ? null
              : _saveCondition,
        ),
      ],
      if (finished) ...<Widget>[
        const SizedBox(height: AppSpacing.sm),
        SectionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(l10n.jobCompletedTitle, style: theme.textTheme.titleLarge),
              const SizedBox(height: AppSpacing.xxs),
              Text(l10n.jobCompletedBody, style: theme.textTheme.bodyMedium),
              const SizedBox(height: AppSpacing.sm),
              DetailRow(
                label: l10n.driverPayoutLabel,
                value: job.driverPayout == null
                    ? l10n.payUnknown
                    : MoneyFormat.egp(job.driverPayout!, arabic: l10n.isArabic),
                emphasized: true,
              ),
            ],
          ),
        ),
      ],
      const SizedBox(height: AppSpacing.md),
      _MoveDetails(
        job: job,
        l10n: l10n,
        theme: theme,
        track: points,
        zones: zones.valueOrNull,
        myPosition: myPosition,
        onOpenMaps: _openMaps,
        pinging: _pinging,
        onPing: () async {
          setState(() => _pinging = true);
          final bool sent = await _sendPing();
          if (!mounted) return;
          setState(() => _pinging = false);
          if (!sent) _notify(l10n.errLocationDenied);
        },
      ),
    ];

    return ListView(
      // The next-step bar is pinned under this list; the last card - which is
      // the cash to collect - has to end above it (Hassan, section 13).
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screen,
        AppSpacing.sm,
        AppSpacing.screen,
        AppSpacing.stickyAction,
      ),
      children: blocks,
    );
  }

  /// The one thing to do next, pinned where a thumb reaches it.
  Widget? _actionBar(BuildContext context, Job job, bool queuedCondition) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    if (job.status.isTerminal) return null;
    final bool finished = job.status == JobStatus.delivered;
    if (finished) return null;
    final String label = _nextLabel(l10n, job.status);
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.screen,
          AppSpacing.xs,
          AppSpacing.screen,
          AppSpacing.xs,
        ),
        decoration: const BoxDecoration(
          color: AppColors.surface,
          border: Border(top: BorderSide(color: AppColors.divider)),
        ),
        child: PrimaryActionButton(
          label: label,
          icon: _nextIcon(job.status),
          tone: ActionTone.lime,
          busy: _busy,
          height: AppSpacing.driverPrimaryTouch,
          onPressed: () => _advance(job),
        ),
      ),
    );
  }

  /// Reporting is a list of the things that actually go wrong, and each one
  /// leads somewhere that exists: the person to call, the photos to take, or
  /// support. Nothing here pretends a report was filed.
  Future<void> _reportProblem(BuildContext context, Job job) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final String? receiver = job.receiverPhone;
    final String? shipper = job.shipperPhone;
    final _Problem? picked = await showModalBottomSheet<_Problem>(
      context: context,
      showDragHandle: true,
      builder: (BuildContext sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md, 0, AppSpacing.md, AppSpacing.xs),
              child: Text(l10n.reportProblem,
                  style: Theme.of(sheet)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700)),
            ),
            for (final _Problem problem in _Problem.values)
              ListTile(
                leading: Icon(problem.icon),
                title: Text(problem.label(l10n)),
                onTap: () => Navigator.of(sheet).pop(problem),
              ),
          ],
        ),
      ),
    );
    if (picked == null || !mounted) return;
    switch (picked) {
      case _Problem.customerSilent:
      case _Problem.receiverMissing:
      case _Problem.wrongAddress:
        final String? phone = picked == _Problem.receiverMissing ? receiver : shipper;
        if (phone != null && phone.trim().isNotEmpty) {
          await _call(phone);
          return;
        }
        await _openSupport(context, l10n);
      case _Problem.damaged:
        // The photos are the report: they are what ops reads when the claim
        // arrives. Scroll the driver to them rather than filing a sentence.
        _notify(l10n.cargoPhotosHint);
      case _Problem.loading:
      case _Problem.delivery:
      case _Problem.payment:
      case _Problem.other:
        await _openSupport(context, l10n);
    }
  }

  Future<void> _openSupport(BuildContext context, AppLocalizations l10n) async {
    final bool? go = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: Text(l10n.reportProblem),
        content: Text(l10n.reportProblemBody),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text(l10n.close)),
          FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true), child: Text(l10n.contactSupport)),
        ],
      ),
    );
    if (go != true || !context.mounted) return;
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => const ContactScreen(),
      ),
    );
  }
}

enum _Problem { customerSilent, receiverMissing, wrongAddress, loading, delivery, payment, damaged, other }

extension on _Problem {
  IconData get icon => switch (this) {
        _Problem.customerSilent => Icons.phone_missed_rounded,
        _Problem.receiverMissing => Icons.person_off_outlined,
        _Problem.wrongAddress => Icons.wrong_location_outlined,
        _Problem.loading => Icons.inventory_2_outlined,
        _Problem.delivery => Icons.local_shipping_outlined,
        _Problem.payment => Icons.payments_outlined,
        _Problem.damaged => Icons.broken_image_outlined,
        _Problem.other => Icons.more_horiz_rounded,
      };

  String label(AppLocalizations l10n) => switch (this) {
        _Problem.customerSilent => l10n.problemCustomerSilent,
        _Problem.receiverMissing => l10n.problemReceiverMissing,
        _Problem.wrongAddress => l10n.problemWrongAddress,
        _Problem.loading => l10n.problemLoading,
        _Problem.delivery => l10n.problemDelivery,
        _Problem.payment => l10n.problemPayment,
        _Problem.damaged => l10n.problemDamaged,
        _Problem.other => l10n.problemOther,
      };
}

/// Everything that is true but is not the next action: the two addresses, the
/// load, the money and the track. Folded away by default so the driver does not
/// scroll past it to reach the button that moves the job on.
class _MoveDetails extends StatefulWidget {
  const _MoveDetails({
    required this.job,
    required this.l10n,
    required this.theme,
    required this.track,
    required this.zones,
    required this.myPosition,
    required this.onOpenMaps,
    required this.onPing,
    required this.pinging,
  });

  final Job job;
  final AppLocalizations l10n;
  final ThemeData theme;
  final List<JobLocation> track;
  final List<Zone>? zones;
  final LatLng? myPosition;
  final Future<void> Function(String? address) onOpenMaps;
  final Future<void> Function() onPing;
  final bool pinging;

  @override
  State<_MoveDetails> createState() => _MoveDetailsState();
}

class _MoveDetailsState extends State<_MoveDetails> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = widget.l10n;
    final Job job = widget.job;
    final bool arabic = l10n.isArabic;
    return SectionCard(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          InkWell(
            onTap: () => setState(() => _open = !_open),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
              child: Row(
                children: <Widget>[
                  const Icon(Icons.receipt_long_outlined, size: 20, color: AppColors.deepGreen),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: Text(l10n.moveDetailsTitle,
                        style: widget.theme.textTheme.titleSmall
                            ?.copyWith(fontWeight: FontWeight.w700)),
                  ),
                  Icon(_open ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                      color: AppColors.inkMuted),
                ],
              ),
            ),
          ),
          if (_open) ...<Widget>[
            const Divider(height: 1),
            const SizedBox(height: AppSpacing.sm),
            _AddressBlock(
              icon: Icons.trip_origin_rounded,
              color: AppColors.greenMid,
              label: l10n.pickupLabelShort,
              address: job.pickupAddress ?? job.pickupLabel(arabic, ''),
              onNavigate: () => widget.onOpenMaps(job.pickupAddress ?? job.pickupZoneName),
            ),
            const SizedBox(height: AppSpacing.sm),
            _AddressBlock(
              icon: Icons.place_rounded,
              color: AppColors.deepGreen,
              label: l10n.dropoffLabelShort,
              address: job.dropoffAddress ?? job.dropoffLabel(arabic, ''),
              onNavigate: () => widget.onOpenMaps(job.dropoffAddress ?? job.dropoffZoneName),
            ),
            const SizedBox(height: AppSpacing.sm),
            const Divider(height: 1),
            const SizedBox(height: AppSpacing.xs),
            if (job.vehicleCode != null)
              DetailRow(
                label: l10n.vehicleShort,
                value: VehicleCatalog.byCode(job.vehicleCode)?.name(arabic: arabic) ??
                    job.vehicleCode!,
              ),
            if (job.items.isNotEmpty)
              DetailRow(
                label: l10n.whatTitle,
                value: job.items
                    .map((JobItem item) =>
                        '${item.category} × ${item.quantity}')
                    .join('، '),
              ),
            if (job.distanceKm != null)
              DetailRow(
                  label: l10n.distanceLabel,
                  value: MoneyFormat.distanceKm(job.distanceKm!, arabic: arabic)),
            if (job.scheduledAt != null)
              DetailRow(
                  label: l10n.scheduledAtLabel,
                  value: CairoDate.dayOrDate(job.scheduledAt!, arabic: arabic)),
            if (job.needsLoadingHelp)
              DetailRow(label: l10n.isArabic ? 'التحميل' : 'Loading', value: l10n.isArabic ? 'مطلوب مساعد' : 'Helper needed'),
            if (job.stairsFloors > 0)
              DetailRow(label: l10n.isArabic ? 'أدوار السلم' : 'Stair floors', value: '${job.stairsFloors}'),
            if (job.notes != null && job.notes!.trim().isNotEmpty)
              DetailRow(label: l10n.notesLabel, value: job.notes!.trim()),
            const SizedBox(height: AppSpacing.xxs),
            const Divider(height: 1),
            const SizedBox(height: AppSpacing.xxs),
            DetailRow(label: l10n.tripTotal, value: MoneyFormat.egp(job.total, arabic: arabic)),
            if (job.commission != null)
              DetailRow(
                label: l10n.platformCommission,
                value: MoneyFormat.signedEgp(-job.commission!.abs(), arabic: arabic),
              ),
            if (job.driverPayout != null)
              DetailRow(
                label: l10n.driverPayoutLabel,
                value: MoneyFormat.egp(job.driverPayout!, arabic: arabic),
                emphasized: true,
              ),
            const SizedBox(height: AppSpacing.sm),
            JobStatusTimeline(
              status: job.status,
              events: job.events,
              arabic: arabic,
              dense: true,
            ),
            const SizedBox(height: AppSpacing.sm),
            TrackingMap(
              track: widget.track,
              pickup: job.pickupPoint(widget.zones),
              dropoff: job.dropoffPoint(widget.zones),
              driverPosition: widget.myPosition,
              semanticLabel: (job.pickupAddress?.trim().isNotEmpty ?? false) &&
                      (job.dropoffAddress?.trim().isNotEmpty ?? false)
                  ? l10n.mapRouteDescription(job.pickupAddress!.trim(), job.dropoffAddress!.trim())
                  : null,
            ),
            const SizedBox(height: AppSpacing.xs),
            OutlinedButton.icon(
              onPressed: widget.pinging ? null : widget.onPing,
              icon: const Icon(Icons.my_location_rounded, size: 18),
              label: Text(l10n.sendLocationNow),
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
        ],
      ),
    );
  }
}

class _AddressBlock extends StatelessWidget {
  const _AddressBlock({
    required this.icon,
    required this.color,
    required this.label,
    required this.address,
    required this.onNavigate,
  });

  final IconData icon;
  final Color color;
  final String label;
  final String address;
  final VoidCallback onNavigate;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Icon(icon, size: 18, color: color),
        const SizedBox(width: AppSpacing.xs),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(label, style: text.labelSmall?.copyWith(color: AppColors.inkMuted)),
              Text(address,
                  style: text.bodyMedium, maxLines: 3, overflow: TextOverflow.ellipsis),
            ],
          ),
        ),
        IconButton(
          onPressed: onNavigate,
          tooltip: AppLocalizations.of(context).openInMaps,
          icon: const Icon(Icons.near_me_outlined, size: 20),
        ),
      ],
    );
  }
}

/// The goods go back to the sender, and the driver says when they did.
class _ReturnCard extends StatelessWidget {
  const _ReturnCard({
    required this.job,
    required this.l10n,
    required this.busy,
    required this.recorded,
    required this.onOpenRoute,
    required this.onRecord,
  });

  final Job job;
  final AppLocalizations l10n;
  final bool busy;
  final bool recorded;
  final VoidCallback onOpenRoute;
  final VoidCallback onRecord;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    return SectionCard(
      title: l10n.returnTitle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(l10n.returnBody, style: text.bodyMedium),
          const SizedBox(height: AppSpacing.sm),
          _AddressBlock(
            icon: Icons.keyboard_return_rounded,
            color: AppColors.deepGreen,
            label: l10n.returnAddressLabel,
            address: job.pickupAddress ?? job.pickupLabel(l10n.isArabic, ''),
            onNavigate: onOpenRoute,
          ),
          const SizedBox(height: AppSpacing.sm),
          OutlinedButton.icon(
            onPressed: onOpenRoute,
            icon: const Icon(Icons.navigation_rounded, size: 18),
            label: Text(l10n.openReturnRoute),
          ),
          const SizedBox(height: AppSpacing.xs),
          PrimaryActionButton(
            label: recorded ? l10n.returnRecorded : l10n.recordReturn,
            icon: Icons.check_rounded,
            busy: busy,
            onPressed: recorded ? null : onRecord,
          ),
          const SizedBox(height: AppSpacing.xs),
          DetailRow(
            label: l10n.compensationRow,
            value: (job.cancellation?.compensation ?? 0) > 0
                ? MoneyFormat.egp(job.cancellation!.compensation, arabic: l10n.isArabic)
                : l10n.payUnknown,
            emphasized: true,
          ),
        ],
      ),
    );
  }
}

class _DisputeNotice extends StatelessWidget {
  const _DisputeNotice({required this.dispute});

  final JobDispute dispute;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(children: <Widget>[
            const Icon(Icons.gavel_rounded, color: AppColors.warning),
            const SizedBox(width: AppSpacing.xs),
            Expanded(
              child: Text(l10n.disputeTitle,
                  style: theme.textTheme.titleSmall?.copyWith(color: AppColors.warning)),
            ),
          ]),
          const SizedBox(height: AppSpacing.xxs),
          Text(dispute.reason, style: theme.textTheme.bodyMedium),
          if (dispute.isOpen)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.xxs),
              child: Text(l10n.disputeUnderReview, style: theme.textTheme.bodySmall),
            ),
        ],
      ),
    );
  }
}

class _CancelledNotice extends StatelessWidget {
  const _CancelledNotice({required this.amount, this.pickupAddress});

  final int amount;
  final String? pickupAddress;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(l10n.driverCancelledTitle, style: theme.textTheme.titleSmall),
          const SizedBox(height: AppSpacing.xxs),
          Text(
              l10n.driverCancelledBody(MoneyFormat.egp(amount, arabic: l10n.isArabic)),
              style: theme.textTheme.bodyMedium,
            ),
          const SizedBox(height: AppSpacing.xs),
          DetailRow(
            label: l10n.compensationRow,
            value: MoneyFormat.egp(amount, arabic: l10n.isArabic),
            emphasized: true,
          ),
        ],
      ),
    );
  }
}


/// What went wrong with the cash, in the driver's own words.
class _CashProblem {
  const _CashProblem({required this.status, this.collectedAmount, required this.note});
  final String status;
  final int? collectedAmount;
  final String note;
}

class _CashProblemSheet extends StatefulWidget {
  const _CashProblemSheet({required this.job, required this.l10n});
  final Job job;
  final AppLocalizations l10n;

  @override
  State<_CashProblemSheet> createState() => _CashProblemSheetState();
}

class _CashProblemSheetState extends State<_CashProblemSheet> {
  String _status = 'refused';
  final TextEditingController _note = TextEditingController();
  final TextEditingController _amount = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    _amount.dispose();
    super.dispose();
  }

  void _send() {
    final AppLocalizations l10n = widget.l10n;
    final String note = _note.text.trim();
    if (note.isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.cashNoteRequired)));
      return;
    }
    int? collected;
    if (_status == 'partial') {
      collected = int.tryParse(_amount.text.trim().replaceAll(RegExp(r'[^0-9]'), ''));
      if (collected == null || collected <= 0 || collected >= widget.job.total) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(l10n.cashPartialInvalid)));
        return;
      }
    }
    Navigator.of(context).pop(_CashProblem(status: _status, collectedAmount: collected, note: note));
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = widget.l10n;
    final ThemeData theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.only(
        left: AppSpacing.md,
        right: AppSpacing.md,
        top: AppSpacing.md,
        bottom: MediaQuery.viewInsetsOf(context).bottom + AppSpacing.md,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(l10n.cashProblemTitle, style: theme.textTheme.titleMedium),
          const SizedBox(height: AppSpacing.xs),
          for (final (String value, String label) in <(String, String)>[
            ('refused', l10n.cashProblemRefused),
            ('partial', l10n.cashProblemPartial),
            ('wrong_amount', l10n.cashProblemWrong),
          ])
            RadioListTile<String>(
              value: value,
              groupValue: _status,
              onChanged: (String? next) => setState(() => _status = next ?? _status),
              title: Text(label),
              contentPadding: EdgeInsets.zero,
            ),
          if (_status == 'partial') ...<Widget>[
            TextField(
              controller: _amount,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(labelText: l10n.cashPartialLabel),
            ),
            const SizedBox(height: AppSpacing.xs),
          ],
          TextField(
            controller: _note,
            minLines: 2,
            maxLines: 4,
            decoration: InputDecoration(labelText: l10n.cashNoteLabel),
          ),
          const SizedBox(height: AppSpacing.md),
          FilledButton(onPressed: _send, child: Text(l10n.cashProblemSend)),
        ],
      ),
    );
  }
}
