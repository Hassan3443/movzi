import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/formatting/money_format.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../data/api/api_exception.dart';
import '../../data/local/location_service.dart';
import '../../data/local/offline_queue.dart';
import '../../data/models/job.dart';
import '../../data/models/requests.dart';
import '../../data/state/jobs_controller.dart';
import '../../data/state/providers.dart';
import '../../data/state/sync_controller.dart';
import '../../l10n/app_localizations.dart';
import '../shared/async_state_view.dart';
import '../shared/job_status_labels.dart';
import '../shared/offline_banner.dart';
import '../shared/primary_action_button.dart';
import '../shared/section_card.dart';
import '../shared/status_timeline.dart';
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

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _startTracking());
    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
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
    await _sendPing();
    _pingTimer = Timer.periodic(const Duration(seconds: 30), (_) => _sendPing());
  }

  Future<void> _sendPing() async {
    final LocationService location = ref.read(locationServiceProvider);
    final LocationFix? fix = await location.current();
    if (fix == null || !mounted) {
      return;
    }
    final String key = 'ping-${widget.jobId}-${fix.at.microsecondsSinceEpoch}';
    try {
      await ref.read(jobRepositoryProvider).postLocation(
            widget.jobId,
            LocationPingBody(lat: fix.lat, lng: fix.lng, at: fix.at),
            idempotencyKey: key,
          );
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
    final Uri uri = Uri.parse('https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent(address)}');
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

  Future<void> _advance(Job job) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    if (job.status == JobStatus.atDropoff) {
      final bool? done = await Navigator.of(context).push<bool>(
        MaterialPageRoute<bool>(
          builder: (_) => PodScreen(jobId: job.id),
        ),
      );
      if (done == true) {
        ref.read(driverJobsProvider.notifier).refresh();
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
      final String? reason = ref.read(jobDetailProvider(job.id).notifier).lastError;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(reason ?? l10n.errConflict)),
      );
      return;
    }
    ref.read(driverJobsProvider.notifier).replace(updated);
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final AsyncValue<Job> jobAsync = ref.watch(jobDetailProvider(widget.jobId));

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.activeJobTitle),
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
          final JobStatus? next = job.status.nextDriverState;
          final bool finished = job.status == JobStatus.delivered ||
              job.status == JobStatus.completed;
          return ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.driverScreen,
              AppSpacing.xs,
              AppSpacing.driverScreen,
              AppSpacing.xxl,
            ),
            children: <Widget>[
              const OfflineBanner(),
              _BigStatus(status: job.status, waitingSince: _waitingSince(job)),
              const SizedBox(height: AppSpacing.md),
              if (finished)
                SectionCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(l10n.jobCompletedTitle, style: theme.textTheme.titleLarge),
                      const SizedBox(height: 4),
                      Text(l10n.jobCompletedBody, style: theme.textTheme.bodyMedium),
                      const SizedBox(height: AppSpacing.sm),
                      DetailRow(
                        label: l10n.driverPayoutLabel,
                        value: MoneyFormat.egp(job.driverPayout ?? 0, arabic: l10n.isArabic),
                        emphasized: true,
                      ),
                    ],
                  ),
                )
              else
                PrimaryActionButton(
                  label: _nextLabel(l10n, job.status),
                  icon: _nextIcon(job.status),
                  busy: _busy,
                  height: 76,
                  onPressed: (next == null && job.status != JobStatus.atDropoff) || _busy
                      ? null
                      : () => _advance(job),
                ),
              const SizedBox(height: AppSpacing.md),
              SectionCard(
                title: l10n.shipperLabel,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            job.receiverName ?? l10n.shipperLabel,
                            style: theme.textTheme.titleMedium,
                          ),
                        ),
                        IconButton.filled(
                          onPressed: () => _call(job.receiverPhone),
                          style: IconButton.styleFrom(
                            backgroundColor: AppColors.lime,
                            minimumSize: const Size(56, 56),
                          ),
                          icon: const Icon(Icons.call_rounded, color: AppColors.deepGreen),
                          tooltip: l10n.callShipper,
                        ),
                      ],
                    ),
                    if (job.receiverPhone != null)
                      Text(job.receiverPhone!, style: theme.textTheme.bodyMedium),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              SectionCard(
                title: l10n.navigationHint,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    _AddressRow(
                      icon: Icons.trip_origin_rounded,
                      color: AppColors.deepGreen,
                      label: l10n.pickupLabelShort,
                      address: job.pickupAddress ?? job.pickupZoneName ?? '',
                      onNavigate: () => _openMaps(job.pickupAddress ?? job.pickupZoneName),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    _AddressRow(
                      icon: Icons.place_rounded,
                      color: AppColors.danger,
                      label: l10n.dropoffLabelShort,
                      address: job.dropoffAddress ?? job.dropoffZoneName ?? '',
                      onNavigate: () => _openMaps(job.dropoffAddress ?? job.dropoffZoneName),
                    ),
                  ],
                ),
              ),
              if (job.notes != null && job.notes!.isNotEmpty) ...<Widget>[
                const SizedBox(height: AppSpacing.md),
                SectionCard(
                  title: l10n.notesLabel,
                  child: Text(job.notes!, style: theme.textTheme.bodyMedium),
                ),
              ],
              const SizedBox(height: AppSpacing.md),
              SectionCard(
                title: l10n.summaryTitle,
                trailing: Text(
                  MoneyFormat.egp(job.driverPayout ?? 0, arabic: l10n.isArabic),
                  style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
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
                      value: MoneyFormat.egp(job.commission ?? 0, arabic: l10n.isArabic),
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
            ],
          );
        },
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

class _BigStatus extends StatelessWidget {
  const _BigStatus({required this.status, this.waitingSince});

  final JobStatus status;
  final DateTime? waitingSince;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final bool waiting = status == JobStatus.atPickup && waitingSince != null;
    final Duration waited = waiting
        ? DateTime.now().toUtc().difference(waitingSince!)
        : Duration.zero;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.deepGreen,
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 52,
                height: 52,
                decoration: const BoxDecoration(
                  color: AppColors.lime,
                  shape: BoxShape.circle,
                ),
                child: Icon(jobStatusIcon(status), color: AppColors.deepGreen, size: 28),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Text(
                  jobStatusLabel(l10n, status),
                  style: theme.textTheme.headlineSmall?.copyWith(color: AppColors.onDark),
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
              style: theme.textTheme.titleMedium?.copyWith(color: AppColors.lime),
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
        Icon(icon, color: color, size: 20),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(label, style: theme.textTheme.labelSmall),
              Text(
                address.isEmpty ? '—' : address,
                style: theme.textTheme.bodyLarge,
              ),
            ],
          ),
        ),
        IconButton(
          onPressed: onNavigate,
          icon: const Icon(Icons.map_rounded),
          iconSize: 26,
          tooltip: AppLocalizations.of(context).navigationHint,
        ),
      ],
    );
  }
}
