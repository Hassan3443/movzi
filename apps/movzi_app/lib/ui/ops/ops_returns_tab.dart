import 'package:movzi_app/core/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/formatting/cairo_date.dart';
import '../../core/formatting/money_format.dart';
import '../../core/theme/tokens.dart';
import '../../data/repositories/ops_repository.dart';
import '../../data/state/ops_controllers.dart';
import '../../data/state/providers.dart';
import '../../l10n/app_localizations.dart';
import '../shared/async_state_view.dart';
import '../shared/job_card.dart';
import '../shared/movzi_empty_state.dart';
import '../shared/primary_action_button.dart';
import '../shared/responsive_sheet.dart';
import '../shared/section_card.dart';
import '../shared/status_badge.dart';
import 'ops_common.dart';

/// Goods that have to go back to where they came from.
///
/// A return exists only because the van was loaded: the queue is built from the
/// server's own `return_required`, which is set from a recorded pickup, not from
/// a payout that happens to be positive. Two cancelled moves worth the same
/// money are two different situations, and only one of them has a load in a van.
class OpsReturnsTab extends ConsumerStatefulWidget {
  const OpsReturnsTab({super.key});

  @override
  ConsumerState<OpsReturnsTab> createState() => _OpsReturnsTabState();
}

class _OpsReturnsTabState extends ConsumerState<OpsReturnsTab> {
  final TextEditingController _search = TextEditingController();
  String? _selected;
  bool _busy = false;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _record(ReturnRow row) async {
    final AppLocalizations l = AppLocalizations.of(context);
    final TextEditingController receiver = TextEditingController();
    final TextEditingController note = TextEditingController();
    final bool? go = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: Text(l.opsRecordReturn),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(l.opsRecordReturnBody,
                  style: Theme.of(ctx).textTheme.bodySmall),
              const SizedBox(height: AppSpacing.sm),
              TextField(
                controller: receiver,
                decoration: InputDecoration(labelText: l.opsReturnReceiver),
              ),
              const SizedBox(height: AppSpacing.xs),
              TextField(
                controller: note,
                maxLines: 2,
                decoration: InputDecoration(labelText: l.opsReturnNote),
              ),
            ],
          ),
        ),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text(l.cancel)),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(l.opsRecordReturn),
          ),
        ],
      ),
    );
    if (go != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await ref.read(opsRepositoryProvider).recordReturn(
            row.id,
            receiver: receiver.text,
            note: note.text,
          );
      if (!mounted) return;
      ref.read(opsReturnsProvider.notifier).load();
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l.opsReturnRecorded)));
    } on Object catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(errorMessage(context, error))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _open(ReturnRow row) {
    setState(() => _selected = row.id);
    final bool wide = MediaQuery.sizeOf(context).width >= AppBreakpoints.medium;
    final Widget detail = _ReturnDetail(
      row: row,
      busy: _busy,
      onRecord: () {
        Navigator.of(context).pop();
        _record(row);
      },
    );
    if (wide) {
      showDialog<void>(
        context: context,
        builder: (BuildContext dialog) => Dialog(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720, maxHeight: 640),
            child: detail,
          ),
        ),
      );
      return;
    }
    showSheet<void>(
      context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (BuildContext sheet) => detail,
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l = AppLocalizations.of(context);
    final bool wide = MediaQuery.sizeOf(context).width >= AppBreakpoints.medium;
    final OpsReturnsState board = ref.watch(opsReturnsProvider);
    final OpsReturnsController ctrl = ref.read(opsReturnsProvider.notifier);

    // The board is paged, filtered and searched on the server; the waiting and
    // returned counts beside the title are the whole board's.
    final Widget body;
    if (board.rows.isEmpty && board.loading) {
      body = const Center(child: CircularProgressIndicator());
    } else if (board.rows.isEmpty && board.error != null) {
      body = ListView(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: ErrorView(
              message: errorMessage(context, board.error!),
              onRetry: () => ctrl.load(),
            ),
          ),
        ],
      );
    } else {

              final List<ReturnRow> rows = board.rows;
              final ReturnRow? selected =
                  rows.where((ReturnRow row) => row.id == _selected).firstOrNull;
              final Widget list = ListView(
                padding: const EdgeInsets.only(bottom: AppSpacing.xl),
                children: <Widget>[
                  OpsQueueHeader(
                    title: l.opsReturnsTitle,
                    count: l.opsReturnCounts('${board.open}', '${board.closed}'),
                  ),
                  if (rows.isEmpty)
                    Padding(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      child: MovziEmptyState(
                        icon: Icons.keyboard_return_rounded,
                        title: board.search.isEmpty && board.filter == 0
                            ? l.opsEmptyReturns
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
                                OpsColumn(l.opsColMove, 2),
                                OpsColumn(l.opsColDriver, 2),
                                OpsColumn(l.opsColReturnDest, 3),
                                OpsColumn(l.opsColCancelled, 2),
                                OpsColumn(l.opsColOutstanding, 2),
                                OpsColumn(l.opsColCompensation, 2),
                                OpsColumn(l.opsColState, 2),
                              ],
                              rows: <List<Widget>>[
                                for (final ReturnRow row in rows)
                                  <Widget>[
                                    MoveRef(id: row.id),
                                    Text(row.driverName ?? '—',
                                        maxLines: 1, overflow: TextOverflow.ellipsis),
                                    Text(row.pickupAddress ?? '—',
                                        maxLines: 1, overflow: TextOverflow.ellipsis),
                                    Text(row.cancelledAt == null
                                        ? '—'
                                        : CairoDate.dayOrDate(row.cancelledAt!,
                                            arabic: l.isArabic)),
                                    Text(_outstanding(l, row)),
                                    Text(MoneyFormat.egp(row.compensation,
                                        arabic: l.isArabic)),
                                    _status(l, row),
                                  ],
                              ],
                              selectedIndex:
                                  rows.indexWhere((ReturnRow r) => r.id == _selected),
                              onRowTap: (int index) => _open(rows[index]),
                            )
                          : Column(
                              children: <Widget>[
                                for (final ReturnRow row in rows)
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                                    child: OpsQueueCard(
                                      onTap: () => _open(row),
                                      selected: row.id == _selected,
                                      child: _card(l, row),
                                    ),
                                  ),
                              ],
                            ),
                    ),
                ],
              );

              body = list;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        OpsToolbar(
          controller: _search,
          hint: l.opsSearchReturns,
          clearTooltip: l.searchClear,
          onSearch: (String value) => ctrl.load(search: value),
          filters: <String>[l.opsFilterAll, l.opsFilterWaiting, l.opsFilterReturned],
          filterIndex: board.filter,
          onFilter: (int index) => ctrl.load(filter: index),
        ),
        Expanded(
          child: Column(
            children: <Widget>[
              Expanded(child: body),
              OpsPagedFooter(
                shown: board.rows.length,
                total: board.total,
                hasMore: board.hasMore,
                busy: board.loading,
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

  Widget _status(AppLocalizations l, ReturnRow row) => StatusBadge(
        label: row.open ? l.opsReturnWaiting : l.opsReturnDone,
        tone: row.open ? StatusTone.pending : StatusTone.success,
        dense: true,
      );

  String _outstanding(AppLocalizations l, ReturnRow row) {
    final DateTime? from = row.cancelledAt;
    if (from == null) return '—';
    return CairoDate.relative(from, arabic: l.isArabic);
  }

  Widget _card(AppLocalizations l, ReturnRow row) {
    final TextTheme text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            MoveRef(id: row.id),
            const Spacer(),
            _status(l, row),
          ],
        ),
        const SizedBox(height: AppSpacing.xxs),
        Text(row.pickupAddress ?? '—',
            style: text.bodyMedium, maxLines: 2, overflow: TextOverflow.ellipsis),
        const SizedBox(height: AppSpacing.xxs),
        Wrap(
          spacing: AppSpacing.md,
          runSpacing: AppSpacing.xxs,
          children: <Widget>[
            if (row.driverName != null)
              Text('${l.opsColDriver}: ${row.driverName}',
                  style: text.labelSmall?.copyWith(color: AppColors.inkMuted)),
            Text('${l.opsColCancelled}: ${_outstanding(l, row)}',
                style: text.labelSmall?.copyWith(color: AppColors.inkMuted)),
            if (row.compensation > 0)
              Text(
                  '${l.opsColCompensation}: ${MoneyFormat.egp(row.compensation, arabic: l.isArabic)}',
                  style: text.labelSmall?.copyWith(color: AppColors.inkMuted)),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: TextButton.icon(
            onPressed: () => _open(row),
            icon: const Icon(Icons.arrow_forward_rounded, size: 16),
            label: Text(l.opsReturnDetails),
          ),
        ),
      ],
    );
  }
}

