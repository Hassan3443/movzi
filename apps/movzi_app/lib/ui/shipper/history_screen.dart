import 'package:movzi_app/core/material.dart';

import '../shared/wide_page.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/formatting/cairo_date.dart';
import '../../core/theme/tokens.dart';
import '../../data/models/job.dart';
import '../../data/state/jobs_controller.dart';
import '../../l10n/app_localizations.dart';
import '../shared/async_state_view.dart';
import '../shared/date_filter.dart';
import '../shared/desktop_patterns.dart';
import '../shared/job_card.dart' show MoveRef;
import '../shared/job_status_labels.dart';
import '../shared/money_text.dart';
import '../shared/move_status_tabs.dart';
import '../shared/movzi_empty_state.dart';
import '../shared/movzi_page_header.dart';
import '../shared/movzi_search_field.dart';
import '../shared/primary_action_button.dart';
import '../shared/section_card.dart';
import '../shared/stage_tracker.dart';
import '../shared/zone_label.dart';
import 'move_history_card.dart';
import 'tracking_screen.dart';

enum _HistoryFilter { all, active, completed, cancelled }

/// Every move this customer has made, as a list built around the route.
///
/// Filtering happens on the fetched list: the API filters by one exact status,
/// and a customer's idea of "active" spans several of them.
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
  final TextEditingController _query = TextEditingController();
  String _search = '';
  DatePeriod _dates = DatePeriod.all;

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

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  bool _matchesDate(Job job) {
    final DateTime now = CairoDate.now;
    final DateTime at = job.scheduledAt ?? job.createdAt;
    switch (_dates) {
      case DatePeriod.all:
        return true;
      case DatePeriod.today:
        return at.year == now.year && at.month == now.month && at.day == now.day;
      case DatePeriod.week:
        return at.isAfter(now.subtract(const Duration(days: 7)));
      case DatePeriod.month:
        return at.year == now.year && at.month == now.month;
    }
  }

  String _dateLabel(AppLocalizations l10n, DatePeriod period) {
    switch (period) {
      case DatePeriod.all:
        return l10n.dateFilterAll;
      case DatePeriod.today:
        return l10n.dateFilterToday;
      case DatePeriod.week:
        return l10n.dateFilterWeek;
      case DatePeriod.month:
        return l10n.dateFilterMonth;
    }
  }

  /// Arabic-Indic digits typed on an Arabic keyboard have to find a Latin
  /// reference, and the # a customer copies from a card is not part of the
  /// number.
  static String _normalise(String raw) {
    const String arabicDigits = '٠١٢٣٤٥٦٧٨٩';
    final StringBuffer out = StringBuffer();
    for (final int unit in raw.trim().toLowerCase().codeUnits) {
      final int index = arabicDigits.indexOf(String.fromCharCode(unit));
      out.write(index >= 0 ? index.toString() : String.fromCharCode(unit));
    }
    return out.toString().replaceAll('#', '').trim();
  }

  bool _matchesSearch(Job job) {
    final String q = _normalise(_search);
    if (q.isEmpty) return true;
    final String ref = MoveRef.shortRef(job.id).toLowerCase();
    if (ref.contains(q)) return true;
    for (final String? value in <String?>[
      job.pickupAddress,
      job.dropoffAddress,
      job.pickupZoneNameAr,
      job.dropoffZoneNameAr,
      job.pickupZoneName,
      job.dropoffZoneName,
    ]) {
      if (value != null && _normalise(value).contains(q)) return true;
    }
    return false;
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

  bool _isRunning(Job job) =>
      job.status.isActive ||
      job.status == JobStatus.requested ||
      job.status == JobStatus.assigned;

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

  void _open(Job job) {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => TrackingScreen(jobId: job.id)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final JobListState state = ref.watch(shipperJobsProvider);
    final bool wide = MediaQuery.sizeOf(context).width >= AppBreakpoints.wide;

    final List<Job> visible = state.jobs
        .where((Job job) => _matches(job) && _matchesSearch(job) && _matchesDate(job))
        .toList(growable: false);
    final List<Job> running = visible.where(_isRunning).toList(growable: false);
    final List<Job> past = visible.where((Job job) => !_isRunning(job)).toList(growable: false);
    final bool filtering =
        _search.trim().isNotEmpty || _dates != DatePeriod.all || _filter != _HistoryFilter.all;

    // No booking action in the corner: the bar carries it on every
    // destination now, and two of them competed (Hassan, section 12).
    final Widget header = MovziPageHeader(title: l10n.movesTitle);

    final Widget searchRow = Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(
          AppSpacing.screen, 0, AppSpacing.screen, 0),
      child: Row(children: <Widget>[
        Expanded(
          child: MovziSearchField(
            controller: _query,
            hint: l10n.searchMovesHint,
            clearTooltip: l10n.searchClear,
            onChanged: (String value) => setState(() => _search = value),
            onClear: () {
              _query.clear();
              setState(() => _search = '');
            },
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        DateFilterButton(
          label: _dateLabel(l10n, _dates),
          active: _dates != DatePeriod.all,
          tooltip: l10n.dateFilterTooltip,
          onTap: () async {
            final DatePeriod? picked = await showDateFilter(
              context,
              current: _dates,
              title: l10n.dateFilterTitle,
              labels: <String>[
                l10n.dateFilterAll,
                l10n.dateFilterToday,
                l10n.dateFilterWeek,
                l10n.dateFilterMonth,
              ],
              resetLabel: l10n.dateFilterReset,
              applyLabel: l10n.dateFilterApply,
            );
            if (picked != null && mounted) setState(() => _dates = picked);
          },
        ),
      ]),
    );

    final Widget tabs = Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(
          AppSpacing.screen, AppSpacing.sm, AppSpacing.screen, 0),
      child: MoveStatusTabs(
        labels: <String>[
          for (final _HistoryFilter filter in _HistoryFilter.values) _label(l10n, filter),
        ],
        index: _filter.index,
        onChanged: (int i) => setState(() => _filter = _HistoryFilter.values[i]),
      ),
    );

    Widget cardFor(Job job) {
      final bool running = _isRunning(job);
      return Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.sm),
        child: MoveHistoryCard(
          job: job,
          arabic: l10n.isArabic,
          highlighted: running,
          onTap: wide ? () => setState(() => _selectedId = job.id) : () => _open(job),
          action: running
              ? TextButton.icon(
                  onPressed: () => _open(job),
                  icon: const Icon(Icons.near_me_rounded, size: AppSpacing.iconSm),
                  label: Text(job.status == JobStatus.atDropoff
                      ? l10n.reviewDelivery
                      : l10n.viewTracking),
                )
              : null,
        ),
      );
    }

    Widget sectionTitle(String text) => Padding(
          padding: const EdgeInsetsDirectional.only(bottom: AppSpacing.xs),
          child: Text(text,
              style: theme.textTheme.titleMedium
                  ?.copyWith(fontSize: 16, fontWeight: FontWeight.w700)),
        );

    final Widget list = WidePage(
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
                : Builder(builder: (BuildContext context) {
                    if (visible.isEmpty) {
                      return ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        children: <Widget>[
                          Padding(
                            padding: EdgeInsets.only(
                                top: MediaQuery.sizeOf(context).height * 0.08),
                            child: filtering
                                ? MovziEmptyState(
                                    icon: Icons.search_off_rounded,
                                    title: l10n.searchNoResultsTitle,
                                    body: l10n.searchNoResultsBody,
                                    actionLabel: l10n.clearFilters,
                                    onAction: () => setState(() {
                                      _query.clear();
                                      _search = '';
                                      _dates = DatePeriod.all;
                                      _filter = _HistoryFilter.all;
                                    }),
                                  )
                                : MovziEmptyState(
                                    icon: Icons.local_shipping_outlined,
                                    title: l10n.movesEmptyTitle,
                                    body: l10n.movesEmptyBody,
                                    actionLabel: l10n.newMove,
                                    onAction: widget.onNewMove,
                                  ),
                          ),
                          // A filter can empty the loaded page while older
                          // moves are still unfetched: offer the rest rather
                          // than telling someone their history is empty.
                          if (state.hasMore)
                            Center(
                              child: OutlinedButton(
                                onPressed: state.loading
                                    ? null
                                    : () => ref.read(shipperJobsProvider.notifier).loadMore(),
                                child: Text(l10n.moreMoves),
                              ),
                            ),
                        ],
                      );
                    }
                    final List<Widget> children = <Widget>[
                      if (running.isNotEmpty) ...<Widget>[
                        sectionTitle(l10n.activeMovesTitle),
                        for (final Job job in running) cardFor(job),
                        const SizedBox(height: AppSpacing.xs),
                      ],
                      for (final Job job in past) cardFor(job),
                      if (state.loadingMore) const LoadingView(),
                      if (state.hasMore && !state.loadingMore)
                        OutlinedButton(
                          onPressed: state.loading
                              ? null
                              : () => ref.read(shipperJobsProvider.notifier).loadMore(),
                          child: Text(l10n.moreMoves),
                        ),
                    ];
                    return ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsetsDirectional.fromSTEB(
                          AppSpacing.screen, AppSpacing.sm, AppSpacing.screen, AppSpacing.xl),
                      children: children,
                    );
                  })),
      ),
    );

    return Scaffold(
      backgroundColor: AppColors.offWhite,
      body: SafeArea(
        bottom: false,
        child: Column(children: <Widget>[
          header,
          searchRow,
          tabs,
          if (state.error != null && state.jobs.isNotEmpty)
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(
                  AppSpacing.screen, AppSpacing.xs, AppSpacing.screen, 0),
              child: Row(children: <Widget>[
                const Icon(Icons.sync_problem_rounded,
                    size: AppSpacing.iconSm, color: AppColors.warning),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                    child: Text(errorMessage(context, state.error!),
                        style: theme.textTheme.bodySmall)),
                IconButton(
                  tooltip: l10n.retry,
                  icon: const Icon(Icons.refresh_rounded),
                  onPressed: () => ref.read(shipperJobsProvider.notifier).refresh(),
                ),
              ]),
            ),
          Expanded(
            child: wide
                ? TwoPanePage(
                    list: list,
                    detail: _MoveDetail(
                      job: _selected(visible),
                      onOpen: _open,
                    ),
                  )
                : list,
          ),
        ]),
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
    final ThemeData theme = Theme.of(context);
    if (move == null) {
      return const SizedBox.shrink();
    }
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Align(
        alignment: AlignmentDirectional.topStart,
        child: ConstrainedBox(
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
            JobStageTracker(
              status: move.status,
              receiptConfirmed: move.shipperConfirmedAt != null,
            ),
            const SizedBox(height: AppSpacing.md),
            SectionCard(
              title: l10n.summaryTitle,
              trailing: MoneyText(move.total,
                  arabic: l10n.isArabic, style: theme.textTheme.titleMedium),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: <Widget>[
                DetailRow(
                  label: l10n.pickupLabelShort,
                  value: move.pickupAddress?.trim().isNotEmpty == true
                      ? move.pickupAddress!
                      : move.pickupLabel(l10n.isArabic, l10n.pickupUnavailable),
                ),
                DetailRow(
                  label: l10n.dropoffLabelShort,
                  value: move.dropoffAddress?.trim().isNotEmpty == true
                      ? move.dropoffAddress!
                      : move.dropoffLabel(l10n.isArabic, l10n.dropoffUnavailable),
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
