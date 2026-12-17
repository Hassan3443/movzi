import 'package:movzi_app/core/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/formatting/cairo_date.dart';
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
    final state = ref.watch(shipperJobsProvider);
    final controller = ref.read(shipperJobsProvider.notifier);
    final completed = state.jobs.where((job) => job.status == JobStatus.completed);
    return Scaffold(
        appBar: AppBar(title: Text(l.walletTitle)),
        body: RefreshIndicator(
            onRefresh: controller.refresh,
            child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(AppSpacing.md),
                children: [
                  Text(l.paymentHistory, style: text.headlineMedium),
                  Text(l.paymentHistoryHint, style: text.bodyMedium),
                  const SizedBox(height: AppSpacing.lg),
                  if (state.error != null)
                    ErrorView(
                        message: errorMessage(context, state.error!), onRetry: controller.refresh),
                  if (!state.loadedOnce && state.error == null) const SkeletonList(),
                  for (final job in completed) ...[
                    InkWell(
                        onTap: () => Navigator.of(context).push<void>(
                            MaterialPageRoute<void>(builder: (_) => TrackingScreen(jobId: job.id))),
                        child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              MoneyText(job.total, arabic: l.isArabic, style: text.headlineSmall),
                              Text(job.paymentMethod == 'cod' ? l.payCash : l.payOnline),
                              Wrap(spacing: AppSpacing.sm, children: [
                                MoveRef(id: job.id),
                                Text(CairoDate.dayOrDate(job.lastActivityAt, arabic: l.isArabic),
                                    style: text.bodySmall)
                              ])
                            ]))),
                    const Divider(),
                  ],
                  if (state.loadingMore)
                    const LoadingView()
                  else if (state.hasMore)
                    OutlinedButton(onPressed: controller.loadMore, child: Text(l.moreMoves))
                  else if (completed.isEmpty && state.loadedOnce && state.error == null)
                    EmptyView(
                        title: l.noPayments,
                        body: l.paymentHistoryHint,
                        action: ElevatedButton(onPressed: onBook, child: Text(l.newMove))),
                ])));
  }
}
