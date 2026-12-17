import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../data/models/job.dart';
import '../../data/state/jobs_controller.dart';
import '../../l10n/app_localizations.dart';
import '../shared/async_state_view.dart';
import '../shared/job_card.dart';
import '../shared/offline_banner.dart';
import 'active_job_screen.dart';

/// The loads this driver has in hand. Normally one; the list exists because
/// a driver finishing a job can already be carrying the next.
class ActiveJobsTab extends ConsumerStatefulWidget {
  const ActiveJobsTab({required this.onBrowse, super.key});
  final VoidCallback onBrowse;

  @override
  ConsumerState<ActiveJobsTab> createState() => _ActiveJobsTabState();
}

class _ActiveJobsTabState extends ConsumerState<ActiveJobsTab> {
  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final JobListState jobs = ref.watch(activeJobsProvider);
    final List<Job> active = jobs.active;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.myActiveJobs)),
      body: RefreshIndicator(
        color: AppColors.deepGreen,
        onRefresh: () => ref.read(activeJobsProvider.notifier).refresh(),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.driverScreen,
            AppSpacing.xs,
            AppSpacing.driverScreen,
            AppSpacing.xxl,
          ),
          children: <Widget>[
            const OfflineBanner(),
            if (jobs.error != null && jobs.jobs.isNotEmpty)
              ListTile(
                leading: const Icon(Icons.sync_problem_rounded),
                title: Text(errorMessage(context, jobs.error!)),
                trailing: IconButton(
                  tooltip: l10n.retry,
                  icon: const Icon(Icons.refresh_rounded),
                  onPressed: () => ref.read(activeJobsProvider.notifier).refresh(),
                ),
              ),
            if (jobs.loading && !jobs.loadedOnce)
              const Padding(
                padding: EdgeInsets.only(top: AppSpacing.xxl),
                child: LoadingView(),
              )
            else if (jobs.error != null && jobs.jobs.isEmpty)
              ErrorView(
                message: errorMessage(context, jobs.error!),
                onRetry: () => ref.read(activeJobsProvider.notifier).refresh(),
              )
            else if (active.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.xl),
                child: EmptyView(
                  title: l10n.noActiveJobs,
                  body: l10n.noActiveJobsBody,
                  icon: Icons.local_shipping_outlined,
                  action: ElevatedButton(onPressed: widget.onBrowse, child: Text(l10n.feedTitle)),
                ),
              )
            else
              for (final Job job in active)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.md),
                  child: JobCard(
                    job: job,
                    arabic: l10n.isArabic,
                    showPayout: true,
                    onTap: () async {
                      await Navigator.of(context).push<void>(
                        MaterialPageRoute<void>(
                          builder: (_) => ActiveJobScreen(jobId: job.id),
                        ),
                      );
                      if (mounted) {
                        await ref.read(activeJobsProvider.notifier).refresh();
                      }
                    },
                  ),
                ),
          ],
        ),
      ),
    );
  }
}
