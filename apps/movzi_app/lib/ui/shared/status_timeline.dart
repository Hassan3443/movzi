import 'package:movzi_app/core/material.dart';

import '../../core/formatting/cairo_date.dart';
import '../../core/theme/tokens.dart';
import '../../data/models/job.dart';
import '../../l10n/app_localizations.dart';
import 'job_status_labels.dart';

/// The job's progress, as a vertical timeline. Shared by the shipper's
/// tracking screen, the shipper's history detail and the driver's active job,
/// so both sides of a move see the same seven steps with the same names.
class JobStatusTimeline extends StatelessWidget {
  const JobStatusTimeline({
    required this.status,
    this.events = const <JobEvent>[],
    this.arabic = true,
    this.dense = false,
    super.key,
  });

  final JobStatus status;
  final List<JobEvent> events;
  final bool arabic;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    const List<JobStatus> path = kJobHappyPath;

    // How far the job actually got. Side states (cancelled, expired,
    // disputed) can happen at any point, so the furthest event decides how
    // much of the path is filled.
    int reached = path.indexOf(status);
    for (final JobEvent event in events) {
      final int index = path.indexOf(event.status);
      if (index > reached) {
        reached = index;
      }
    }

    final bool isSideState = status == JobStatus.cancelled ||
        status == JobStatus.expired ||
        status == JobStatus.disputed;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (isSideState) ...<Widget>[
          _SideStateBanner(status: status, l10n: l10n),
          const SizedBox(height: AppSpacing.md),
        ],
        for (int i = 0; i < path.length; i++)
          _TimelineRow(
            label: jobStatusLabel(l10n, path[i]),
            time: _timeFor(path[i]),
            state: i < reached
                ? _StepState.done
                : (i == reached && !isSideState ? _StepState.current : _StepState.pending),
            isLast: i == path.length - 1,
            dense: dense,
            arabic: arabic,
            icon: jobStatusIcon(path[i]),
          ),
      ],
    );
  }

  DateTime? _timeFor(JobStatus step) {
    for (final JobEvent event in events) {
      if (event.status == step) {
        return event.at;
      }
    }
    return null;
  }
}

enum _StepState { done, current, pending }

class _TimelineRow extends StatelessWidget {
  const _TimelineRow({
    required this.label,
    required this.time,
    required this.state,
    required this.isLast,
    required this.dense,
    required this.icon,
    required this.arabic,
  });

  final String label;
  final DateTime? time;
  final _StepState state;
  final bool isLast;
  final bool dense;
  final IconData icon;
  final bool arabic;

  @override
  Widget build(BuildContext context) {
    final bool done = state == _StepState.done;
    final bool current = state == _StepState.current;
    final Color dotColor = done
        ? AppColors.success
        : current
            ? AppColors.deepGreen
            : AppColors.divider;
    final Color lineColor = done ? AppColors.success : AppColors.divider;
    final TextTheme text = Theme.of(context).textTheme;

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(
            width: 30,
            child: Column(
              children: <Widget>[
                Container(
                  width: dense ? 20 : 24,
                  height: dense ? 20 : 24,
                  decoration: BoxDecoration(
                    // Current is the same green family as done, ringed, so the
                    // timeline and the stage tracker do not use two different
                    // inks for "you are here".
                    color: current ? AppColors.greenMid : dotColor,
                    shape: BoxShape.circle,
                    border: Border.all(color: dotColor, width: 2),
                  ),
                  child: done
                      ? const Icon(Icons.check, size: 13, color: Colors.white)
                      : (current ? Icon(icon, size: 12, color: AppColors.deepGreen) : null),
                ),
                if (!isLast)
                  Expanded(
                    child: Container(width: 2, color: lineColor),
                  ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Padding(
              padding:
                  EdgeInsets.only(bottom: isLast ? 0 : (dense ? AppSpacing.sm : AppSpacing.md)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    label,
                    style: (current ? text.titleSmall : text.bodyMedium)?.copyWith(
                      color: current ? AppColors.ink : (done ? AppColors.ink : AppColors.inkMuted),
                      fontWeight: current ? FontWeight.w700 : null,
                    ),
                  ),
                  if (time != null)
                    Text(
                      CairoDate.dateTime(time!, arabic: arabic),
                      style: text.bodySmall?.copyWith(color: AppColors.inkMuted),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SideStateBanner extends StatelessWidget {
  const _SideStateBanner({required this.status, required this.l10n});

  final JobStatus status;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: jobStatusFill(status),
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
      ),
      child: Row(
        children: <Widget>[
          Icon(jobStatusIcon(status), color: jobStatusColor(status), size: 20),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Text(
              jobStatusLabel(l10n, status),
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    color: jobStatusColor(status),
                  ),
            ),
          ),
        ],
      ),
    );
  }
}
