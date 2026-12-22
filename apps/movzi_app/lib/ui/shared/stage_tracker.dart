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
      // Loaded is the end of the pickup, not the start of the road. It used to
      // sit in onTheWay, so the driver's own screen showed "في الطريق" as the
      // current stage while the heading said «تم التحميل» and the button still
      // offered «أنا على الطريق»: the tracker claimed a transition the driver
      // had not made (Hassan, section 15).
      return JobStage.comingToPickup;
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

/// The label a stage wears in the horizontal strip. Four equal columns only
/// work while each label fits its own column, so the strip uses a short form and
/// the full sentence is what the stacked list shows on a narrow screen.
String jobStageShortLabel(AppLocalizations l10n, JobStage stage) {
  switch (stage) {
    case JobStage.requested:
      return l10n.stageRequestedShort;
    case JobStage.comingToPickup:
      return l10n.stageComingToPickupShort;
    case JobStage.onTheWay:
      return l10n.stageOnTheWayShort;
    case JobStage.delivered:
      return l10n.stageDeliveredShort;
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
    this.reachedStage,
    super.key,
  });

  final JobStatus status;
  final bool arabic;

  /// Where the move had got to when a side state (cancelled, expired, disputed)
  /// took it off the ladder. Without it a delivered-then-disputed move showed
  /// four empty dots, as if it had never left the request.
  final JobStage? reachedStage;

  /// The driver reading his own job: the assigned state is his, not a notice
  /// about him.
  final bool asDriver;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final bool side = isSideState(status);
    final JobStage stage = stageOfStatus(status);
    String stageText(JobStage item, {bool short = false}) {
      if (item == JobStage.comingToPickup &&
          (status == JobStatus.loaded || status == JobStatus.atPickup)) {
        return jobStatusLabel(l10n, status, asDriver: asDriver);
      }
      return short ? jobStageShortLabel(l10n, item) : jobStageLabel(l10n, item);
    }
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
    final JobStage? furthest = side ? reachedStage : stage;
    // Reaching the delivery stage is the driver's report, not the customer's
    // confirmation: the last dot stays current until the move is completed, so a
    // customer with a confirm button under the tracker is never shown a finished
    // trip. The driver's own screen is the exception - the delivery was his step.
    final bool awaitingCustomer =
        !asDriver && status != JobStatus.completed;
    final int reached = furthest == null
        ? -1
        : (furthest == JobStage.delivered
            ? (awaitingCustomer
                ? JobStage.values.length - 1
                : JobStage.values.length)
            : furthest.index);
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
        LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            // Four equal columns only hold while each one is wide enough for its
            // label. On a 320-wide phone the labels are wider than their columns,
            // so «السواق في طريقه للتحميل» runs into «في الطريق» and the first
            // label slides under its own dot. Below that width the strip becomes
            // a list: one stage per row, dot at the start, label beside it.
            // The breakpoint is the screen, not the card: a 414 phone with a
            // 350-wide card still has room for four short columns, and it keeps
            // the strip horizontal the way a wider screen does.
            final double screenWidth = MediaQuery.sizeOf(context).width;
            final bool stacked = screenWidth <= 360;
            if (stacked) {
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  for (int i = 0; i < stages.length; i++)
                    _StageRow(
                      label: stageText(stages[i]),
                      done: reached >= 0 && i < reached,
                      current: reached >= 0 && i == reached,
                      last: i == stages.length - 1,
                      filledBefore: reached >= i,
                    ),
                ],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                for (int i = 0; i < stages.length; i++)
                  Expanded(
                    child: _StagePip(
                      label: stageText(stages[i], short: true),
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
            );
          },
        ),
        // The exact state under the dots only when it says more than the stage
        // the dots already name: «وصل لمكان التسليم» is worth a line, «في الطريق
        // للتسليم» under a lit «في الطريق» is the same sentence twice (Hassan,
        // section 7).
        if (jobStatusLabel(l10n, status, asDriver: asDriver) !=
            stageText(stage)) ...<Widget>[
          const SizedBox(height: AppSpacing.sm),
          Text(
            jobStatusLabel(l10n, status, asDriver: asDriver),
            style: theme.textTheme.bodySmall?.copyWith(color: AppColors.inkMuted),
          ),
        ],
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
          softWrap: true,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.labelSmall?.copyWith(
            color: filled ? AppColors.ink : AppColors.inkMuted,
            fontWeight: filled ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ],
    );
  }
}

/// One stage per row on a narrow screen: the dot at the start, the label beside
/// it, and a connector down to the next dot. The current stage carries the ring
/// and the heavier label; a finished one carries the check.
class _StageRow extends StatelessWidget {
  const _StageRow({
    required this.label,
    required this.done,
    required this.current,
    required this.last,
    required this.filledBefore,
  });

  final String label;
  final bool done;
  final bool current;
  final bool last;
  final bool filledBefore;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final bool filled = done || current;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SizedBox(
            width: 26,
            child: Column(
              children: <Widget>[
                Container(
                  width: 26,
                  height: 26,
                  decoration: BoxDecoration(
                    color: current
                        ? AppColors.greenMid
                        : (done ? AppColors.deepGreen : AppColors.divider),
                    shape: BoxShape.circle,
                    border: current
                        ? Border.all(color: AppColors.deepGreen, width: 2)
                        : null,
                  ),
                  child: done
                      ? const Icon(Icons.check_rounded, size: 16, color: Colors.white)
                      : null,
                ),
                if (!last)
                  Expanded(
                    child: Container(
                      width: 2,
                      color: filledBefore ? AppColors.deepGreen : AppColors.divider,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: last ? 0 : AppSpacing.sm),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    label,
                    softWrap: true,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: filled ? AppColors.ink : AppColors.inkMuted,
                      fontWeight: current
                          ? FontWeight.w700
                          : (done ? FontWeight.w600 : FontWeight.w500),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
