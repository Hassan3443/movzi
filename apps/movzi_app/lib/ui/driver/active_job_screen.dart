import '../shared/job_card.dart';
import 'dart:async';

import 'package:movzi_app/core/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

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
import '../shared/primary_action_button.dart';
import '../shared/bidi.dart';
import '../shared/zone_label.dart';
import '../shared/section_card.dart';
import '../shared/status_timeline.dart';
import '../shared/tracking_map.dart';
import 'pod_screen.dart';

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
    final Uri uri = Uri.parse(
        'https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent(address)}');
    await launchUrl(uri, mode: LaunchMode.externalApplication);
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
    final Uri uri = (lat != null && lng != null)
        ? Uri.parse('https://www.google.com/maps/dir/?api=1&destination=$lat,$lng')
        : Uri.parse('https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent(address ?? '')}');
    await launchUrl(uri, mode: LaunchMode.externalApplication);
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
    ref.listen(syncProvider, (previous, next) {
      if (previous?.syncing == true && !next.syncing && next.lastOutcome != null) {
        ref.read(jobDetailProvider(widget.jobId).notifier).refresh();
      }
    });
    ref.watch(syncProvider);
    final queuedCondition = ref
        .read(offlineQueueProvider)
        .pending
        .any((op) => op.kind == QueuedOpKind.condition && op.jobId == widget.jobId);
    final AsyncValue<Job> jobAsync = ref.watch(jobDetailProvider(widget.jobId));

    return Scaffold(
      appBar: AppBar(
        title: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Text(l10n.activeJobTitle),
              const SizedBox(width: AppSpacing.sm),
              MoveRef(id: widget.jobId)
            ])),
        actions: <Widget>[
          IconButton(
            onPressed: () => ref.read(jobDetailProvider(widget.jobId).notifier).refresh(),
            icon: const Icon(Icons.refresh_rounded),
            tooltip: l10n.retry,
          ),
        ],
      ),
      body: AsyncStateView<Job>(
        value: jobAsync,
        onRetry: () => ref.read(jobDetailProvider(widget.jobId).notifier).refresh(),
        builder: (BuildContext context, Job job) {
          final bool finished =
              job.status == JobStatus.delivered || job.status == JobStatus.completed;
          final track = ref.watch(jobTrackProvider(widget.jobId));
          final points = track.valueOrNull ?? const <JobLocation>[];
          final AsyncValue<List<Zone>> zones = ref.watch(zonesProvider);
          final LatLng? myPosition = _lastFix == null ? null : LatLng(_lastFix!.lat, _lastFix!.lng);
          // At the door, the number that matters is the cash in the driver's
          // hand, not the payout at the end of the week. Page 13 puts it above
          // everything else from the dropoff on, and leaves the net where it
          // belongs, in the money card further down.
          final bool dropoffLeads = job.status == JobStatus.atDropoff ||
              job.status == JobStatus.delivered ||
              job.status == JobStatus.completed;
          // Queued on this phone, per job, not just "something is pending": a POD
          // waiting to send says nothing about these photos. Watching the sync
          // state makes the line clear itself the moment the queue drains.
          final bool conditionOnDevice = ref.watch(syncProvider).hasPending &&
              ref.read(offlineQueueProvider).pending.any((QueuedOp op) =>
                  op.jobId == widget.jobId && op.kind == QueuedOpKind.condition);
          final bool collecting = job.status == JobStatus.atDropoff ||
              job.status == JobStatus.delivered ||
              job.status == JobStatus.completed;
          final List<Widget> blocks = <Widget>[
              const OfflineBanner(),
              _BigStatus(status: job.status, waitingSince: _waitingSince(job)),
              if (job.dispute != null) ...<Widget>[
                const SizedBox(height: AppSpacing.sm),
                _DisputeNotice(dispute: job.dispute!),
              ],
              // A job cancelled after pickup is not a job that quietly vanished:
              // the driver has already driven it, and his compensation is the
              // number he is owed. Saying it here is the difference between a
              // cancellation and a glitch.
              // The number here is the server's compensation for this cancellation, not
              // the move's payout: a free cancellation carries no amount, and a paid one
              // carries what the shipper owes him, which is what he is waiting for
              // (audit page 8).
              if (job.status == JobStatus.cancelled &&
                  job.cancellation != null &&
                  job.cancellation!.compensation > 0) ...<Widget>[
                const SizedBox(height: AppSpacing.sm),
                _CancelledNotice(
                  amount: job.cancellation!.compensation,
                  pickupAddress: job.pickupAddress,
                ),
              ],
              if (collecting) ...<Widget>[
                if (job.status != JobStatus.cancelled) ...<Widget>[
                  const SizedBox(height: AppSpacing.sm),
                  _CollectCard(job: job),
                ],
              ],
              const SizedBox(height: AppSpacing.md),
              if (!queuedCondition &&
                  !job.hasCondition &&
                  (job.status == JobStatus.atPickup ||
                      job.status == JobStatus.loaded ||
                      job.status == JobStatus.inTransit ||
                      job.status == JobStatus.atDropoff)) ...<Widget>[
                const SizedBox(height: AppSpacing.md),
                SectionCard(
                  title: l10n.conditionTitle,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Text(
                          job.status == JobStatus.atPickup
                              ? l10n.conditionBody
                              : l10n.conditionRecovery,
                          style: theme.textTheme.bodyMedium),
                      // Two different facts, said as two different sentences: the
                      // photos are on this phone and nothing has reached the office
                      // yet, or they are uploaded. A single "saved" for both is how a
                      // driver ends up believing the office has the damage on file.
                      if (conditionOnDevice || _conditionUploaded) ...<Widget>[
                        const SizedBox(height: AppSpacing.xs),
                        Row(children: <Widget>[
                          Icon(
                              conditionOnDevice
                                  ? Icons.cloud_off_rounded
                                  : Icons.cloud_done_rounded,
                              size: AppSpacing.iconSm,
                              color: conditionOnDevice
                                  ? AppColors.inkMuted
                                  : AppColors.deepGreen),
                          const SizedBox(width: AppSpacing.xxs),
                          Expanded(
                            child: Text(
                              conditionOnDevice ? l10n.conditionQueued : l10n.photoUploaded,
                              style: theme.textTheme.bodySmall?.copyWith(
                                  color: conditionOnDevice
                                      ? AppColors.inkMuted
                                      : AppColors.deepGreen,
                                  fontWeight: conditionOnDevice
                                      ? FontWeight.w400
                                      : FontWeight.w700),
                            ),
                          ),
                        ]),
                      ],
                      const SizedBox(height: AppSpacing.sm),
                      if (_conditionPhotos.isNotEmpty)
                        Wrap(spacing: AppSpacing.xs, runSpacing: AppSpacing.xs, children: [
                          for (final photo in _conditionPhotos)
                            PhotoTile(
                                path: photo,
                                onRemove: _conditionBusy
                                    ? null
                                    : () => setState(() => _conditionPhotos.remove(photo)))
                        ]),
                      Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: <Widget>[
                          // «٠ من ٤» read as "four wanted". The rule is two
                          // enough, four at most, and it says so in words.
                          Text(
                            l10n.conditionPhotoRule('${_conditionPhotos.length}'),
                            style: theme.textTheme.titleSmall,
                          ),
                          Wrap(
                            spacing: AppSpacing.xs,
                            children: <Widget>[
                              TextButton.icon(
                                onPressed: _conditionBusy ? null : _addConditionPhoto,
                                icon: const Icon(Icons.photo_camera_rounded),
                                label: Text(l10n.conditionAddPhoto),
                              ),
                              TextButton.icon(
                                onPressed:
                                    _conditionBusy ? null : _addConditionPhotoFromGallery,
                                icon: const Icon(Icons.photo_library_outlined),
                                label: Text(l10n.podPhotoFromGallery),
                              ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      PrimaryActionButton(
                        label: l10n.conditionSave,
                        busy: _conditionBusy,
                        onPressed: _conditionPhotos.length < AppLimits.minConditionPhotos ||
                                _conditionBusy
                            ? null
                            : _saveCondition,
                      ),
                    ],
                  ),
                ),
              ],
              if (finished)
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
              // A cancellation that caught the driver with the goods: the screen
              // stops being about delivery and becomes about getting them back.
              // The money is its own line, because what he is owed and what he
              // still has to collect are two different facts.
              if (job.status == JobStatus.cancelled) ...<Widget>[
                const SizedBox(height: AppSpacing.md),
                SectionCard(
                  title: l10n.returnTitle,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Text(l10n.returnBody, style: theme.textTheme.bodyMedium),
                      const SizedBox(height: AppSpacing.sm),
                      _AddressRow(
                        icon: Icons.keyboard_return_rounded,
                        color: AppColors.deepGreen,
                        label: l10n.returnAddressLabel,
                        address: job.pickupAddress ?? '',
                        onNavigate: () => _openRoute(job.pickupLat, job.pickupLng, job.pickupAddress),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      OutlinedButton.icon(
                        onPressed: () => _openRoute(job.pickupLat, job.pickupLng, job.pickupAddress),
                        icon: const Icon(Icons.navigation_rounded, size: AppSpacing.iconMd),
                        label: Text(l10n.openReturnRoute),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      PrimaryActionButton(
                        // A return the server already has stays recorded across a
                        // rebuild: the button said "record" again after a refresh, which
                        // reads as "it did not go through".
                        label: _returnRecorded || job.cancellation?.returnedAt != null
                            ? l10n.returnRecorded
                            : l10n.recordReturn,
                        icon: Icons.check_rounded,
                        busy: _busy,
                        height: AppSpacing.driverTouch,
                        onPressed: _returnRecorded || job.cancellation?.returnedAt != null
                            ? null
                            : () => _recordReturn(job),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      DetailRow(
                        label: l10n.compensationLabel,
                        value: (job.driverPayout ?? 0) > 0
                            ? MoneyFormat.egp(job.driverPayout!, arabic: l10n.isArabic)
                            : l10n.payUnknown,
                        emphasized: true,
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.md),
              // The delivery run is over on a cancelled move: the only address
              // that matters is the one in the return card above.
              if (job.status != JobStatus.cancelled)
              SectionCard(
                title: l10n.navigationHint,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    // The address the driver is driving to leads. At the dropoff
                    // the pickup address is history, and leading with it made a
                    // driver read the wrong end of the trip first.
                    if (dropoffLeads) ...<Widget>[
                      _AddressRow(
                        icon: Icons.place_rounded,
                        color: AppColors.danger,
                        label: l10n.dropoffLabelShort,
                        address: job.dropoffAddress ??
                            job.dropoffLabel(l10n.isArabic, job.dropoffZoneName ?? ''),
                        onNavigate: () => _openMaps(job.dropoffAddress ?? job.dropoffZoneName),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      _AddressRow(
                        icon: Icons.trip_origin_rounded,
                        color: AppColors.deepGreen,
                        label: l10n.pickupLabelShort,
                        address: job.pickupAddress ??
                            job.pickupLabel(l10n.isArabic, job.pickupZoneName ?? ''),
                        onNavigate: () => _openMaps(job.pickupAddress ?? job.pickupZoneName),
                      ),
                    ] else ...<Widget>[
                    _AddressRow(
                      icon: Icons.trip_origin_rounded,
                      color: AppColors.deepGreen,
                      label: l10n.pickupLabelShort,
                      address: job.pickupAddress ??
                          job.pickupLabel(l10n.isArabic, job.pickupZoneName ?? ''),
                      onNavigate: () => _openMaps(job.pickupAddress ?? job.pickupZoneName),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    _AddressRow(
                      icon: Icons.place_rounded,
                      color: AppColors.danger,
                      label: l10n.dropoffLabelShort,
                      address: job.dropoffAddress ??
                          job.dropoffLabel(l10n.isArabic, job.dropoffZoneName ?? ''),
                      onNavigate: () => _openMaps(job.dropoffAddress ?? job.dropoffZoneName),
                    ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              SectionCard(
                // The card carries a number and a call button as well as the name, so
                // its title names the person, not one field. On a return it is the
                // sender: telling a driver to take the load back to one address and
                // call the receiver of a delivery that will not happen about it was
                // two different people in one screen.
                title: job.status == JobStatus.cancelled ? l10n.senderTitle : l10n.receiverTitle,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Flexible(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                job.status == JobStatus.cancelled
                                    ? (job.shipperName ?? l10n.shipperLabel)
                                    : (job.receiverName ?? l10n.shipperLabel),
                                style: theme.textTheme.titleMedium,
                              ),
                              if (job.status == JobStatus.cancelled
                                  ? job.shipperPhone != null
                                  : job.receiverPhone != null)
                                Text(
                                    isolateLtr(job.status == JobStatus.cancelled
                                        ? job.shipperPhone!
                                        : job.receiverPhone!),
                                    style: theme.textTheme.bodyMedium),
                            ],
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        IconButton.filled(
                          onPressed: (job.status == JobStatus.cancelled
                                  ? job.shipperPhone?.trim().isNotEmpty == true
                                  : job.receiverPhone?.trim().isNotEmpty == true)
                              ? () => _call(job.status == JobStatus.cancelled
                                  ? job.shipperPhone
                                  : job.receiverPhone)
                              : null,
                          style: IconButton.styleFrom(
                            backgroundColor: AppColors.deepGreen,
                            minimumSize: const Size.square(AppSpacing.driverTouch),
                          ),
                          icon: const Icon(Icons.call_rounded, color: AppColors.onDark),
                          tooltip: l10n.callReceiver,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              SectionCard(
                title: l10n.viewTracking,
                // Same widget, same track provider, same zone table as the
                // shipper's tracking screen: one map and one source of truth.
                child: Column(children: [
                  TrackingMap(
                      track: points,
                      pickup: job.pickupPoint(zones.valueOrNull),
                      dropoff: job.dropoffPoint(zones.valueOrNull),
                      driverPosition: myPosition,
                      semanticLabel: (job.pickupAddress?.trim().isNotEmpty ?? false) &&
                              (job.dropoffAddress?.trim().isNotEmpty ?? false)
                          ? l10n.mapRouteDescription(
                              job.pickupAddress!.trim(), job.dropoffAddress!.trim())
                          : null),
                  const SizedBox(height: AppSpacing.sm),
                  // The position also goes out on its own every 30 seconds. This button
                  // is for the browser, which only grants location from a tap, and for a
                  // driver who wants the shipper to see where they are right now.
                  OutlinedButton.icon(
                    onPressed: _pinging
                        ? null
                        : () async {
                            setState(() => _pinging = true);
                            final bool sent = await _sendPing();
                            if (!mounted) {
                              return;
                            }
                            setState(() => _pinging = false);
                            if (!sent) {
                              _notify(l10n.errLocationDenied);
                            }
                          },
                    icon: const Icon(Icons.my_location_rounded, size: AppSpacing.iconSm),
                    label: Text(l10n.sendLocationNow),
                  ),
                  Text(l10n.routeHint, style: theme.textTheme.bodySmall),
                  if (track.hasError)
                    TextButton.icon(
                        onPressed: () => ref.invalidate(jobTrackProvider(widget.jobId)),
                        icon: const Icon(Icons.refresh_rounded),
                        label: Text(l10n.trackFailed)),
                ]),
              ),
              const _JobSplit(),
              if (job.notes != null && job.notes!.isNotEmpty) ...<Widget>[
                const SizedBox(height: AppSpacing.md),
                SectionCard(
                  title: l10n.notesLabel,
                  child: Text(job.notes!, style: theme.textTheme.bodyMedium),
                ),
              ],
              const SizedBox(height: AppSpacing.md),
              SectionCard(
                title: l10n.driverPayoutLabel,
                trailing: Text(
                  job.driverPayout == null
                      ? l10n.payUnknown
                      : MoneyFormat.egp(job.driverPayout!, arabic: l10n.isArabic),
                  style: theme.textTheme.titleMedium,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    DetailRow(
                      label: l10n.totalLabel,
                      value: MoneyFormat.egp(job.total, arabic: l10n.isArabic),
                    ),
                    DetailRow(
                      label: l10n.commissionLabel,
                      // The commission comes off the fare, so it is shown as a
                      // deduction: two positive numbers in one column made the
                      // driver do the subtraction to see whether they added up.
                      value: job.commission == null
                          ? '—'
                          : MoneyFormat.signedEgp(-job.commission!, arabic: l10n.isArabic),
                    ),
                    DetailRow(
                      label: l10n.paymentMethod,
                      value: job.isCashOnDelivery ? l10n.payCash : l10n.payOnline,
                    ),
                    if (job.distanceKm != null)
                      DetailRow(
                        label: l10n.distanceLabel,
                        value: MoneyFormat.distanceKm(job.distanceKm!, arabic: l10n.isArabic),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              SectionCard(
                title: l10n.statusTimeline,
                child: JobStatusTimeline(
                  status: job.status,
                  events: job.events,
                  arabic: l10n.isArabic,
                  dense: true,
                ),
              ),
          ];
          const EdgeInsets pad = EdgeInsets.fromLTRB(
            AppSpacing.driverScreen,
            AppSpacing.xs,
            AppSpacing.driverScreen,
            AppSpacing.xxl,
          );
          // Phone: one column, as before. Wide: the job itself - where it stands,
          // the map, the action - takes the window, and the facts that inform it
          // (who receives it, the note, the payout, the timeline) sit beside it.
          if (MediaQuery.sizeOf(context).width < AppBreakpoints.wide) {
            return ListView(
              padding: pad,
              children: blocks.where((Widget w) => w is! _JobSplit).toList(),
            );
          }
          final int split = blocks.indexWhere((Widget w) => w is _JobSplit);
          return WidePage(
            padding: EdgeInsets.zero,
            child: TwoPanePage(
              list: ListView(
                padding: const EdgeInsets.fromLTRB(
                    AppSpacing.driverScreen, AppSpacing.xs, 0, AppSpacing.xxl),
                children: split < 0 ? const <Widget>[] : blocks.sublist(split + 1),
              ),
              detail: ListView(
                padding: const EdgeInsets.fromLTRB(0, AppSpacing.xs, AppSpacing.md, AppSpacing.xxl),
                children: split < 0 ? blocks : blocks.sublist(0, split),
              ),
            ),
          );
        },
      ),
      bottomNavigationBar: _actionBar(context, jobAsync.valueOrNull, queuedCondition),
    );
  }

  /// The screen's one primary action, pinned at the foot of the window the way
  /// POD pins its own: the driver should not scroll past the map to find the
  /// button that moves the job on.
  Widget? _actionBar(BuildContext context, Job? job, bool queuedCondition) {
    if (job == null) {
      return null;
    }
    final bool finished =
        job.status == JobStatus.delivered || job.status == JobStatus.completed;
    // A disputed job is out of the driver's hands: MOVZI ops decides what
    // happens next, so the button that moves it on is gone, not just disabled.
    if (finished || job.status == JobStatus.disputed || job.status == JobStatus.cancelled) {
      return null;
    }
    // The dropoff action used to be hidden when no pickup condition photos had
    // been captured, which left a driver standing at the receiver's door with no
    // button at all - the one action on this screen was bound to an event two
    // stages back. Arrival is enough to start the proof of delivery; the proof
    // screen takes the photos it needs.
    final AppLocalizations l10n = AppLocalizations.of(context);
    final JobStatus? next = job.status.nextDriverState;
    // The action belongs to the pane the job itself is in, so the bar pins to
    // that pane's edge instead of floating over the window.
    return WideActionBar(
      alignment: AlignmentDirectional.centerEnd,
      child: PrimaryActionButton(
        label: _nextLabel(l10n, job.status),
        icon: _nextIcon(job.status),
        busy: _busy,
        height: AppSpacing.actionTall,
        onPressed: (next == null && job.status != JobStatus.atDropoff) || _busy
            ? null
            : () => _advance(job),
      ),
    );
  }

  /// How long the driver has been standing at the pickup, once they marked
  /// arrival. Used for the waiting charge the customer pays for.
  DateTime? _waitingSince(Job job) {
    for (final JobEvent event in job.events) {
      if (event.status == JobStatus.atPickup) {
        return event.at;
      }
    }
    return null;
  }
}

/// Marks where the wide job screen splits into its two panes. Renders nothing.
/// The job is under dispute. The driver reads the shipper's own sentence, so he
/// knows what he is being asked about, and is told plainly that he has nothing
/// to do until MOVZI ops decides.
class _DisputeNotice extends StatelessWidget {
  const _DisputeNotice({required this.dispute});

  final JobDispute dispute;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.dangerTint,
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Icon(Icons.report_problem_rounded, color: AppColors.danger, size: 20),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  dispute.isOpen ? l10n.disputeBanner : l10n.disputeResolvedLabel,
                  style: theme.textTheme.titleMedium?.copyWith(color: AppColors.danger),
                ),
              ),
            ],
          ),
          if (dispute.reason.trim().isNotEmpty) ...<Widget>[
            const SizedBox(height: AppSpacing.xs),
            Text(dispute.reason.trim(),
                style: theme.textTheme.bodyMedium, textDirection: TextDirection.rtl),
          ],
          const SizedBox(height: AppSpacing.xs),
          Text(
            dispute.isOpen ? l10n.disputeUnderReview : (dispute.note ?? ''),
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

/// The move was cancelled after the driver loaded it. He is owed his share of
/// the trip, and this is where he reads that the money is his and where it went.
class _CancelledNotice extends StatelessWidget {
  const _CancelledNotice({required this.amount, this.pickupAddress});

  final int amount;
  final String? pickupAddress;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final String money = MoneyFormat.egp(amount, arabic: l10n.isArabic);
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.dangerTint,
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Icon(Icons.cancel_rounded, color: AppColors.danger, size: 20),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  l10n.driverCancelledTitle,
                  style: theme.textTheme.titleMedium?.copyWith(color: AppColors.danger),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(l10n.driverCancelledBody(money), style: theme.textTheme.bodyMedium),
          const SizedBox(height: AppSpacing.xs),
          // He is standing next to a loaded van with nowhere to go, so the card
          // answers the only question he has: the load goes back where it came
          // from, and the fee he was just paid covers that drive.
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Icon(Icons.undo_rounded, size: 18, color: AppColors.deepGreen),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  (pickupAddress ?? '').trim().isEmpty
                      ? l10n.driverCancelledReturnNoAddress
                      : l10n.driverCancelledReturnAt(pickupAddress!.trim()),
                  style: theme.textTheme.bodyMedium,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// The amount to take at the door, or the fact that there is nothing to take.
///
/// Cash on delivery: the customer's total is what the driver collects, and it is
/// the largest thing on the screen while they are at the dropoff. Prepaid: the
/// card says so plainly, so a driver does not stand at a door asking for money
/// the customer already paid.
class _CollectCard extends StatelessWidget {
  const _CollectCard({required this.job});

  final Job job;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final bool cash = job.isCashOnDelivery;
    // Past tense once the trip is done: a driver looking back at a finished job
    // should not be told he still has money to take off a customer.
    final bool collected =
        job.status == JobStatus.delivered || job.status == JobStatus.completed;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: cash ? AppColors.limeTint : AppColors.surface,
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        border: Border.all(color: cash ? AppColors.deepGreen : AppColors.divider),
      ),
      child: Row(
        children: <Widget>[
          Icon(
            cash ? Icons.payments_rounded : Icons.verified_rounded,
            size: AppSpacing.iconHero,
            color: cash ? AppColors.deepGreen : AppColors.success,
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  cash
                      ? (collected ? l10n.collectCashCollected : l10n.collectCashTitle)
                      : l10n.collectPrepaidTitle,
                  style: theme.textTheme.bodyMedium?.copyWith(color: AppColors.inkMuted),
                ),
                if (cash)
                  Text(
                    MoneyFormat.egp(job.total, arabic: l10n.isArabic),
                    style: theme.textTheme.displaySmall?.copyWith(color: AppColors.deepGreen),
                  )
                else
                  Text(l10n.collectPrepaidBody, style: theme.textTheme.titleMedium),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _JobSplit extends StatelessWidget {
  const _JobSplit();

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

class _BigStatus extends StatelessWidget {
  const _BigStatus({required this.status, this.waitingSince});

  final JobStatus status;
  final DateTime? waitingSince;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final bool waiting = status == JobStatus.atPickup && waitingSince != null;
    final Duration waited =
        waiting ? DateTime.now().toUtc().difference(waitingSince!) : Duration.zero;

    // The banner states where the job stands; the filled deep-green block below it is
    // the one thing to press. Two solid slabs of the same weight made the screen read
    // flat, so the banner is a tinted surface with the state in ink.
    // The banner advances with the job: the label rises into place instead of
    // appearing, so a driver who is watching the screen sees that the state moved
    // rather than wondering whether it changed at all (audit pages 4-6). Reduced
    // motion makes it instant.
    final Duration change =
        MediaQuery.disableAnimationsOf(context) ? Duration.zero : AppMotion.change;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.greenTint,
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: AppSpacing.statusBadge,
                height: AppSpacing.statusBadge,
                decoration: const BoxDecoration(
                  color: AppColors.deepGreen,
                  shape: BoxShape.circle,
                ),
                child: Icon(jobStatusIcon(status),
                    color: AppColors.onDark, size: AppSpacing.iconLg),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: AnimatedSwitcher(
                  duration: change,
                  switchInCurve: AppMotion.curve,
                  switchOutCurve: AppMotion.curve,
                  transitionBuilder: (Widget child, Animation<double> animation) =>
                      FadeTransition(
                    opacity: animation,
                    child: SlideTransition(
                      position: Tween<Offset>(
                        begin: const Offset(0, 0.18),
                        end: Offset.zero,
                      ).animate(animation),
                      child: child,
                    ),
                  ),
                  layoutBuilder: (Widget? current, List<Widget> previous) => Stack(
                    alignment: AlignmentDirectional.centerStart,
                    children: <Widget>[
                      ...previous,
                      if (current != null) current,
                    ],
                  ),
                  child: Text(
                    jobStatusLabel(l10n, status, asDriver: true),
                    key: ValueKey<JobStatus>(status),
                    style: theme.textTheme.headlineSmall?.copyWith(color: AppColors.ink),
                  ),
                ),
              ),
            ],
          ),
          if (waiting) ...<Widget>[
            const SizedBox(height: AppSpacing.sm),
            Text(
              l10n.waitingTimer(
                '${waited.inMinutes.toString().padLeft(2, '0')}:'
                '${(waited.inSeconds % 60).toString().padLeft(2, '0')}',
              ),
              style: theme.textTheme.titleMedium?.copyWith(color: AppColors.deepGreen),
            ),
          ],
        ],
      ),
    );
  }
}

class _AddressRow extends StatelessWidget {
  const _AddressRow({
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
    final ThemeData theme = Theme.of(context);
    return Row(
      children: <Widget>[
        Icon(icon, color: color, size: AppSpacing.iconMd),
        const SizedBox(width: AppSpacing.sm),
        Flexible(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(label, style: theme.textTheme.labelSmall),
              Text(
                address.isEmpty ? '—' : isolateValue(address),
                style: theme.textTheme.bodyLarge,
              ),
            ],
          ),
        ),
        const SizedBox(width: AppSpacing.xs),
        // The control sits against the address it opens, and says what it does:
        // a bare glyph at the far edge of a wide card reads as nothing.
        TextButton.icon(
          onPressed: onNavigate,
          icon: const Icon(Icons.map_rounded, size: AppSpacing.iconSm),
          label: Text(AppLocalizations.of(context).mapButton),
        ),
      ],
    );
  }
}
