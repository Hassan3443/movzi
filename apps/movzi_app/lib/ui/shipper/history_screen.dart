import 'package:movzi_app/core/material.dart';

import '../shared/wide_page.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/tokens.dart';
import '../../data/models/job.dart';
import '../../data/state/jobs_controller.dart';
import '../../l10n/app_localizations.dart';
import '../shared/async_state_view.dart';
import '../shared/job_card.dart';
import 'tracking_screen.dart';

enum _HistoryFilter { all, active, completed, cancelled }

/// Every move this customer has made. Filtering happens on the fetched list:
/// the API filters by one exact status, and a customer's idea of "active"
/// spans seven of them.
class HistoryScreen extends ConsumerStatefulWidget {
  const HistoryScreen({required this.onNewMove, super.key});
  final VoidCallback onNewMove;

  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends ConsumerState<HistoryScreen> {
  _HistoryFilter _filter = _HistoryFilter.all;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final JobListState current = ref.read(shipperJobsProvider);
      if (!current.loadedOnce && !current.loading) {
        ref.read(shipperJobsProvider.notifier).refresh();
      }
    });
  }

  bool _matches(Job job) {
    switch (_filter) {
      case _HistoryFilter.all:
        return true;
      case _HistoryFilter.active:
        return job.status.isActive ||
            job.status == JobStatus.requested ||
            job.status == JobStatus.assigned;
      case _HistoryFilter.completed:
        return job.status == JobStatus.completed;
      case _HistoryFilter.cancelled:
        return job.status == JobStatus.cancelled ||
            job.status == JobStatus.expired ||
            job.status == JobStatus.disputed;
    }
  }

  String _label(AppLocalizations l10n, _HistoryFilter filter) {
    switch (filter) {
      case _HistoryFilter.all:
        return l10n.filterAll;
      case _HistoryFilter.active:
        return l10n.filterActive;
      case _HistoryFilter.completed:
        return l10n.filterCompleted;
      case _HistoryFilter.cancelled:
        return l10n.filterCancelled;
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final JobListState state = ref.watch(shipperJobsProvider);
    final List<Job> visible = state.jobs.where(_matches).toList(growable: false);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.historyTitle)),
      body: Column(
        children: <Widget>[
          SizedBox(
            height: AppSpacing.mark + MediaQuery.textScalerOf(context).scale(AppSpacing.iconSm),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
              child: Row(children: <Widget>[
                for (final _HistoryFilter filter in _HistoryFilter.values)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: AppSpacing.xs),
                    child: ChoiceChip(
                      label: Text(_label(l10n, filter)),
                      selected: _filter == filter,
                      onSelected: (_) => setState(() => _filter = filter),
                    ),
                  ),
              ]),
            ),
          ),
          if (state.error != null && state.jobs.isNotEmpty)
            ListTile(
              leading: const Icon(Icons.sync_problem_rounded),
              title: Text(errorMessage(context, state.error!)),
              trailing: IconButton(
                tooltip: l10n.retry,
                icon: const Icon(Icons.refresh_rounded),
                onPressed: () => ref.read(shipperJobsProvider.notifier).refresh(),
              ),
            ),
          Expanded(
            // On the same grid as the rest of the app: at 1440 the moves sit in
            // the page's content width instead of running to both edges.
            child: WidePage(
              padding: EdgeInsets.zero,
              child: RefreshIndicator(
              color: AppColors.deepGreen,
              onRefresh: () => ref.read(shipperJobsProvider.notifier).refresh(),
              child: state.loading && !state.loadedOnce
                  ? const LoadingView()
                  : (state.error != null && state.jobs.isEmpty
                      ? ErrorView(
                          message: errorMessage(context, state.error!),
                          onRetry: () => ref.read(shipperJobsProvider.notifier).refresh(),
                        )
                      : ListView.builder(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.all(AppSpacing.screen),
                          itemCount: visible.length + 1,
                          itemBuilder: (context, index) {
                            if (index == visible.length) {
                              if (state.loadingMore) return const LoadingView();
                              if (state.hasMore) {
                                return OutlinedButton(
                                  onPressed: state.loading
                                      ? null
                                      : () => ref.read(shipperJobsProvider.notifier).loadMore(),
                                  child: Text(l10n.moreMoves),
                                );
                              }
                              if (visible.isNotEmpty) return const SizedBox.shrink();
                              if (state.jobs.isEmpty) {
                                return EmptyView(
                                  title: l10n.historyEmpty,
                                  body: l10n.historyEmptyBody,
                                  icon: Icons.local_shipping_outlined,
                                  action: ElevatedButton(
                                      onPressed: widget.onNewMove, child: Text(l10n.newMove)),
                                );
                              }
                              return Column(children: [
                                Text(l10n.noFilterMoves),
                                TextButton(
                                  onPressed: () => setState(() => _filter = _HistoryFilter.all),
                                  child: Text(l10n.filterAll),
                                ),
                              ]);
                            }
                            final Job job = visible[index];
                            return Padding(
                              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                              child: JobCard(
                                job: job,
                                arabic: l10n.isArabic,
                                onTap: () => Navigator.of(context).push<void>(
                                  MaterialPageRoute<void>(
                                    builder: (_) => TrackingScreen(jobId: job.id),
                                  ),
                                ),
                              ),
                            );
                          },
                        )),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
