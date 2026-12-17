import 'package:movzi_app/core/material.dart';

import '../shared/wide_page.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/tokens.dart';
import '../../data/models/job.dart';
import '../../data/state/jobs_controller.dart';
import '../../l10n/app_localizations.dart';
import '../shared/async_state_view.dart';
import '../shared/desktop_patterns.dart';
import '../shared/job_card.dart';
import '../shared/job_status_labels.dart';
import '../shared/stage_tracker.dart';
import '../shared/primary_action_button.dart';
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
  /// The move the wide layout shows beside the list.
  String? _selectedId;

  Job? _selected(List<Job> visible) {
    for (final Job job in visible) {
      if (job.id == _selectedId) return job;
    }
    return visible.isEmpty ? null : visible.first;
  }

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
            child: LayoutBuilder(builder: (BuildContext context, BoxConstraints box) {
              // On the same grid as the rest of the app, and at 1440 a two-pane
              // screen: the moves in a list, the picked one beside it.
              final Widget pane = WidePage(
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
                                // Wide: pick the move and show it beside the list.
                                // Phone: open the tracking page, as it always did.
                                onTap: MediaQuery.sizeOf(context).width < AppBreakpoints.wide
                                    ? () => Navigator.of(context).push<void>(
                                          MaterialPageRoute<void>(
                                            builder: (_) => TrackingScreen(jobId: job.id),
                                          ),
                                        )
                                    : () => setState(() => _selectedId = job.id),
                              ),
                            );
                          },
                        )),
              ),
              );
              if (box.maxWidth < AppBreakpoints.wide) return pane;
              return TwoPanePage(
                list: pane,
                detail: _MoveDetail(
                  job: _selected(visible),
                  onOpen: (Job job) => Navigator.of(context).push<void>(
                    MaterialPageRoute<void>(builder: (_) => TrackingScreen(jobId: job.id)),
                  ),
                ),
              );
            }),
          ),
        ],
      ),
    );
  }
}

/// The detail half of the wide moves screen: the move picked in the list.
class _MoveDetail extends StatelessWidget {
  const _MoveDetail({required this.job, required this.onOpen});

  final Job? job;
  final ValueChanged<Job> onOpen;

  @override
  Widget build(BuildContext context) {
    final Job? move = job;
    final AppLocalizations l10n = AppLocalizations.of(context);
    if (move == null) {
      return const SizedBox.shrink();
    }
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: <Widget>[
        // The detail pane earns its width by saying more than the row: where the
        // move has got to, then the card's own summary under it.
        Text(jobStatusLabel(l10n, move.status),
            style: Theme.of(context)
                .textTheme
                .titleLarge
                ?.copyWith(color: jobStatusColor(move.status))),
        const SizedBox(height: AppSpacing.md),
        JobStageTracker(status: move.status, arabic: l10n.isArabic),
        const SizedBox(height: AppSpacing.lg),
        JobCard(job: move, arabic: l10n.isArabic, onTap: () => onOpen(move)),
        const SizedBox(height: AppSpacing.md),
        PrimaryActionButton(
          label: l10n.viewTracking,
          icon: Icons.near_me_rounded,
          onPressed: () => onOpen(move),
        ),
      ]),
    );
  }
}
