import 'package:movzi_app/core/material.dart';

import '../../core/theme/tokens.dart';
import '../../data/models/job.dart';
import '../../l10n/app_localizations.dart';
import 'job_status_labels.dart';

/// The four stages a customer or a receiver cares about, and the mapping from the eleven
/// API states into them. Written once here, the way the web keeps it in one table, so the
/// two surfaces cannot disagree about which stage a state belongs to.
///
/// Cancellation, expiry and a dispute are not stages: they are a banner over the tracker.
enum JobStage { requested, comingToPickup, onTheWay, delivered }

JobStage stageOfStatus(JobStatus status) {
  switch (status) {
    case JobStatus.draft:
    case JobStatus.quoted:
    case JobStatus.requested:
      return JobStage.requested;
    case JobStatus.assigned:
    case JobStatus.enRoutePickup:
    case JobStatus.atPickup:
      return JobStage.comingToPickup;
    case JobStatus.loaded:
    case JobStatus.inTransit:
    case JobStatus.atDropoff:
      return JobStage.onTheWay;
    case JobStatus.delivered:
    case JobStatus.completed:
      return JobStage.delivered;
    case JobStatus.cancelled:
    case JobStatus.expired:
    case JobStatus.disputed:
      // Side states happen at any point; the tracker keeps the furthest stage it was given
      // by the caller and the banner says what happened.
      return JobStage.requested;
  }
}

bool isSideState(JobStatus status) =>
    status == JobStatus.cancelled || status == JobStatus.expired || status == JobStatus.disputed;

String jobStageLabel(AppLocalizations l10n, JobStage stage) {
  switch (stage) {
    case JobStage.requested:
      return l10n.stageRequested;
    case JobStage.comingToPickup:
      return l10n.stageComingToPickup;
    case JobStage.onTheWay:
      return l10n.stageOnTheWay;
    case JobStage.delivered:
      return l10n.stageDelivered;
  }
}

/// Four stages in a row with the exact state underneath. This is the customer's and the
/// receiver's view; the driver keeps the detailed timeline, because the difference between
/// at_pickup and loaded is their work.
class JobStageTracker extends StatelessWidget {
  const JobStageTracker({
    this.asDriver = false,
    required this.status,
    this.arabic = true,
    super.key,
  });

  final JobStatus status;
  final bool arabic;

  /// The driver reading his own job: the assigned state is his, not a notice
  /// about him.
  final bool asDriver;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final bool side = isSideState(status);
    final JobStage stage = stageOfStatus(status);
    // A delivered trip has passed every stage, including the last one: leaving the last
    // dot in the "current" ink reads as still in progress on a finished trip.
    // The dot and the chip must say the same thing. at_dropoff is the delivery
    // stage in progress - the van is at the door, the code has not been given -
    // so the last dot is current there, not the middle one.
    // at_dropoff used to jump the customer's tracker to the last dot, so a van
    // standing at the door read "تم التسليم" to the customer while the driver's
    // timeline still had the delivery ahead of them: the same move, two stages,
    // one screen each. Arrival is not delivery, so the last dot stays pending
    // until the job is actually delivered, and the exact state under the dots
    // says "وصل لمكان التسليم" in the meantime.
    final int reached = side
        ? -1
        : (stage == JobStage.delivered
            ? JobStage.values.length
            : stage.index);
    const List<JobStage> stages = JobStage.values;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (side) ...<Widget>[
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.sm,
              vertical: AppSpacing.xs,
            ),
            decoration: BoxDecoration(
              color: AppColors.danger.withAlpha(24),
              borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
            ),
            child: Text(
              status == JobStatus.disputed ? l10n.stageDisputed : l10n.stageCancelled,
              style: theme.textTheme.bodySmall?.copyWith(
                color: AppColors.danger,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
        Row(
          children: <Widget>[
            for (int i = 0; i < stages.length; i++)
              Expanded(
                child: _StagePip(
                  label: jobStageLabel(l10n, stages[i]),
                  done: reached >= 0 && i < reached,
                  current: reached >= 0 && i == reached,
                  first: i == 0,
                  last: i == stages.length - 1,
                  // A connector belongs to the pair of stages it joins, so it is inked
                  // only when both ends are reached. Drawn per pip it used to leave a
                  // green stub hanging off the first and last dot.
                  filledBefore: reached >= i,
                  filledAfter: reached >= i + 1,
                ),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          '${l10n.statusNow}: ${jobStatusLabel(l10n, status, asDriver: asDriver)}',
          style: theme.textTheme.bodySmall?.copyWith(color: AppColors.inkMuted),
        ),
      ],
    );
  }
}

class _StagePip extends StatelessWidget {
  const _StagePip({
    required this.label,
    required this.done,
    required this.current,
    required this.first,
    required this.last,
    required this.filledBefore,
    required this.filledAfter,
  });

  final String label;
  final bool done;
  final bool current;
  final bool first;
  final bool last;
  final bool filledBefore;
  final bool filledAfter;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final bool filled = done || current;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Container(
                height: 2,
                color: first
                    ? Colors.transparent
                    : (filledBefore ? AppColors.deepGreen : AppColors.divider),
              ),
            ),
            Container(
              width: 26,
              height: 26,
              decoration: BoxDecoration(
                // Current is the same green as done, ringed, so the tracker reads
                // as one family with one place you are standing in.
                color: current
                    ? AppColors.greenMid
                    : (done ? AppColors.deepGreen : AppColors.divider),
                shape: BoxShape.circle,
                border: current
                    ? Border.all(color: AppColors.deepGreen, width: 2)
                    : null,
              ),
              child: done ? const Icon(Icons.check_rounded, size: 16, color: Colors.white) : null,
            ),
            Expanded(
              child: Container(
                height: 2,
                color: last
                    ? Colors.transparent
                    : (filledAfter ? AppColors.deepGreen : AppColors.divider),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          label,
          textAlign: TextAlign.center,
          style: theme.textTheme.labelSmall?.copyWith(
            color: filled ? AppColors.ink : AppColors.inkMuted,
            fontWeight: filled ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ],
    );
  }
}
