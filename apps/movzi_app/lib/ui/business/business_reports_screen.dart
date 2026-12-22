import 'package:movzi_app/core/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/tokens.dart';
import '../../data/models/business.dart';
import '../../data/state/providers.dart';
import '../../data/state/workspace_controller.dart';
import '../../l10n/app_localizations.dart';
import '../shared/movzi_empty_state.dart';
import '../shared/movzi_page_header.dart';
import 'business_common.dart';

/// The company's reports (section 16).
///
/// Server-side aggregation, a stated denominator, and no invented metric: there
/// is no delay figure here because the product has no promised delivery time to
/// measure against, and a made-up one would be a number the company could quote
/// to its own customer.
class BusinessReportsScreen extends ConsumerStatefulWidget {
  const BusinessReportsScreen({super.key});

  @override
  ConsumerState<BusinessReportsScreen> createState() => _BusinessReportsScreenState();
}

class _BusinessReportsScreenState extends ConsumerState<BusinessReportsScreen> {
  /// The states in the order a shipment passes through them, so the breakdown
  /// reads as the life of a move rather than as a random map.
  static const List<String> _statusOrder = <String>[
    'requested',
    'assigned',
    'en_route_pickup',
    'at_pickup',
    'loaded',
    'in_transit',
    'at_dropoff',
    'delivered',
    'completed',
    'cancelled',
    'expired',
    'disputed',
  ];

  List<MapEntry<String, int>> _sortedStatuses(Map<String, int> byStatus) {
    final List<MapEntry<String, int>> entries = byStatus.entries
        .where((MapEntry<String, int> e) => e.value > 0)
        .toList();
    entries.sort((MapEntry<String, int> a, MapEntry<String, int> b) {
      final int ia = _statusOrder.indexOf(a.key);
      final int ib = _statusOrder.indexOf(b.key);
      return (ia < 0 ? 99 : ia).compareTo(ib < 0 ? 99 : ib);
    });
    return entries;
  }

  int _period = 1; // 0 today, 1 last 7 days, 2 this month, 3 last month
  Future<BusinessReport>? _future;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  ({DateTime from, DateTime to}) _range() {
    final DateTime now = DateTime.now().toUtc();
    switch (_period) {
      case 0:
        return (from: DateTime.utc(now.year, now.month, now.day), to: now);
      case 2:
        return (from: DateTime.utc(now.year, now.month, 1), to: now);
      case 3:
        final DateTime firstThisMonth = DateTime.utc(now.year, now.month, 1);
        return (from: DateTime.utc(firstThisMonth.year, firstThisMonth.month - 1, 1), to: firstThisMonth);
      default:
        return (from: now.subtract(const Duration(days: 7)), to: now);
    }
  }

