import 'package:movzi_app/core/material.dart';

import '../shared/wide_page.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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

class PaymentsScreen extends ConsumerWidget {
  const PaymentsScreen({required this.onBook, super.key});
  final VoidCallback onBook;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final bool wide = MediaQuery.sizeOf(context).width >= AppBreakpoints.wide;
    final state = ref.watch(shipperJobsProvider);
    final controller = ref.read(shipperJobsProvider.notifier);
    final completed = state.jobs.where((job) => job.status == JobStatus.completed);
    final int spent = completed.fold<int>(0, (int sum, job) => sum + job.total);
    final int expected = state.jobs
        .where((job) =>
            job.status != JobStatus.completed &&
            job.status != JobStatus.cancelled &&
            job.status != JobStatus.expired &&
            job.status != JobStatus.draft &&
            job.status != JobStatus.quoted)
        .fold<int>(0, (int sum, job) => sum + job.total);
    return Scaffold(
        appBar: AppBar(title: Text(l.walletTitle)),
        // On the page grid: at 1440 the wallet keeps the content width instead
        // of running its rows to both edges.
        body: WidePage(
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
                        action: ElevatedButton(onPressed: onBook, child: Text(l.newMove)))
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
                                    value: '${completed.length}')),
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
                  const SizedBox(height: AppSpacing.md),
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
                                              '${job.paymentMethod == 'cod' ? l.payCash : l.payOnline}'
                                              ' · ${CairoDate.dayOrDate(job.lastActivityAt, arabic: l.isArabic)}',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: text.bodySmall
                                                  ?.copyWith(color: AppColors.inkMuted),
                                            ),
                                          ]),
                                    ),
                                    const SizedBox(width: AppSpacing.sm),
                                    MoveRef(id: job.id),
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