/// One return, with the three addresses that matter and the money attached to
/// the cancellation, and the one action that closes it.
class _ReturnDetail extends StatelessWidget {
  const _ReturnDetail({
    required this.row,
    required this.busy,
    required this.onRecord,
    this.embedded = false,
  });

  final ReturnRow row;
  final bool busy;
  final VoidCallback onRecord;
  final bool embedded;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l = AppLocalizations.of(context);
    final TextTheme text = Theme.of(context).textTheme;
    return ListView(
      shrinkWrap: embedded,
      physics: embedded ? const NeverScrollableScrollPhysics() : null,
      padding: embedded ? EdgeInsets.zero : const EdgeInsets.all(AppSpacing.md),
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text(l.opsReturnDetailTitle(MoveRef.shortRef(row.id).toUpperCase()),
                  style: text.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
            ),
            // The badge and the state panel have to agree. A case cancelled
            // before the van was loaded used to read «في انتظار الإرجاع» at the
            // top and «مفيش رجوع» underneath, which is two answers to one question.
            StatusBadge(
              label: row.returnedAt != null
                  ? l.opsReturnDone
                  : row.pickedUpAt != null
                      ? l.opsReturnWaiting
                      : l.opsReturnBadgeNone,
              tone: row.returnedAt != null
                  ? StatusTone.success
                  : row.pickedUpAt != null
                      ? StatusTone.pending
                      : StatusTone.neutral,
              dense: true,
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        // Where the goods actually are, said in one line. The badge above only
        // knows open or done; a cancellation before pickup is neither a return
        // waiting to happen nor a failure, and the reviewer needs that difference
        // before he reads a single figure.
        SectionCard(
          title: l.opsReturnStateTitle,
          child: Row(
            children: <Widget>[
              Icon(
                row.returnedAt != null
                    ? Icons.check_circle_rounded
                    : row.pickedUpAt != null
                        ? Icons.local_shipping_outlined
                        : Icons.info_outline_rounded,
                size: 18,
                color: row.returnedAt != null
                    ? AppColors.success
                    : row.pickedUpAt != null
                        ? AppColors.warning
                        : AppColors.inkMuted,
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  row.returnedAt != null
                      ? l.opsReturnStateReturned
                      : row.pickedUpAt != null
                          ? l.opsReturnStateHeld
                          : l.opsReturnStateNotPicked,
                  style: text.bodyMedium?.copyWith(
                    color: AppColors.ink,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        SectionCard(
          title: l.opsReturnRoute,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              DetailRow(label: l.pickupLabelShort, value: row.pickupAddress ?? '—'),
              DetailRow(label: l.dropoffLabelShort, value: row.dropoffAddress ?? '—'),
              DetailRow(label: l.opsColDriver, value: row.driverName ?? '—'),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        SectionCard(
          title: l.opsReturnMoney,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              DetailRow(
                label: l.opsCancelCharge,
                value: MoneyFormat.egp(row.charge, arabic: l.isArabic),
              ),
              DetailRow(
                label: l.compensationRow,
                value: MoneyFormat.egp(row.compensation, arabic: l.isArabic),
                emphasized: true,
              ),
              DetailRow(label: l.opsCompensationState, value: _compState(l, row.compensationStatus)),
              DetailRow(
                label: l.opsPlatformFee,
                value: MoneyFormat.egp(row.platformFee, arabic: l.isArabic),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        SectionCard(
          title: l.opsReturnTimeline,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              if (row.pickedUpAt != null)
                DetailRow(
                  label: l.opsPickedUp,
                  value: CairoDate.dateTime(row.pickedUpAt!, arabic: l.isArabic),
                ),
              if (row.cancelledAt != null)
                DetailRow(
                  label: l.opsCancelledAt,
                  value: CairoDate.dateTime(row.cancelledAt!, arabic: l.isArabic),
                ),
              if (row.returnedAt != null)
                DetailRow(
                  label: l.opsReturnedAt,
                  value: CairoDate.dateTime(row.returnedAt!, arabic: l.isArabic),
                ),
              if (row.receiver != null)
                DetailRow(label: l.opsReturnReceiver, value: row.receiver!),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        // The photo the return was recorded with, when there is one. A return with
        // no photo says so rather than showing an empty box.
        SectionCard(
          title: l.opsReturnProof,
          child: row.proof == null || row.proof!.trim().isEmpty
              ? Text(
                  l.opsReturnProofMissing,
                  style: text.bodySmall?.copyWith(color: AppColors.inkMuted),
                )
              : ClipRRect(
                  borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                  child: Image.network(
                    row.proof!,
                    width: 120,
                    height: 90,
                    fit: BoxFit.cover,
                    errorBuilder:
                        (BuildContext context, Object error, StackTrace? stack) => Container(
                      width: 120,
                      height: 90,
                      color: AppColors.greenTint,
                      alignment: Alignment.center,
                      child: Text(l.opsPaperUnavailable,
                          style: text.labelSmall?.copyWith(color: AppColors.inkMuted)),
                    ),
                  ),
                ),
        ),
        if (row.open) ...<Widget>[
          const SizedBox(height: AppSpacing.md),
          PrimaryActionButton(
            label: l.opsRecordReturn,
            icon: Icons.check_rounded,
            busy: busy,
            onPressed: onRecord,
          ),
        ],
      ],
    );
  }

  static String _compState(AppLocalizations l, String state) => switch (state) {
        'owed' => l.opsCompOwed,
        'collected' => l.opsCompCollected,
        _ => l.opsCompNotDue,
      };
}
