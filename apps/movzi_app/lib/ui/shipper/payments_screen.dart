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
import '../shared/money_text.dart';
import '../shared/job_card.dart';
import 'tracking_screen.dart';

class PaymentsScreen extends ConsumerStatefulWidget {
  const PaymentsScreen({required this.onBook, super.key});
  final VoidCallback onBook;

  @override
  ConsumerState<PaymentsScreen> createState() => _PaymentsScreenState();
}

class _PaymentsScreenState extends ConsumerState<PaymentsScreen> {
  /// Page 11 asks for a month and year filter: a year of payments is not a list
  /// anyone reads to the end. Null means every month.
  String? _monthKey;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final bool wide = MediaQuery.sizeOf(context).width >= AppBreakpoints.wide;
    final bool narrow = MediaQuery.sizeOf(context).width < AppBreakpoints.narrow;
    final state = ref.watch(shipperJobsProvider);
    final controller = ref.read(shipperJobsProvider.notifier);
    final List<Job> completedAll =
        state.jobs.where((job) => job.status == JobStatus.completed).toList(growable: false);
    // The months that actually have payments, newest first, so the filter never
    // offers an empty page.
    final List<String> months = <String>{
      for (final Job job in completedAll)
        '${job.lastActivityAt.year}-${job.lastActivityAt.month.toString().padLeft(2, '0')}',
    }.toList()
      ..sort((String a, String b) => b.compareTo(a));
    String monthLabel(String key) {
      final List<String> parts = key.split('-');
      final DateTime at = DateTime(int.parse(parts[0]), int.parse(parts[1]));
      return CairoDate.monthYear(at, arabic: l.isArabic);
    }

