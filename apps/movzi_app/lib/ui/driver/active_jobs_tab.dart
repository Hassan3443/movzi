import 'package:movzi_app/core/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/tokens.dart';
import '../../data/models/job.dart';
import '../../data/state/jobs_controller.dart';
import '../../l10n/app_localizations.dart';
import '../shared/async_state_view.dart';
import '../shared/job_card.dart';
import '../shared/desktop_patterns.dart';
import '../shared/job_status_labels.dart';
import '../shared/offline_banner.dart';
import '../shared/primary_action_button.dart';
import '../shared/section_card.dart';
import '../shared/money_text.dart';
import '../shared/bidi.dart';
import '../shared/zone_label.dart';
import '../../core/formatting/money_format.dart';
import '../shared/stage_tracker.dart';
import '../shared/wide_page.dart';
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
  /// The load picked in the list on a wide window. The phone opens the job
  /// straight from the row; a desktop window has the room to show it beside.
  String? _selectedId;

  Future<void> _open(Job job) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => ActiveJobScreen(jobId: job.id)),
    );
    if (mounted) {
      await ref.read(activeJobsProvider.notifier).refresh();
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final JobListState jobs = ref.watch(activeJobsProvider);
    final List<Job> active = jobs.active;

    final bool wide = MediaQuery.sizeOf(context).width >= AppBreakpoints.wide;
    final Job? selected = active.isEmpty
        ? null
        : active.firstWhere((Job job) => job.id == _selectedId, orElse: () => active.first);

    Widget card(Job job) => Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.md),
          child: JobCard(
            job: job,
            arabic: l10n.isArabic,
            showPayout: true,
            onTap: wide ? () => setState(() => _selectedId = job.id) : () => _open(job),
          ),
        );

    Widget list() => ListView(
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
            if (!jobs.loadedOnce && jobs.error == null)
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
              for (final Job job in active) card(job),
          ],
        );

    // Wide: the loads in hand on the leading pane, the picked one beside it
    // with its stage and the way into the job - the same two-pane the shipper's
    // moves use, because it is the same question: which one, and where is it.
    Widget? detail() {
      if (selected == null) return null;
      final ThemeData theme = Theme.of(context);
      return ListView(
        padding: const EdgeInsets.fromLTRB(0, AppSpacing.xs, AppSpacing.md, AppSpacing.xxl),
        children: <Widget>[
          WideColumn(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(children: <Widget>[
                  Expanded(
                    child: Text(jobStatusLabel(l10n, selected.status, asDriver: true),
                        style: theme.textTheme.titleLarge
                            ?.copyWith(color: jobStatusColor(selected.status))),
                  ),
                  MoveRef(id: selected.id),
                ]),
                const SizedBox(height: AppSpacing.md),
                JobStageTracker(status: selected.status, arabic: l10n.isArabic, asDriver: true),
                const SizedBox(height: AppSpacing.md),
                // What the row cannot say, and what decides whether the driver
                // taps the action: the addresses they will actually drive to,
                // who is receiving it and on what number, the note on the job,
                // and where the money goes.
                SectionCard(
                  title: l10n.summaryTitle,
                  trailing: MoneyText(selected.driverPayout ?? selected.total,
                      arabic: l10n.isArabic, style: theme.textTheme.titleMedium),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      DetailRow(
                        label: l10n.pickupLabelShort,
                        value: selected.pickupAddress?.trim().isNotEmpty == true
                            ? selected.pickupAddress!
                            : selected.pickupLabel(l10n.isArabic, l10n.pickupLabelShort),
                      ),
                      DetailRow(
                        label: l10n.dropoffLabelShort,
                        value: selected.dropoffAddress?.trim().isNotEmpty == true
                            ? selected.dropoffAddress!
                            : selected.dropoffLabel(l10n.isArabic, l10n.dropoffLabelShort),
                      ),
                      if (selected.receiverName != null)
                        DetailRow(label: l10n.receiverName, value: selected.receiverName!),
                      if (selected.receiverPhone != null)
                        DetailRow(
                          label: l10n.receiverPhone,
                          value: isolateLtr(selected.receiverPhone!),
                        ),
                      if (selected.notes != null && selected.notes!.trim().isNotEmpty)
                        DetailRow(label: l10n.notesLabel, value: selected.notes!.trim()),
                      // The arithmetic has to be on the screen: the fare the
                      // customer paid, what Movzi takes, what lands.
                      DetailRow(
                        label: l10n.totalLabel,
                        value: MoneyFormat.egp(selected.total, arabic: l10n.isArabic),
                      ),
                      if (selected.commission != null)
                        DetailRow(
                          label: l10n.commissionLabel,
                          value: MoneyFormat.signedEgp(-selected.commission!.abs(),
                              arabic: l10n.isArabic),
                          valueColor: AppColors.danger,
                        ),
                      if (selected.driverPayout != null)
                        DetailRow(
                          label: l10n.driverPayoutLabel,
                          value: MoneyFormat.egp(selected.driverPayout!, arabic: l10n.isArabic),
                          emphasized: true,
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                PrimaryActionButton(
                  label: l10n.activeJobTitle,
                  icon: Icons.near_me_rounded,
                  onPressed: () => _open(selected),
                ),
              ],
            ),
          ),
        ],
      );
    }

    return Scaffold(
      appBar: AppBar(title: Text(l10n.myActiveJobs)),
      body: RefreshIndicator(
        color: AppColors.deepGreen,
        onRefresh: () => ref.read(activeJobsProvider.notifier).refresh(),
        child: !wide || detail() == null
            ? list()
            : WidePage(
                padding: EdgeInsets.zero,
                child: TwoPanePage(list: list(), detail: detail()!),
              ),
      ),
    );
  }
}
