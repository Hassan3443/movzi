import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../data/models/job.dart';
import '../../data/state/jobs_controller.dart';
import '../../data/state/session_controller.dart';
import '../../l10n/app_localizations.dart';
import '../shared/async_state_view.dart';
import '../shared/job_card.dart';
import '../shared/job_status_labels.dart';
import '../shared/primary_action_button.dart';
import '../shared/section_card.dart';
import '../shared/zone_label.dart';
import 'request/request_flow_screen.dart';
import 'tracking_screen.dart';

/// The shipper's landing screen: what is happening now, then the way to start
/// something new, then what happened before. A customer opening this app is
/// usually standing next to a fridge, so "New move" is the largest thing on
/// the screen.
class ShipperHomeScreen extends ConsumerStatefulWidget {
  const ShipperHomeScreen({this.onOpenHistory, super.key});

  final VoidCallback? onOpenHistory;

  @override
  ConsumerState<ShipperHomeScreen> createState() => _ShipperHomeScreenState();
}

class _ShipperHomeScreenState extends ConsumerState<ShipperHomeScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(shipperJobsProvider.notifier).refresh();
    });
  }

  Future<void> _openRequestFlow() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (BuildContext context) => const RequestFlowScreen(),
      ),
    );
    if (mounted) {
      await ref.read(shipperJobsProvider.notifier).refresh();
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final JobListState jobs = ref.watch(shipperJobsProvider);
    final String name = ref.watch(currentUserProvider)?.name ?? '';

    final List<Job> active = <Job>[
      ...jobs.jobs.where((Job job) => job.status.isActive),
      ...jobs.jobs.where((Job job) => job.status == JobStatus.requested),
    ];
    final List<Job> recent =
        jobs.jobs.where((Job job) => !active.contains(job)).take(3).toList(growable: false);

    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          color: AppColors.deepGreen,
          onRefresh: () => ref.read(shipperJobsProvider.notifier).refresh(),
          child: ListView(
            // 24, not 16: at 16 the greeting sat hard against the screen edge and read as
            // clipped. The other pages that carry a heading use the same inset.
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.md,
              AppSpacing.lg,
              AppSpacing.xxl,
            ),
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          name.isEmpty
                              ? l10n.shipperHomeTitle
                              : l10n.shipperGreeting(name),
                          style: theme.textTheme.headlineSmall,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          l10n.appTagline,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: AppColors.inkMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    width: 44,
                    height: 44,
                    decoration: const BoxDecoration(
                      color: AppColors.lime,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.local_shipping_rounded, color: AppColors.deepGreen),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),
            if (jobs.error != null && jobs.jobs.isNotEmpty)
              ListTile(
                leading: const Icon(Icons.sync_problem_rounded),
                title: Text(errorMessage(context, jobs.error!)),
                trailing: IconButton(
                  tooltip: l10n.retry,
                  icon: const Icon(Icons.refresh_rounded),
                  onPressed: () => ref.read(shipperJobsProvider.notifier).refresh(),
                ),
              ),
              if (jobs.loading && !jobs.loadedOnce)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
                  child: SkeletonList(rows: 3),
                )
              else if (jobs.error != null && jobs.jobs.isEmpty)
                ErrorView(
                  message: errorMessage(context, jobs.error!),
                  onRetry: () => ref.read(shipperJobsProvider.notifier).refresh(),
                )
              else ...<Widget>[
                if (active.isNotEmpty) ...<Widget>[
                  Text(l10n.activeMove, style: theme.textTheme.titleMedium),
                  const SizedBox(height: AppSpacing.sm),
                  for (final Job job in active)
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                      child: _ActiveJobCard(job: job),
                    ),
                  const SizedBox(height: AppSpacing.md),
                ],
                _NewMoveCard(onTap: _openRequestFlow),
                const SizedBox(height: AppSpacing.lg),
                if (recent.isNotEmpty) ...<Widget>[
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(l10n.recentMoves, style: theme.textTheme.titleMedium),
                      ),
                      TextButton(
                        onPressed: widget.onOpenHistory,
                        child: Text(l10n.seeAll),
                      ),
                    ],
                  ),
                  for (final Job job in recent)
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                      child: JobCard(
                        job: job,
                        arabic: l10n.isArabic,
                        dense: true,
                        onTap: () => Navigator.of(context).push<void>(
                          MaterialPageRoute<void>(
                            builder: (_) => TrackingScreen(jobId: job.id),
                          ),
                        ),
                      ),
                    ),
                ] else if (jobs.loadedOnce && active.isEmpty) ...<Widget>[
                  SectionCard(
                    title: l10n.howItWorksTitle,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        _Step(number: 1, text: l10n.howItWorks1),
                        _Step(number: 2, text: l10n.howItWorks2),
                        _Step(number: 3, text: l10n.howItWorks3),
                      ],
                    ),
                  ),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _NewMoveCard extends StatelessWidget {
  const _NewMoveCard({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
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
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      l10n.newMove,
                      style: theme.textTheme.headlineSmall?.copyWith(
                        color: AppColors.onDark,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      l10n.newMoveBody,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: AppColors.onDarkMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              const Icon(Icons.inventory_2_rounded, color: AppColors.lime, size: 34),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          PrimaryActionButton(
            label: l10n.stepWhat,
            tone: ActionTone.lime,
            icon: Icons.add_rounded,
            height: 56,
            onPressed: onTap,
          ),
        ],
      ),
    );
  }
}

class _ActiveJobCard extends StatelessWidget {
  const _ActiveJobCard({required this.job});

  final Job job;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.limeTint,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(color: AppColors.lime, width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(jobStatusIcon(job.status), color: AppColors.deepGreen, size: 22),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  jobStatusLabel(l10n, job.status),
                  style: theme.textTheme.titleMedium?.copyWith(color: AppColors.deepGreen),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            '${job.pickupLabel(l10n.isArabic, l10n.pickupLabelShort)} → '
            '${job.dropoffLabel(l10n.isArabic, l10n.dropoffLabelShort)}',
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: AppSpacing.sm),
          OutlinedButton.icon(
            onPressed: () => Navigator.of(context).push<void>(
              MaterialPageRoute<void>(
                builder: (_) => TrackingScreen(jobId: job.id),
              ),
            ),
            icon: const Icon(Icons.map_rounded, size: 18),
            label: Text(l10n.viewTracking),
          ),
        ],
      ),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({required this.number, required this.text});

  final int number;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            width: 22,
            height: 22,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              color: AppColors.greenTint,
              shape: BoxShape.circle,
            ),
            child: Text(
              '$number',
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: AppColors.deepGreen,
                    fontWeight: FontWeight.w700,
                  ),
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Text(text, style: Theme.of(context).textTheme.bodyMedium),
          ),
        ],
      ),
    );
  }
}
