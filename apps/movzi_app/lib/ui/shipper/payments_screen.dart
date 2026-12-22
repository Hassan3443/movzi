import 'package:movzi_app/core/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../shared/wide_page.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config/env.dart';
import '../../core/formatting/cairo_date.dart';
import '../../core/formatting/money_format.dart';
import '../../core/theme/tokens.dart';
import '../../data/models/job.dart';
import '../../data/state/jobs_controller.dart';
import '../../l10n/app_localizations.dart';
import '../shared/async_state_view.dart';
import '../shared/date_filter.dart';
import '../shared/movzi_empty_state.dart';
import '../shared/movzi_page_header.dart';
import 'payment_summary_card.dart';
import 'payment_transaction_tile.dart';
import 'tracking_screen.dart';

/// What this customer has paid, grouped by month, with one summary that stays
/// a lifetime total while the list follows the period filter.
class PaymentsScreen extends ConsumerStatefulWidget {
  const PaymentsScreen({required this.onBook, super.key});
  final VoidCallback onBook;

  @override
  ConsumerState<PaymentsScreen> createState() => _PaymentsScreenState();
}

class _PaymentsScreenState extends ConsumerState<PaymentsScreen> {
  DatePeriod _dates = DatePeriod.all;

  bool _inPeriod(Job job) {
    final DateTime now = CairoDate.now;
    final DateTime at = job.lastActivityAt;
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

  String _dateLabel(AppLocalizations l, DatePeriod period) {
    switch (period) {
      case DatePeriod.all:
        return l.dateFilterAll;
      case DatePeriod.today:
        return l.dateFilterToday;
      case DatePeriod.week:
        return l.dateFilterWeek;
      case DatePeriod.month:
        return l.dateFilterMonth;
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l = AppLocalizations.of(context);
    final TextTheme text = Theme.of(context).textTheme;
    final bool wide = MediaQuery.sizeOf(context).width >= AppBreakpoints.wide;
    final JobListState state = ref.watch(shipperJobsProvider);
    final JobListController controller = ref.read(shipperJobsProvider.notifier);

    final List<Job> completedAll = state.jobs
        .where((Job job) => job.status == JobStatus.completed)
        .toList(growable: false);
    final List<Job> completed =
        completedAll.where(_inPeriod).toList(growable: false);
    final int spent = completedAll.fold<int>(0, (int sum, Job job) => sum + job.total);
    final int running = state.jobs
        .where((Job job) =>
            job.status != JobStatus.completed &&
            job.status != JobStatus.cancelled &&
            job.status != JobStatus.expired &&
            job.status != JobStatus.draft &&
            job.status != JobStatus.quoted)
        .fold<int>(0, (int sum, Job job) => sum + job.total);

    // Grouped by month, newest first, so a long history reads as periods
    // rather than one undifferentiated list.
    final List<String> groups = <String>[];
    final Map<String, List<Job>> byMonth = <String, List<Job>>{};
    for (final Job job in completed) {
      final DateTime at = job.lastActivityAt;
      final String key = '${at.year}-${at.month.toString().padLeft(2, '0')}';
      if (!byMonth.containsKey(key)) {
        byMonth[key] = <Job>[];
        groups.add(key);
      }
      byMonth[key]!.add(job);
    }

    final Widget body = ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsetsDirectional.fromSTEB(
          AppSpacing.screen, AppSpacing.sm, AppSpacing.screen, AppSpacing.xl),
      children: <Widget>[
        if (!state.loadedOnce && state.error == null)
          const SkeletonList()
        else if (state.error != null && completedAll.isEmpty)
          Padding(
            padding: EdgeInsets.only(top: MediaQuery.sizeOf(context).height * 0.08),
            child: MovziEmptyState(
              icon: Icons.cloud_off_rounded,
              title: l.errorTitle,
              body: errorMessage(context, state.error!),
              actionLabel: l.retry,
              onAction: controller.refresh,
              tone: AppColors.danger,
            ),
          )
        else if (completedAll.isEmpty)
          Padding(
            padding: EdgeInsets.only(top: MediaQuery.sizeOf(context).height * 0.1),
            child: MovziEmptyState(
              icon: Icons.receipt_long_outlined,
              title: l.noPayments,
              body: l.paymentHistoryHint,
              actionLabel: l.newMove,
              onAction: widget.onBook,
            ),
          )
        else ...<Widget>[
          PaymentSummaryCard(
            label: l.shipperSpentLabel,
            amount: spent,
            hint: l.shipperSpentHint,
            completedLabel: l.shipperCompletedMoves,
            completedValue: '${completedAll.length}',
            runningLabel: l.shipperExpected,
            runningValue: MoneyFormat.egp(running, arabic: l.isArabic),
            arabic: l.isArabic,
          ),
          const SizedBox(height: AppSpacing.lg),
          Row(children: <Widget>[
            // The period filter belongs to the heading it filters. At the far
            // end of the row it sat alone under the summary card's corner, and
            // read as a stray square on the page rather than a control for this
            // list - the one thing on the screen with no label of its own.
            Flexible(
              child: Text(l.paymentHistory,
                  style: text.titleMedium
                      ?.copyWith(fontSize: 18, fontWeight: FontWeight.w700)),
            ),
            const SizedBox(width: AppSpacing.sm),
            DateFilterButton(
              label: _dateLabel(l, _dates),
              active: _dates != DatePeriod.all,
              tooltip: l.dateFilterTooltip,
              onTap: () async {
                final DatePeriod? picked = await showDateFilter(
                  context,
                  current: _dates,
                  title: l.dateFilterTitle,
                  labels: <String>[
                    l.dateFilterAll,
                    l.dateFilterToday,
                    l.dateFilterWeek,
                    l.dateFilterMonth,
                  ],
                  resetLabel: l.dateFilterReset,
                  applyLabel: l.dateFilterApply,
                );
                if (picked != null && mounted) setState(() => _dates = picked);
              },
            ),
          ]),
          const SizedBox(height: AppSpacing.xs),
          if (completed.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
              child: MovziEmptyState(
                icon: Icons.search_off_rounded,
                title: l.searchNoResultsTitle,
                body: l.dateFilterAll,
                actionLabel: l.dateFilterReset,
                onAction: () => setState(() => _dates = DatePeriod.all),
              ),
            ),
          for (final String key in groups) ...<Widget>[
            Padding(
              padding: const EdgeInsetsDirectional.only(top: AppSpacing.md, bottom: AppSpacing.xxs),
              child: Text(
                CairoDate.monthYear(
                  DateTime(int.parse(key.split('-')[0]), int.parse(key.split('-')[1])),
                  arabic: l.isArabic,
                ),
                style: text.labelLarge?.copyWith(color: AppColors.inkMuted),
              ),
            ),
            for (final Job job in byMonth[key]!) ...<Widget>[
              PaymentTransactionTile(
                job: job,
                arabic: l.isArabic,
                dateLabel: CairoDate.dayOrDate(job.lastActivityAt,
                    arabic: l.isArabic, weekday: !wide),
                onTap: () => Navigator.of(context).push<void>(
                  MaterialPageRoute<void>(builder: (_) => TrackingScreen(jobId: job.id)),
                ),
                trailing: job.receiptToken == null
                    ? null
                    : IconButton(
                        tooltip: l.receiptOpen,
                        icon: const Icon(Icons.receipt_long_rounded,
                            size: AppSpacing.iconMd),
                        onPressed: () => launchUrl(
                          Uri.parse('${Env.webBaseUrl}/receipt/${job.receiptToken}'),
                          mode: LaunchMode.externalApplication,
                        ),
                      ),
              ),
              const Divider(height: 1),
            ],
          ],
          if (state.loadingMore)
            const LoadingView()
          else if (state.hasMore)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.sm),
              child: OutlinedButton(onPressed: controller.loadMore, child: Text(l.moreMoves)),
            ),
        ],
      ],
    );

    return Scaffold(
      backgroundColor: AppColors.offWhite,
      body: SafeArea(
        bottom: false,
        child: Column(children: <Widget>[
          MovziPageHeader(title: l.myPayments),
          Expanded(
            child: WidePage(
              maxWidth: AppWide.accountPage,
              child: RefreshIndicator(
                color: AppColors.deepGreen,
                onRefresh: controller.refresh,
                child: body,
              ),
            ),
          ),
        ]),
      ),
    );
  }
}
