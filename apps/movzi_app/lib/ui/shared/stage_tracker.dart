import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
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
    required this.status,
    this.arabic = true,
    super.key,
  });

  final JobStatus status;
  final bool arabic;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final bool side = isSideState(status);
    final int reached = side ? -1 : stageOfStatus(status).index;
    final List<JobStage> stages = JobStage.values;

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
                  last: i == stages.length - 1,
                ),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          '${l10n.statusNow}: ${jobStatusLabel(l10n, status)}',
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
    required this.last,
  });

  final String label;
  final bool done;
  final bool current;
  final bool last;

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
                color: done ? AppColors.deepGreen : AppColors.divider,
              ),
            ),
            Container(
              width: 26,
              height: 26,
              decoration: BoxDecoration(
                color: current
                    ? AppColors.lime
                    : (done ? AppColors.deepGreen : AppColors.divider),
                shape: BoxShape.circle,
              ),
              child: done
                  ? const Icon(Icons.check_rounded, size: 16, color: Colors.white)
                  : null,
            ),
            Expanded(
              child: Container(
                height: 2,
                color: last ? Colors.transparent : AppColors.divider,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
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
