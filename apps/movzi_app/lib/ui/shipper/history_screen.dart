import 'package:movzi_app/core/material.dart';

import '../shared/wide_page.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/tokens.dart';
import '../../data/models/job.dart';
import '../../data/state/jobs_controller.dart';
import '../../l10n/app_localizations.dart';
import '../shared/async_state_view.dart';
import '../shared/desktop_patterns.dart';
import '../../core/formatting/cairo_date.dart';
import '../shared/job_card.dart';
import '../shared/money_text.dart';
import '../shared/zone_label.dart';
import '../shared/section_card.dart';
import '../shared/job_status_labels.dart';
import '../shared/stage_tracker.dart';
import '../shared/primary_action_button.dart';
import 'tracking_screen.dart';

enum _HistoryFilter { all, active, completed, cancelled }

/// How far back the list looks.
enum _DateFilter { all, today, week, month }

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

  /// Page 11: search by the move number or the address, and the number works
  /// with or without the # a customer copies from the card.
  final TextEditingController _query = TextEditingController();
  String _search = '';

  /// Page 11 asks for a date filter beside the status chips: a month of moves is
  /// not a list anyone reads to the end.
  _DateFilter _dates = _DateFilter.all;

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  bool _matchesDate(Job job) {
    final DateTime now = DateTime.now();
    final DateTime at = job.scheduledAt ?? job.createdAt;
    switch (_dates) {
      case _DateFilter.all:
        return true;
      case _DateFilter.today:
        return at.year == now.year && at.month == now.month && at.day == now.day;
      case _DateFilter.week:
        return at.isAfter(now.subtract(const Duration(days: 7)));
      case _DateFilter.month:
        return at.year == now.year && at.month == now.month;
    }
  }

  String _dateLabel(AppLocalizations l10n, _DateFilter filter) {
    switch (filter) {
      case _DateFilter.all:
        return l10n.dateFilterAll;
      case _DateFilter.today:
        return l10n.dateFilterToday;
      case _DateFilter.week:
        return l10n.dateFilterWeek;
      case _DateFilter.month:
        return l10n.dateFilterMonth;
    }
  }

  bool _matchesSearch(Job job) {
    final String q = _search.trim().toLowerCase().replaceAll('#', '');
    if (q.isEmpty) return true;
    final String ref = MoveRef.shortRef(job.id).toLowerCase();
    if (ref == q || ref.contains(q)) return true;
    for (final String? address in <String?>[job.pickupAddress, job.dropoffAddress]) {
      if (address != null && address.toLowerCase().contains(q)) return true;
    }
    return false;
  }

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
    final List<Job> visible =
        state.jobs
            .where((Job job) => _matches(job) && _matchesSearch(job) && _matchesDate(job))
            .toList(growable: false);

    // The chips filter the list, so they belong to the list, on its own
    // leading edge - not floating above both panes aligned to neither.
    final Widget chips = SizedBox(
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
    );
    // Pinned, not scrolled: the date filter is the chip that says what you are
    // looking at, and in a scrolling row it was the one that fell off the edge -
    // reading as a fourth status instead of the question the list is answering.
    final Widget dateFilter = Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screen,
        0,
        AppSpacing.screen,
        AppSpacing.xs,
      ),
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: PopupMenuButton<_DateFilter>(
          tooltip: l10n.dateFilterTooltip,
          initialValue: _dates,
          onSelected: (_DateFilter value) => setState(() => _dates = value),
          itemBuilder: (BuildContext context) => <PopupMenuEntry<_DateFilter>>[
            for (final _DateFilter filter in _DateFilter.values)
              PopupMenuItem<_DateFilter>(
                value: filter,
                child: Text(_dateLabel(l10n, filter)),
              ),
          ],
          child: Chip(
            avatar: const Icon(Icons.calendar_today_rounded, size: AppSpacing.iconSm),
            label: Text(_dateLabel(l10n, _dates)),
          ),
        ),
      ),
    );

    final Widget searchField = Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screen,
        AppSpacing.xs,
        AppSpacing.screen,
        AppSpacing.xs,
      ),
      child: TextField(
        controller: _query,
        textInputAction: TextInputAction.search,
        onChanged: (String value) => setState(() => _search = value),
        decoration: InputDecoration(
          hintText: l10n.searchMovesHint,
          prefixIcon: const Icon(Icons.search_rounded),
          suffixIcon: _search.isEmpty
              ? null
              : IconButton(
                  tooltip: l10n.searchClear,
                  icon: const Icon(Icons.close_rounded),
                  onPressed: () {
                    _query.clear();
                    setState(() => _search = '');
                  },
                ),
        ),
      ),
    );
    final bool wide = MediaQuery.sizeOf(context).width >= AppBreakpoints.wide;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.historyTitle)),
      body: Column(
        children: <Widget>[
          searchField,
          dateFilter,
          if (!wide) chips,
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
                list: Column(children: <Widget>[
                  chips,
                  Expanded(child: pane),
                ]),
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
/// It says what the row cannot - the stage it reached, both stops in full, when
/// it runs, how it is paid - rather than repeating the card at a larger size.
class _MoveDetail extends StatelessWidget {
  const _MoveDetail({required this.job, required this.onOpen});

  final Job? job;
  final ValueChanged<Job> onOpen;

  @override
  Widget build(BuildContext context) {
    final Job? move = job;
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    if (move == null) {
      return const SizedBox.shrink();
    }
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Align(
        alignment: AlignmentDirectional.topStart,
        child: ConstrainedBox(
          // The detail keeps a reading width instead of stretching to the
          // window edge, which is what left the card's middle empty.
          constraints: const BoxConstraints(maxWidth: AppBreakpoints.column),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: <Widget>[
            Row(children: <Widget>[
              Expanded(
                child: Text(jobStatusLabel(l10n, move.status),
                    style: theme.textTheme.titleLarge
                        ?.copyWith(color: jobStatusColor(move.status))),
              ),
              MoveRef(id: move.id),
            ]),
            const SizedBox(height: AppSpacing.md),
            JobStageTracker(status: move.status, arabic: l10n.isArabic),
            const SizedBox(height: AppSpacing.md),
            SectionCard(
              title: l10n.summaryTitle,
              trailing: MoneyText(move.total, arabic: l10n.isArabic,
                  style: theme.textTheme.titleMedium),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: <Widget>[
                DetailRow(
                  label: l10n.pickupLabelShort,
                  value: move.pickupAddress?.trim().isNotEmpty == true
                      ? move.pickupAddress!
                      : move.pickupLabel(l10n.isArabic, l10n.pickupLabelShort),
                ),
                DetailRow(
                  label: l10n.dropoffLabelShort,
                  value: move.dropoffAddress?.trim().isNotEmpty == true
                      ? move.dropoffAddress!
                      : move.dropoffLabel(l10n.isArabic, l10n.dropoffLabelShort),
                ),
                DetailRow(
                  label: l10n.stepWhen,
                  value: move.scheduledAt == null
                      ? l10n.whenNow
                      : CairoDate.dateTime(move.scheduledAt!, arabic: l10n.isArabic),
                ),
                DetailRow(
                  label: l10n.paymentMethod,
                  value: move.isCashOnDelivery ? l10n.payCash : l10n.payOnline,
                ),
                if (move.driverName != null)
                  DetailRow(label: l10n.driverLabel, value: move.driverName!),
              ]),
            ),
            const SizedBox(height: AppSpacing.md),
            PrimaryActionButton(
              label: l10n.viewTracking,
              icon: Icons.near_me_rounded,
              onPressed: () => onOpen(move),
            ),
          ]),
        ),
      ),
    );
  }
}
