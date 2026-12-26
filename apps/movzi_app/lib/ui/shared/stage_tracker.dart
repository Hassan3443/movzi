import 'package:movzi_app/core/material.dart';

import '../../core/theme/tokens.dart';
import '../../data/models/job.dart';
import '../../l10n/app_localizations.dart';
import 'job_status_labels.dart';

/// Delivery is recorded by the driver. Receipt requires a customer event.
enum JobStage { requested, comingToPickup, onTheWay, delivered, received }

JobStage stageOfStatus(JobStatus status, {required bool receiptConfirmed}) {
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
      return JobStage.delivered;
    case JobStatus.completed:
      return receiptConfirmed ? JobStage.received : JobStage.delivered;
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
    case JobStage.received:
      return l10n.stageReceived;
  }
}

/// Compact labels name the steps without claiming a future action happened.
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
    case JobStage.received:
      return l10n.stageReceivedShort;
  }
}

class JobStageTracker extends StatelessWidget {
  const JobStageTracker({
    this.asDriver = false,
    required this.status,
    required this.receiptConfirmed,
    this.reachedStage,
    super.key,
  });

  final JobStatus status;
  final bool receiptConfirmed;

  /// Where the move had got to when a side state (cancelled, expired, disputed)
  /// took it off the ladder. Without it a delivered-then-disputed move showed
  /// empty dots, as if it had never left the request.
  final JobStage? reachedStage;

  /// The driver reading his own job: the assigned state is his, not a notice
  /// about him.
  final bool asDriver;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final bool side = isSideState(status);
    final JobStage stage = stageOfStatus(status, receiptConfirmed: receiptConfirmed);
    final JobStage? furthest = side ? reachedStage : stage;
    final bool received = receiptConfirmed && furthest == JobStage.received;
    final bool delivered = furthest == JobStage.delivered || received;
    final int lastReached = furthest?.index ?? -1;
    bool done(int index) => index < lastReached || (index == lastReached && delivered);
    bool current(int index) => !delivered && index == lastReached;

    String stageText(JobStage item) {
      if (item.index > lastReached) return jobStageShortLabel(l10n, item);
      if (item == JobStage.comingToPickup) {
        if (done(item.index)) return l10n.statusLoaded;
        if (status == JobStatus.loaded || status == JobStatus.atPickup) {
          return jobStatusLabel(l10n, status, asDriver: asDriver);
        }
      }
      return jobStageLabel(l10n, item);
    }

    // Every host already shows the precise job status in its heading.
    // The only extra information here is the customer's receipt decision.
    final String? detail = switch (status) {
      JobStatus.completed => received ? l10n.receiptConfirmedTitle : l10n.stageClosedUnconfirmed,
      JobStatus.delivered when asDriver => l10n.podSuccessPending,
      JobStatus.delivered => l10n.stageAwaitingReceipt,
      _ => null,
    };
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
            // Use the actual card width, including when inside a desktop pane.
            final double fontSize = theme.textTheme.labelSmall?.fontSize ?? 12;
            final double scale = MediaQuery.textScalerOf(context).scale(fontSize) / fontSize;
            final bool stacked =
                constraints.maxWidth < stages.length * 60 * scale.clamp(1.0, double.infinity);
            final Widget strip;
            if (stacked) {
              strip = Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  for (int i = 0; i < stages.length; i++)
                    _StageRow(
                      label: stageText(stages[i]),
                      done: done(i),
                      current: current(i),
                      first: i == 0,
                      last: i == stages.length - 1,
                      filledAfter: lastReached > i,
                    ),
                ],
              );
            } else {
              strip = Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  for (int i = 0; i < stages.length; i++)
                    Expanded(
                      child: _StagePip(
                        label: jobStageShortLabel(l10n, stages[i]),
                        done: done(i),
                        current: current(i),
                        first: i == 0,
                        last: i == stages.length - 1,
                        // A connector belongs to the pair of stages it joins, so it is inked
                        // only when both ends are reached. Drawn per pip it used to leave a
                        // green stub hanging off the first and last dot.
                        filledBefore: lastReached >= i,
                        filledAfter: lastReached > i,
                      ),
                    ),
                ],
              );
            }
            if (detail == null || (stacked && received)) return strip;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                strip,
                const SizedBox(height: AppSpacing.sm),
                Text(detail, style: theme.textTheme.bodySmall?.copyWith(color: AppColors.inkMuted)),
              ],
            );
          },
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
                color:
                    current ? AppColors.greenMid : (done ? AppColors.deepGreen : AppColors.divider),
                shape: BoxShape.circle,
                border: current ? Border.all(color: AppColors.deepGreen, width: 2) : null,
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
    required this.first,
    required this.last,
    required this.filledAfter,
  });

  final String label;
  final bool done;
  final bool current;
  final bool first;
  final bool last;
  final bool filledAfter;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final bool filled = done || current;
    Widget connector(bool visible, bool active) => Expanded(
          child: Container(
            width: 2,
            color:
                !visible ? Colors.transparent : (active ? AppColors.deepGreen : AppColors.divider),
          ),
        );
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SizedBox(
            width: 26,
            child: Column(
              children: <Widget>[
                connector(!first, filled),
                Container(
                  width: 26,
                  height: 26,
                  decoration: BoxDecoration(
                    color: current
                        ? AppColors.greenMid
                        : (done ? AppColors.deepGreen : AppColors.divider),
                    shape: BoxShape.circle,
                    border: current ? Border.all(color: AppColors.deepGreen, width: 2) : null,
                  ),
                  child:
                      done ? const Icon(Icons.check_rounded, size: 16, color: Colors.white) : null,
                ),
                connector(!last, filledAfter),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  label,
                  softWrap: true,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: filled ? AppColors.ink : AppColors.inkMuted,
                    fontWeight:
                        current ? FontWeight.w700 : (done ? FontWeight.w600 : FontWeight.w500),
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