    final List<Job> completed = _monthKey == null
        ? completedAll
        : completedAll
            .where((Job job) =>
                '${job.lastActivityAt.year}-${job.lastActivityAt.month.toString().padLeft(2, '0')}' ==
                _monthKey)
            .toList(growable: false);
    // The card is a total, so it stays a total: the month filter below changes
    // which payments are listed, never what was spent. A total that moves when
    // you filter is not a total, and a card where one number follows the filter
    // and the other does not is worse than either.
    final int spent = completedAll.fold<int>(0, (int sum, job) => sum + job.total);
    final int expected = state.jobs
        .where((job) =>
            job.status != JobStatus.completed &&
            job.status != JobStatus.cancelled &&
            job.status != JobStatus.expired &&
            job.status != JobStatus.draft &&
            job.status != JobStatus.quoted)
        .fold<int>(0, (int sum, job) => sum + job.total);
    return Scaffold(
        appBar: AppBar(title: Text(l.myPayments)),
        // On the page grid: at 1440 the wallet keeps the content width instead
        // of running its rows to both edges.
        body: WidePage(
          maxWidth: AppWide.accountPage,
            child: RefreshIndicator(
            onRefresh: controller.refresh,
            child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(AppSpacing.md),
                children: [
                  // With nothing completed the empty state is the hero: a hero
                  // reading zero above an empty list says nothing twice.
                  if (completed.isEmpty && state.loadedOnce && state.error == null)
                    EmptyView(
                        title: l.noPayments,
                        body: l.paymentHistoryHint,
                        action: ElevatedButton(onPressed: widget.onBook, child: Text(l.newMove)))
                  else ...[
                  // One hero. A shipper does not hold a balance in this app, so
                  // the number that leads the screen is what they have actually
                  // spent, with the moves still running stated beside it rather
                  // than left to be discovered in the list below.
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: BoxDecoration(
                      color: AppColors.deepGreen,
                      borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        // A number needs its subject spelled out above it: the
                        // label names what was spent and on what, at a size that
                        // survives the deep ground.
                        Text(l.shipperSpentLabel,
                            style: text.titleSmall?.copyWith(color: AppColors.onDark)),
                        const SizedBox(height: AppSpacing.xxs),
                        FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              MoneyFormat.egp(spent, arabic: l.isArabic),
                              style: text.displayMedium?.copyWith(color: AppColors.onDark),
                            )),
                        const SizedBox(height: AppSpacing.xxs),
                        Text(l.shipperSpentHint,
                            style: text.bodySmall?.copyWith(color: AppColors.onDarkMuted)),
                        const SizedBox(height: AppSpacing.md),
                        // A count and an amount are not a pair: each column
                        // names its own unit, and a hairline keeps the eye from
                        // reading the two numbers as one statement.
                        IntrinsicHeight(
                          child: Row(children: <Widget>[
                            Expanded(
                                child: _Stat(
                                    label: l.shipperCompletedMoves,
                                    value: '${completedAll.length}')),
                            const VerticalDivider(
                                color: AppColors.onDarkMuted,
                                width: AppSpacing.lg,
                                thickness: AppSpacing.hairline),
                            Expanded(
                                child: _Stat(
                                    label: l.shipperExpected,
                                    value: MoneyFormat.egp(expected, arabic: l.isArabic))),
                          ]),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Text(l.paymentHistory, style: text.titleMedium),
                  const SizedBox(height: AppSpacing.xxs),
                  Text(l.paymentHistoryHint, style: text.bodySmall),
                  const SizedBox(height: AppSpacing.sm),
                  // A month row rather than a menu: the same pattern as the
                  // status chips on the moves list, one tap, and the chosen
                  // period stays visible while the list is read.
                  if (completedAll.isNotEmpty)
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: <Widget>[
                          ChoiceChip(
                            label: Text(l.dateFilterAll),
                            selected: _monthKey == null,
                            onSelected: (_) => setState(() => _monthKey = null),
                          ),
                          for (final String key in months)
                            Padding(
                              padding: const EdgeInsetsDirectional.only(start: AppSpacing.xs),
                              child: ChoiceChip(
                                label: Text(monthLabel(key)),
                                selected: _monthKey == key,
                                onSelected: (_) => setState(() => _monthKey = key),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                  if (state.error != null)
                    ErrorView(
                        message: errorMessage(context, state.error!), onRetry: controller.refresh),
                  if (!state.loadedOnce && state.error == null) const SkeletonList(),
                  // One row per payment, read right to left: what it cost, how it
                  // was paid, then which move it was and when. Stacked, the row
                  // left half the screen empty and the date drifted into the middle.
                  for (final job in completed) ...[
                    InkWell(
                        onTap: () => Navigator.of(context).push<void>(
                            MaterialPageRoute<void>(builder: (_) => TrackingScreen(jobId: job.id))),
                        child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
                            child: wide
                                // A table row: the amount, then how and when it
                                // was paid, then the move. Each column keeps its
                                // place down the list instead of the ref drifting
                                // to the far edge with an empty middle.
                                ? Row(children: <Widget>[
                                    SizedBox(
                                      width: AppWide.moneyColumn,
                                      child: MoneyText(job.total,
                                          arabic: l.isArabic, style: text.headlineSmall),
                                    ),
                                    Expanded(
                                      child: Text(
                                        '${job.paymentMethod == 'cod' ? l.payCash : l.payOnline}'
                                        ' · ${CairoDate.dayOrDate(job.lastActivityAt, arabic: l.isArabic)}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style:
                                            text.bodySmall?.copyWith(color: AppColors.inkMuted),
                                      ),
                                    ),
                                    MoveRef(id: job.id),
                                  ])
                                : Row(children: <Widget>[
                                    Expanded(
                                      child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: <Widget>[
                                            MoneyText(job.total,
                                                arabic: l.isArabic, style: text.headlineSmall),
                                            const SizedBox(height: AppSpacing.xxs),
                                            // Method and date share the line under the
                                            // amount, so a long Arabic date cannot push
                                            // the row wider than the screen.
                                            Text(
                                              // At a narrow width the method gives up its
                                              // sentence, not the date: «كاش» and
                                              // «إلكتروني» leave room for the day, the
                                              // month and the hour, which are the facts.
                                              '${job.paymentMethod == 'cod' ? (narrow ? l.payCashShort : l.payCash) : (narrow ? l.payOnlineShort : l.payOnline)}'
                                              ' · ${CairoDate.dayOrDate(job.lastActivityAt, arabic: l.isArabic, weekday: !narrow)}',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: text.bodySmall
                                                  ?.copyWith(color: AppColors.inkMuted),
                                            ),
                                          ]),
                                    ),
                                    const SizedBox(width: AppSpacing.sm),
                                    MoveRef(id: job.id),
                                    // The receipt is a page the shipper can send on, so
                                    // it opens in the browser rather than as a file in
                                    // the app: he can forward the link or save it as a
                                    // PDF from the print command.
                                    if (job.trackingToken != null)
                                      IconButton(
                                        tooltip: l.receiptOpen,
                                        icon: const Icon(Icons.receipt_long_rounded,
                                            size: AppSpacing.iconMd),
                                        onPressed: () => launchUrl(
                                          Uri.parse('${Env.webBaseUrl}/receipt/${job.trackingToken}'),
                                          mode: LaunchMode.externalApplication,
                                        ),
                                      ),
                                  ]))),
                    const Divider(),
                  ],
                  if (state.loadingMore)
                    const LoadingView()
                  else if (state.hasMore)
                    OutlinedButton(onPressed: controller.loadMore, child: Text(l.moreMoves)),
                ]))));
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});
  final String label;
  final String value;
  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
      Text(label, style: text.bodySmall?.copyWith(color: AppColors.onDarkMuted)),
      const SizedBox(height: AppSpacing.xxs),
      Text(value, style: text.titleMedium?.copyWith(color: AppColors.onDark)),
    ]);
  }
}