  Future<void> _load() async {
    final String? orgId = ref.read(workspaceControllerProvider).activeOrganizationId;
    if (orgId == null) return;
    final ({DateTime from, DateTime to}) range = _range();
    setState(() {
      _future = ref.read(businessRepositoryProvider).report(
            orgId,
            from: range.from,
            to: range.to,
          );
    });
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return ListView(
      padding: const EdgeInsets.only(bottom: AppSpacing.xl),
      children: <Widget>[
        MovziPageHeader(title: l10n.bizReportsTitle),
        // Four periods that all fit. A horizontally scrolling strip cut the last
        // one off at the edge of a phone, which reads as a broken filter rather
        // than as more to scroll.
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
          child: Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xxs,
            children: <Widget>[
              _periodChip(l10n.bizReportsPeriodToday, 0),
              _periodChip(l10n.bizReportsPeriod7, 1),
              _periodChip(l10n.bizReportsPeriodMonth, 2),
              _periodChip(l10n.bizReportsPeriodLastMonth, 3),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        FutureBuilder<BusinessReport>(
          future: _future,
          builder: (BuildContext context, AsyncSnapshot<BusinessReport> snapshot) {
            if (snapshot.hasError) {
              return MovziEmptyState(
                icon: Icons.wifi_off_rounded,
                title: l10n.bizLoadFailed,
                body: '${snapshot.error}',
                actionLabel: l10n.bizRetry,
                onAction: _load,
              );
            }
            final BusinessReport? report = snapshot.data;
            if (report == null) {
              return const Padding(
                padding: EdgeInsets.all(AppSpacing.xl),
                child: Center(child: CircularProgressIndicator()),
              );
            }
            final ReportTotals totals = report.totals;
            if (totals.shipments == 0) {
              // The empty report used to borrow the booking screen's sentence
              // about finding a vehicle, which has nothing to do with a report.
              return MovziEmptyState(
                icon: Icons.insights_rounded,
                title: l10n.bizReportsEmptyTitle,
                body: l10n.bizReportsEmptyBody,
                actionLabel: l10n.bizReportsWiderPeriod,
                onAction: () {
                  setState(() => _period = 2);
                  _load();
                },
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
                  child: Column(
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: BusinessMetric(
                              label: l10n.bizReportsCompletedCost,
                              money: report.canSeeFinancials ? totals.completedCost : null,
                            ),
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          Expanded(
                            child: BusinessMetric(
                              label: l10n.bizReportsCount,
                              value: '${totals.shipments}',
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: BusinessMetric(
                              label: l10n.bizReportsCompleted,
                              value: '${totals.completed}',
                              tone: AppColors.success,
                            ),
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          Expanded(
                            child: BusinessMetric(
                              label: l10n.bizReportsActive,
                              value: '${totals.active}',
                              tone: AppColors.warning,
                            ),
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          Expanded(
                            child: BusinessMetric(
                              label: l10n.bizReportsCancelled,
                              value: '${totals.cancelled}',
                              tone: AppColors.inkMuted,
                            ),
                          ),
                        ],
                      ),
                      // Every shipment belongs to exactly one state, and the
                      // states are the server's own. A sentence that lumped the
                      // rest into «حالات تانية» told the reader nothing they could
                      // act on, and made the four numbers look like they did not
                      // add up.
                      // The tiles above already count completed, active and
                      // cancelled. The full breakdown is the detail behind
                      // them, so it opens on request instead of printing the
                      // same numbers a second time (Hassan, sections 14 and 18).
                      if (totals.byStatus.isNotEmpty)
                        Theme(
                          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                          child: ExpansionTile(
                            tilePadding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.screen),
                            childrenPadding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.screen),
                            title: Text(l10n.bizReportsByStatus,
                                style: Theme.of(context)
                                    .textTheme
                                    .titleSmall
                                    ?.copyWith(color: AppColors.deepGreen)),
                            children: <Widget>[
                              BusinessListCard(
                                children: <Widget>[
                                  for (final MapEntry<String, int> entry
                                      in _sortedStatuses(totals.byStatus))
                                    BusinessRow(
                                      icon: Icons.circle,
                                      tone: businessStatusColor(entry.key),
                                      title: businessStatusLabel(l10n, entry.key),
                                      trailing: Text(
                                        '${entry.value}',
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleSmall
                                            ?.copyWith(fontWeight: FontWeight.w700),
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      const SizedBox(height: AppSpacing.xs),
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: BusinessMetric(
                              label: l10n.bizReportsCompleted,
                              value: '${totals.completed}',
                              tone: AppColors.success,
                            ),
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          Expanded(
                            child: BusinessMetric(
                              label: l10n.bizReportsActive,
                              value: '${totals.active}',
                              tone: AppColors.warning,
                            ),
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          Expanded(
                            child: BusinessMetric(
                              label: l10n.bizReportsCancelled,
                              value: '${totals.cancelled}',
                              tone: AppColors.inkMuted,
                            ),
                          ),
                        ],
                      ),
                      // Every shipment belongs to exactly one state, and the
                      // states are the server's own. A sentence that lumped the
                      // rest into «حالات تانية» told the reader nothing they could
                      // act on, and made the four numbers look like they did not
                      // add up.
                      if (totals.byStatus.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: AppSpacing.xs),
                          child: BusinessListCard(
                            children: <Widget>[
                              for (final MapEntry<String, int> entry
                                  in _sortedStatuses(totals.byStatus))
                                BusinessRow(
                                  icon: Icons.circle,
                                  tone: businessStatusColor(entry.key),
                                  title: businessStatusLabel(l10n, entry.key),
                                  trailing: Text(
                                    '${entry.value}',
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleSmall
                                        ?.copyWith(fontWeight: FontWeight.w700),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      const SizedBox(height: AppSpacing.xs),
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: BusinessMetric(
                              label: l10n.bizReportsAverage,
                              money: report.canSeeFinancials ? totals.averageCompletedCost : null,
                            ),
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          Expanded(
                            child: BusinessMetric(
                              label: l10n.bizReportsCompletion,
                              // A rate with no denominator is null, not zero: the
                              // card says so instead of printing a misleading 0%.
                              value: totals.completionRate == null
                                  ? '—'
                                  : '${totals.completionRate!.toStringAsFixed(0)}%',
                              // A percentage hides its denominator. The card
                              // says how many of how many reached a final state.
                              note: totals.completionRate == null
                                  ? null
                                  : l10n.bizReportsCompletionCount(
                                      '${totals.completed}',
                                      '${totals.completionDenominator}'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                if (!report.canSeeFinancials)
                  Padding(
                    padding: const EdgeInsets.all(AppSpacing.screen),
                    child: Text(
                      l10n.bizReportsHidden,
                      style: const TextStyle(color: AppColors.inkMuted),
                    ),
                  ),
                BusinessSection(
                  title: l10n.bizReportsByBranch,
                  action: null,
                  child: BusinessListCard(
                    children: <Widget>[
                      for (final ReportBranchRow row in report.byBranch)
                        BusinessRow(
                          icon: Icons.storefront_outlined,
                          title: row.branchName,
                          // The number carries its noun: «3 نقلات», not a bare 3.
                          subtitle: businessCountLabel(
                              l10n, BusinessCount.shipments, row.count),
                          trailing: BusinessMoney(
                            amount: row.cost,
                            style: Theme.of(context)
                                .textTheme
                                .titleSmall
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                        ),
                    ],
                  ),
                ),
                // The two numbers on a branch row count different things: every
                // shipment in the period, and the money of the completed ones.
                // Saying so is cheaper than letting the reader discover it.
                Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(
                      AppSpacing.screen, 0, AppSpacing.screen, AppSpacing.xs),
                  child: Text(
                    l10n.bizReportsBranchNote,
                    style: Theme.of(context)
                        .textTheme
                        .bodySmall
                        ?.copyWith(color: AppColors.inkMuted),
                  ),
                ),
                BusinessSection(
                  title: l10n.bizReportsTrend,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
                    child: Column(
                      children: <Widget>[
                        for (final ReportDayRow row in report.series)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 2),
                            child: Row(
                              children: <Widget>[
                                SizedBox(
                                  width: 84,
                                  // «15 ديسمبر», not «12-15»: a month-day pair is a
                                  // number to decode in the middle of an Arabic
                                  // sentence. The year is left out because it is the
                                  // same for every row in a period this short.
                                  child: Text(
                                    row.day.length >= 10
                                        ? businessDate(
                                            l10n, DateTime.parse('${row.day}T00:00:00Z'))
                                        : row.day,
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodySmall
                                        ?.copyWith(color: AppColors.inkMuted),
                                  ),
                                ),
                                Expanded(
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(4),
                                    child: LinearProgressIndicator(
                                      value: report.series.isEmpty
                                          ? 0
                                          : row.count /
                                              report.series
                                                  .map((ReportDayRow r) => r.count)
                                                  .reduce((int a, int b) => a > b ? a : b),
                                      minHeight: 10,
                                      backgroundColor: AppColors.greenTint,
                                      color: AppColors.deepGreen,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.xs),
                                Text('${row.count}'),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _periodChip(String label, int index) {
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: AppSpacing.xs),
      child: ChoiceChip(
        label: Text(label),
        selected: _period == index,
        onSelected: (_) {
          setState(() => _period = index);
          _load();
        },
      ),
    );
  }
}
