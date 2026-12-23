import 'package:movzi_app/core/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/formatting/cairo_date.dart';
import '../../core/theme/tokens.dart';
import '../../data/repositories/ops_repository.dart';
import '../../data/state/ops_controllers.dart';
import '../../data/state/providers.dart';
import '../../l10n/app_localizations.dart';
import '../shared/async_state_view.dart';
import '../shared/bidi.dart';
import '../shared/movzi_empty_state.dart';
import '../shared/status_badge.dart';
import 'ops_common.dart';
import 'ops_review.dart';

/// The drivers waiting to be checked.
class OpsKycTab extends ConsumerStatefulWidget {
  const OpsKycTab({super.key});

  @override
  ConsumerState<OpsKycTab> createState() => _OpsKycTabState();
}

class _OpsKycTabState extends ConsumerState<OpsKycTab> {
  final TextEditingController _search = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _approve(KycSubmission row, List<String> papers) async {
    final AppLocalizations l = AppLocalizations.of(context);
    setState(() => _busy = true);
    try {
      await ref
          .read(opsRepositoryProvider)
          .approveReview(row.driverId, row.submissionId, papers);
      if (!mounted) return;
      ref.read(opsKycProvider.notifier).load();
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l.opsApprovedToast)));
      Navigator.of(context).maybePop();
    } on Object catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(errorMessage(context, error))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _reject(KycSubmission row, String reason, String? paper) async {
    final AppLocalizations l = AppLocalizations.of(context);
    setState(() => _busy = true);
    try {
      await ref.read(opsRepositoryProvider).rejectReview(row.driverId, row.submissionId, reason, paper);
      if (!mounted) return;
      ref.read(opsKycProvider.notifier).load();
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l.opsRejectedToast)));
      Navigator.of(context).maybePop();
    } on Object catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(errorMessage(context, error))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _open(KycSubmission row) {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => OpsReviewScreen(
          submission: row,
          busy: () => _busy,
          onApprove: (List<String> papers) => _approve(row, papers),
          onReject: (String reason, String? paper) => _reject(row, reason, paper),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l = AppLocalizations.of(context);
    final bool wide = MediaQuery.sizeOf(context).width >= AppBreakpoints.medium;
    final OpsKycState queue = ref.watch(opsKycProvider);
    final OpsKycController ctrl = ref.read(opsKycProvider.notifier);

    // Filtered and searched on the server, so the count is the queue's own and
    // not the count of the page the phone happens to hold.
    final Widget body;
    if (queue.rows.isEmpty && queue.loading) {
      body = const Center(child: CircularProgressIndicator());
    } else if (queue.rows.isEmpty && queue.error != null) {
      body = ListView(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: ErrorView(
              message: errorMessage(context, queue.error!),
              onRetry: () => ctrl.load(),
            ),
          ),
        ],
      );
    } else {

              final List<KycSubmission> rows = queue.rows;
              final int pending = queue.total;
              body = ListView(
                padding: const EdgeInsets.only(bottom: AppSpacing.xl),
                children: <Widget>[
                  OpsQueueHeader(
                    title: l.opsKycTitle,
                    // "pending" only when the pending filter is on; otherwise the
                    // number is how many requests this view holds.
                    count: queue.filter == 1
                        ? l.opsPendingCount('$pending')
                        : l.opsRequestsCount('$pending'),
                  ),
                  if (rows.isEmpty)
                    Padding(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      child: MovziEmptyState(
                        icon: Icons.verified_user_outlined,
                        title: queue.search.isEmpty && queue.filter == 0
                            ? l.opsEmptyKyc
                            : l.opsEmptySearch,
                        body: l.opsEmptySearchBody,
                      ),
                    )
                  else
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
                      child: wide
                          ? OpsTable(
                              columns: <OpsColumn>[
                                OpsColumn(l.opsColDriver, 3),
                                OpsColumn(l.opsColPhone, 3),
                                OpsColumn(l.opsColVehicle, 2),
                                OpsColumn(l.opsColPlate, 2),
                                OpsColumn(l.opsColSubmitted, 3),
                                OpsColumn(l.opsColState, 2),
                                OpsColumn(l.opsColAction, 2, align: TextAlign.end),
                              ],
                              rows: <List<Widget>>[
                                for (final KycSubmission row in rows)
                                  <Widget>[
                                    Text(row.name,
                                        maxLines: 1, overflow: TextOverflow.ellipsis),
                                    Text(isolateLtr(row.phone),
                                        maxLines: 1, overflow: TextOverflow.ellipsis),
                                    Text(opsVehicleName(row.vehicleCode, arabic: l.isArabic)),
                                    Text(isolateValue(row.plate),
                                        maxLines: 1, overflow: TextOverflow.ellipsis),
                                    Text(CairoDate.dateTime(row.submittedAt,
                                        arabic: l.isArabic)),
                                    _statusBadge(l, row.status),
                                    TextButton(
                                      onPressed: () => _open(row),
                                      child: Text(l.opsReviewRequest),
                                    ),
                                  ],
                              ],
                              onRowTap: (int index) => _open(rows[index]),
                            )
                          : Column(
                              children: <Widget>[
                                for (final KycSubmission row in rows)
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                                    child: OpsQueueCard(
                                      onTap: () => _open(row),
                                      child: _card(l, row),
                                    ),
                                  ),
                              ],
                            ),
                    ),
                ],
              );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        OpsToolbar(
          controller: _search,
          hint: l.opsSearchKyc,
          clearTooltip: l.searchClear,
          onSearch: (String value) => ctrl.load(search: value),
          filters: <String>[
            l.opsFilterAll,
            l.opsFilterPending,
            l.opsFilterApproved,
            l.opsFilterRejected,
          ],
          filterIndex: queue.filter,
          onFilter: (int index) => ctrl.load(filter: index),
        ),
        Expanded(
          child: Column(
            children: <Widget>[
              Expanded(child: body),
              OpsPagedFooter(
                shown: queue.rows.length,
                total: queue.total,
                hasMore: queue.hasMore,
                busy: queue.loading,
                onMore: ctrl.loadMore,
                pageSize: wide ? ctrl.pageSize : null,
                onPageSize: wide ? (int size) => ctrl.setPageSize(size) : null,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _card(AppLocalizations l, KycSubmission row) {
    final TextTheme text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text(row.name,
                  style: text.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis),
            ),
            _statusBadge(l, row.status),
          ],
        ),
        const SizedBox(height: AppSpacing.xxs),
        // Separate fields, not one mixed-direction sentence: a phone number, a
        // vehicle and a plate in one line reorder each other.
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.xxs,
          children: <Widget>[
            _Fact(icon: Icons.phone_iphone_rounded, text: isolateLtr(row.phone)),
            _Fact(
                icon: Icons.local_shipping_outlined,
                text: opsVehicleName(row.vehicleCode, arabic: l.isArabic)),
            _Fact(icon: Icons.pin_outlined, text: isolateValue(row.plate)),
          ],
        ),
        const SizedBox(height: AppSpacing.xxs),
        Text(
          l.opsSubmittedAt(CairoDate.dateTime(row.submittedAt, arabic: l.isArabic)),
          style: text.labelSmall?.copyWith(color: AppColors.inkMuted),
        ),
        const SizedBox(height: AppSpacing.xs),
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: TextButton.icon(
            onPressed: () => _open(row),
            icon: const Icon(Icons.arrow_forward_rounded, size: 16),
            label: Text(l.opsReviewRequest),
          ),
        ),
      ],
    );
  }

  Widget _statusBadge(AppLocalizations l, String status) {
    final (String label, StatusTone tone) = switch (status) {
      'approved' => (l.opsFilterApproved, StatusTone.success),
      'rejected' => (l.opsFilterRejected, StatusTone.danger),
      'submitted' => (l.opsFilterPending, StatusTone.pending),
      _ => (status, StatusTone.neutral),
    };
    return StatusBadge(label: label, tone: tone, dense: true);
  }
}

class _Fact extends StatelessWidget {
  const _Fact({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Icon(icon, size: 14, color: AppColors.inkMuted),
        const SizedBox(width: 2),
        Text(text,
            style: Theme.of(context)
                .textTheme
                .labelSmall
                ?.copyWith(color: AppColors.inkMuted)),
      ],
    );
  }
}
