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
import '../shared/bidi.dart';
import '../shared/job_status_labels.dart';
import '../../data/models/job.dart';
import '../shared/job_card.dart';
import '../shared/wide_page.dart';
import '../shared/money_text.dart';
import '../shared/movzi_empty_state.dart';
import '../shared/primary_action_button.dart';
import '../shared/responsive_sheet.dart';
import '../shared/section_card.dart';
import '../shared/status_badge.dart';
import 'ops_common.dart';

/// Complaints and disputes, as a case queue: what it is about, who is in it,
/// what it is worth, and one way in.
class OpsDisputesTab extends ConsumerStatefulWidget {
  const OpsDisputesTab({super.key});

  @override
  ConsumerState<OpsDisputesTab> createState() => _OpsDisputesTabState();
}

class _OpsDisputesTabState extends ConsumerState<OpsDisputesTab> {
  final TextEditingController _search = TextEditingController();
  String? _selected;
  bool _busy = false;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _resolve(DisputeRow row) async {
    final AppLocalizations l = AppLocalizations.of(context);
    final (String, String)? answer = await showDialog<(String, String)>(
      context: context,
      builder: (BuildContext context) => _ResolveDisputeDialog(jobId: row.jobId),
    );
    if (answer == null || !mounted) return;
    setState(() => _busy = true);
    try {
      await ref
          .read(opsRepositoryProvider)
          .resolveDispute(row.jobId, outcome: answer.$1, note: answer.$2);
      if (!mounted) return;
      ref.read(opsDisputesProvider.notifier).load();
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l.opsDisputeResolveToast)));
      Navigator.of(context).maybePop();
    } on Object catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(errorMessage(context, error))));
      // A closed case means someone else decided it: re-read the queue rather
      // than leaving a stale card that can be resolved twice.
      ref.read(opsDisputesProvider.notifier).load();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _open(DisputeRow row) {
    setState(() => _selected = row.jobId);
    final bool wide = MediaQuery.sizeOf(context).width >= AppBreakpoints.medium;
    final Widget detail = _DisputeDetail(
      row: row,
      busy: _busy,
      onResolve: () {
        Navigator.of(context).pop();
        _resolve(row);
      },
    );
    // The queue keeps the whole window - a six-column table in a 400-point strip
    // wraps every cell to one character - and the case opens over it: a centred
    // dialog on a desk, a sheet on a phone.
    if (wide) {
      // The case is a workspace, not a popup: a reviewer reads the complaint, the
      // evidence from both sides and the decision together, and a 720-point dialog
      // forced all three into one narrow column. It opens as its own page on the
      // grid, wide enough for the evidence to sit side by side.
      final AppLocalizations l = AppLocalizations.of(context);
      Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (BuildContext _) => Scaffold(
            appBar: AppBar(
              title: Text(l.opsComplaintReviewTitle(
                  row.reference ?? row.shipmentReference ?? row.jobId)),
            ),
            body: SafeArea(
              child: WidePage(
                maxWidth: AppWide.shell,
                child: detail,
              ),
            ),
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
    final OpsDisputesState queue = ref.watch(opsDisputesProvider);
    final OpsDisputesController ctrl = ref.read(opsDisputesProvider.notifier);

    // A desk filters on the server: the search and the state filter both go to
    // the queue itself, so the count is the queue's, not this page's.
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
              final List<DisputeRow> rows = queue.rows;
              final int open = queue.total;
              final DisputeRow? selected = rows
                  .where((DisputeRow row) => row.jobId == _selected)
                  .firstOrNull;
              final Widget list = ListView(
                padding: const EdgeInsets.only(bottom: AppSpacing.xl),
                children: <Widget>[
                  OpsQueueHeader(
                    title: l.opsDisputesTitle,
                    count: l.opsOpenCount('$open'),
                  ),
                  // Whose cases: everyone's, mine, or nobody's. Under the heading,
                  // because it narrows the list the heading counts.
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                        AppSpacing.screen, 0, AppSpacing.screen, AppSpacing.xs),
                    child: Wrap(
                      spacing: AppSpacing.xs,
                      children: <Widget>[
                        for (final (String value, String label) in <(String, String)>[
                          ('all', l.opsFilterAll),
                          ('mine', l.opsFilterMine),
                          ('unassigned', l.opsFilterUnassigned),
                        ])
                          ChoiceChip(
                            label: Text(label),
                            selected: queue.mine == value,
                            onSelected: (_) => ctrl.load(mine: value),
                          ),
                      ],
                    ),
                  ),
                  if (rows.isEmpty)
                    Padding(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      child: MovziEmptyState(
                        icon: Icons.gavel_rounded,
                        title: queue.search.isEmpty && queue.filter == 0
                            ? l.opsEmptyDisputes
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
                                OpsColumn(l.opsColCustomer, 2),
                                OpsColumn(l.opsColDriver, 2),
                                OpsColumn(l.opsColDate, 2),
                                OpsColumn(l.opsColState, 2),
                                OpsColumn(l.opsColAction, 2, align: TextAlign.end),
                              ],
                              rows: <List<Widget>>[
                                for (final DisputeRow row in rows)
                                  <Widget>[
                                    MoveRef(id: row.jobId),
                                    Text(row.shipper ?? '—',
                                        maxLines: 1, overflow: TextOverflow.ellipsis),
                                    Text(row.driver ?? '—',
                                        maxLines: 1, overflow: TextOverflow.ellipsis),
                                    Text(row.raisedAt == null
                                        ? '—'
                                        : CairoDate.dayOrDate(row.raisedAt!,
                                            arabic: l.isArabic)),
                                    _status(l, row),
                                    TextButton(
                                      onPressed: () => _open(row),
                                      child: Text(l.opsReviewComplaint),
                                    ),
                                  ],
                              ],
                              selectedIndex:
                                  rows.indexWhere((DisputeRow r) => r.jobId == _selected),
                              onRowTap: (int index) => _open(rows[index]),
                            )
                          : Column(
                              children: <Widget>[
                                for (final DisputeRow row in rows)
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                                    child: OpsQueueCard(
                                      onTap: () => _open(row),
                                      selected: row.jobId == _selected,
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
          hint: l.opsSearchDisputes,
          clearTooltip: l.searchClear,
          onSearch: (String value) => ctrl.load(search: value),
          filters: <String>[l.opsFilterAll, l.opsFilterOpen, l.opsFilterResolved],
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

  Widget _status(AppLocalizations l, DisputeRow row) => StatusBadge(
        label: row.open ? l.opsFilterOpen : l.opsFilterResolved,
        tone: row.open ? StatusTone.pending : StatusTone.success,
        dense: true,
      );

  Widget _card(AppLocalizations l, DisputeRow row) {
    final TextTheme text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text(l.opsComplaintKind,
                  style: text.labelMedium?.copyWith(color: AppColors.inkMuted)),
            ),
            _status(l, row),
          ],
        ),
        const SizedBox(height: AppSpacing.xxs),
        Row(
          children: <Widget>[
            MoveRef(id: row.jobId),
            const SizedBox(width: AppSpacing.xs),
            if (row.raisedAt != null)
              Text(CairoDate.dayOrDate(row.raisedAt!, arabic: l.isArabic),
                  style: text.labelSmall?.copyWith(color: AppColors.inkMuted)),
          ],
        ),
        const SizedBox(height: AppSpacing.xxs),
        Text(row.reason,
            style: text.bodyMedium, maxLines: 3, overflow: TextOverflow.ellipsis),
        const SizedBox(height: AppSpacing.xs),
        Wrap(
          spacing: AppSpacing.md,
          runSpacing: AppSpacing.xxs,
          children: <Widget>[
            Text('${l.opsColCustomer}: ${row.shipper ?? '—'}',
                style: text.labelSmall?.copyWith(color: AppColors.inkMuted)),
            Text('${l.opsColDriver}: ${row.driver ?? '—'}',
                style: text.labelSmall?.copyWith(color: AppColors.inkMuted)),
            Text(
                '${l.opsMoveValue}: ${MoneyFormat.egp(row.amount, arabic: l.isArabic)}',
                style: text.labelSmall?.copyWith(color: AppColors.inkMuted)),
            if (row.photos.isNotEmpty)
              Text(l.opsEvidenceCount('${row.photos.length}'),
                  style: text.labelSmall?.copyWith(color: AppColors.inkMuted)),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: TextButton.icon(
            onPressed: () => _open(row),
            icon: const Icon(Icons.arrow_forward_rounded, size: 16),
            label: Text(l.opsReviewComplaint),
          ),
        ),
      ],
    );
  }
}

/// The case, in full: the sentence, the evidence, both parties, what the move
/// was worth, and what a previous decision promised.
class _DisputeDetail extends ConsumerWidget {
  const _DisputeDetail({
    required this.row,
    required this.busy,
    required this.onResolve,
    this.embedded = false,
  });

  final DisputeRow row;
  final bool busy;
  final VoidCallback onResolve;
  final bool embedded;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l = AppLocalizations.of(context);
    final TextTheme text = Theme.of(context).textTheme;
    final String origin = ref.watch(apiClientProvider).origin;
    return ListView(
      shrinkWrap: embedded,
      physics: embedded ? const NeverScrollableScrollPhysics() : null,
      padding: embedded ? EdgeInsets.zero : const EdgeInsets.all(AppSpacing.md),
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  // The case number the customer reads out, not the row id. The move
                  // it is about sits under it, because the two are different numbers
                  // and a reviewer on the phone needs both.
                  Text(
                      l.opsComplaintReviewTitle(
                          (row.reference ?? MoveRef.shortRef(row.jobId)).toUpperCase()),
                      style: text.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
                  if (row.shipmentReference != null)
                    Text(
                      l.opsCaseMoveRef(row.shipmentReference!),
                      style: text.bodySmall?.copyWith(color: AppColors.inkMuted),
                    ),
                ],
              ),
            ),
            StatusBadge(
              label: row.open ? l.opsFilterOpen : l.opsFilterResolved,
              tone: row.open ? StatusTone.pending : StatusTone.success,
              dense: true,
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        SectionCard(
          title: l.opsDisputeReasonLabel,
          child: Text(row.reason, style: text.bodyMedium),
        ),
        const SizedBox(height: AppSpacing.sm),
        SectionCard(
          child: Column(
            children: <Widget>[
              // The move itself, before the people on it: a reviewer reading a
              // complaint needs to know which route it is about.
              if (row.route.trim().isNotEmpty)
                DetailRow(label: l.opsCaseRoute, value: row.route),
              DetailRow(
                label: l.opsCaseMoveState,
                value: jobStatusLabel(l, jobStatusFromWire(row.status)),
              ),
              DetailRow(label: l.opsColCustomer, value: row.shipper ?? '—'),
              DetailRow(label: l.opsColDriver, value: row.driver ?? '—'),
              DetailRow(
                label: l.opsMoveValue,
                value: MoneyFormat.egp(row.amount, arabic: l.isArabic),
              ),
              if (row.raisedAt != null)
                DetailRow(
                  label: l.opsSubmittedLabel,
                  value: CairoDate.dateTime(row.raisedAt!, arabic: l.isArabic),
                ),
              // Who holds the case. "Nobody" is said out loud: a queue where the
              // unassigned rows look the same as the held ones is how a case waits
              // for a week with everyone assuming someone has it.
              DetailRow(
                label: l.opsCaseAssignedTo,
                value: row.reviewer ?? l.opsCaseUnassigned,
              ),
            ],
          ),
        ),
        if (row.infoRequest != null) ...<Widget>[
          const SizedBox(height: AppSpacing.sm),
          SectionCard(
            title: l.opsCaseInfoRequested,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(row.infoRequest!.body, style: text.bodyMedium),
                if (row.infoRequest!.requestedAt != null)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.xxs),
                    child: Text(
                      CairoDate.dateTime(row.infoRequest!.requestedAt!, arabic: l.isArabic),
                      style: text.bodySmall?.copyWith(color: AppColors.inkMuted),
                    ),
                  ),
                const SizedBox(height: AppSpacing.xs),
                Text(l.opsCaseWaitingOnCustomer,
                    style: text.bodySmall?.copyWith(color: AppColors.inkMuted)),
              ],
            ),
          ),
        ],
        if (row.open && row.infoRequest == null) ...<Widget>[
          const SizedBox(height: AppSpacing.sm),
          OutlinedButton.icon(
            onPressed: busy
                ? null
                : () {
                    _askJobId = row.jobId;
                    _askForInfo(context, ref);
                  },
            icon: const Icon(Icons.help_outline_rounded, size: AppSpacing.iconSm),
            label: Text(l.opsCaseRequestInfo),
          ),
        ],
        if (row.photos.isNotEmpty) ...<Widget>[
          const SizedBox(height: AppSpacing.sm),
          SectionCard(
            title: l.opsDisputePhotos,
            child: Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: <Widget>[
                for (final String photo in row.photos)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                    child: Image.network(
                      '$origin$photo',
                      width: 96,
                      height: 72,
                      fit: BoxFit.cover,
                      errorBuilder: (BuildContext context, Object error, StackTrace? stack) =>
                          Container(
                        width: 96,
                        height: 72,
                        color: AppColors.greenTint,
                        alignment: Alignment.center,
                        child: Text(l.opsPaperUnavailable,
                            style: text.labelSmall
                                ?.copyWith(color: AppColors.inkMuted, fontSize: 10)),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
        if (row.evidence != null) ...<Widget>[
          const SizedBox(height: AppSpacing.sm),
          _EvidenceSection(row: row, origin: origin),
        ],
        if (row.timeline.isNotEmpty) ...<Widget>[
          const SizedBox(height: AppSpacing.sm),
          SectionCard(
            title: l.opsTimelineTitle,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                for (final DisputeEvent event in row.timeline)
                  if (_eventLabel(l, event.type) != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          const Icon(Icons.circle,
                              size: 6, color: AppColors.inkMuted),
                          const SizedBox(width: AppSpacing.xs),
                          Expanded(
                            child: Text(_eventLabel(l, event.type)!,
                                style: text.bodyMedium),
                          ),
                          if (event.at != null)
                            Text(
                              CairoDate.dateTime(event.at!, arabic: l.isArabic),
                              style: text.bodySmall
                                  ?.copyWith(color: AppColors.inkMuted),
                            ),
                        ],
                      ),
                    ),
              ],
            ),
          ),
        ],
        if (!row.open) ...<Widget>[
          const SizedBox(height: AppSpacing.sm),
          SectionCard(
            title: l.opsDisputeOutcome,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(_outcomeLabel(l, row.outcome),
                    style: text.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                if (row.note != null && row.note!.trim().isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.xxs),
                    child: Text(row.note!, style: text.bodyMedium),
                  ),
                if (row.hasSettlement)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.xxs),
                    child: Text(
                      l.opsSettlementLine(
                        MoneyFormat.egp(row.settlementAmount!, arabic: l.isArabic),
                        _paidToLabel(l, row.settlementPaidTo),
                      ),
                      style: text.bodySmall?.copyWith(color: AppColors.inkMuted),
                    ),
                  ),
              ],
            ),
          ),
        ],
        if (row.open) ...<Widget>[
          const SizedBox(height: AppSpacing.md),
          PrimaryActionButton(
            label: l.opsDisputeResolve,
            icon: Icons.gavel_rounded,
            busy: busy,
            onPressed: onResolve,
          ),
        ],
      ],
    );
  }

  static String _outcomeLabel(AppLocalizations l, String? outcome) => switch (outcome) {
        'upheld_shipper' => l.opsOutcomeShipper,
        'upheld_driver' => l.opsOutcomeDriver,
        'split' => l.opsOutcomeSplit,
        'no_action' => l.opsOutcomeNone,
        _ => outcome ?? '—',
      };

  static String _paidToLabel(AppLocalizations l, String? paidTo) => switch (paidTo) {
        'shipper' => l.opsColCustomer,
        'driver' => l.opsColDriver,
        _ => paidTo ?? '—',
      };
}

/// The decision: what was decided, and the sentence both sides read.
class _ResolveDisputeDialog extends StatefulWidget {
  const _ResolveDisputeDialog({required this.jobId});

  final String jobId;

  @override
  State<_ResolveDisputeDialog> createState() => _ResolveDisputeDialogState();
}

class _ResolveDisputeDialogState extends State<_ResolveDisputeDialog> {
  final TextEditingController _note = TextEditingController();
  String? _outcome;
  String? _error;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l = AppLocalizations.of(context);
    final TextTheme text = Theme.of(context).textTheme;
    final List<(String, String)> outcomes = <(String, String)>[
      ('upheld_shipper', l.opsOutcomeShipper),
      ('upheld_driver', l.opsOutcomeDriver),
      ('split', l.opsOutcomeSplit),
      ('no_action', l.opsOutcomeNone),
    ];
    return AlertDialog(
      title: Text(l.opsDisputeResolve),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            for (final (String value, String label) in outcomes)
              RadioListTile<String>(
                value: value,
                groupValue: _outcome,
                contentPadding: EdgeInsets.zero,
                title: Text(label),
                // What each decision does to the money, under the words for it. A
                // reviewer should not have to remember which outcome moves cash, and
                // the customer is told the same thing on his side.
                subtitle: Text(
                  switch (value) {
                    'upheld_shipper' => l.opsOutcomeShipperHint,
                    'upheld_driver' => l.opsOutcomeDriverHint,
                    'split' => l.opsOutcomeSplitHint,
                    _ => l.opsOutcomeNoneHint,
                  },
                  style: text.bodySmall?.copyWith(color: AppColors.inkMuted),
                ),
                onChanged: (String? picked) => setState(() => _outcome = picked),
              ),
            const SizedBox(height: AppSpacing.xs),
            TextField(
              controller: _note,
              maxLines: 3,
              decoration: InputDecoration(
                labelText: l.opsDisputeOutcomeHint,
                errorText: _error,
              ),
            ),
            const SizedBox(height: AppSpacing.xxs),
            Text(l.opsDisputeNoteBothSides, style: text.labelSmall),
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(l.cancel)),
        FilledButton(
          onPressed: () {
            final String note = _note.text.trim();
            if (_outcome == null) {
              setState(() => _error = l.opsPickOutcome);
              return;
            }
            if (note.length < 3) {
              setState(() => _error = l.opsReasonRequired);
              return;
            }
            Navigator.of(context).pop((_outcome!, note));
          },
          child: Text(l.confirm),
        ),
      ],
    );
  }
}

/// The recorded events the case timeline shows, in the reviewer's words. An event
/// type this build does not know is left out rather than printed as an identifier.
String? _eventLabel(AppLocalizations l, String type) => switch (type) {
      'created' || 'booked' => l.evCreated,
      'accepted' || 'bid' => l.evAccepted,
      'dispatched' => l.evDispatched,
      'at_dropoff_recorded' || 'at_dropoff_replayed' => l.evAtDropoff,
      'pod_otp_verified' => l.evOtp,
      'delivered' => l.evDelivered,
      'completed' => l.evCompleted,
      'cancelled' || 'cancelled_with_parent' => l.evCancelled,
      'dispute_raised' || 'dispute_opened' => l.evDisputeRaised,
      'dispute_resolved' => l.evDisputeResolved,
      'shipper_confirmed' => l.evShipperConfirmed,
      'returned' => l.evReturned,
      _ => null,
    };

String? _cashLabel(AppLocalizations l, DisputeEvidence evidence) {
  final String? status = evidence.cashStatus;
  if (status == null) return null;
  final String amount = MoneyFormat.egp(
    evidence.cashCollected ?? evidence.cashAmount ?? 0,
    arabic: l.isArabic,
  );
  return switch (status) {
    'collected' => l.opsCashCollected(amount),
    'partial' => l.opsCashPartial(amount),
    'refused' => l.opsCashRefused,
    'wrong_amount' => l.opsCashWrong,
    _ => null,
  };
}

/// What the driver photographed at pickup and at the door, beside the complaint's
/// own photos. Missing evidence is stated as missing: a job with no pickup record
/// is not a job where the driver refused to photograph the goods.
class _EvidenceSection extends StatefulWidget {
  const _EvidenceSection({required this.row, required this.origin});

  final DisputeRow row;
  final String origin;

  @override
  State<_EvidenceSection> createState() => _EvidenceSectionState();
}

class _EvidenceSectionState extends State<_EvidenceSection> {
  /// Which set the phone is showing. A desk sees all three at once; a phone has
  /// one column, so the sets are tabs rather than a stack - the spec asks for
  /// labelled tabs on mobile, and a stack put the driver's photos and the
  /// customer's a scroll apart.
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final DisputeRow row = widget.row;
    final String origin = widget.origin;
    final AppLocalizations l = AppLocalizations.of(context);
    final TextTheme text = Theme.of(context).textTheme;
    final DisputeEvidence evidence = row.evidence!;
    final String? cash = _cashLabel(l, evidence);
    return SectionCard(
      title: l.opsEvidenceTitle,
      // On a desk the case is read as a comparison: what the driver photographed
      // on one side, what the customer sent on the other, at the same size. Stacked
      // in one column, the reviewer scrolled the customer's photos out of sight to
      // look at the driver's and had to hold the first set in his head.
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final bool wide = constraints.maxWidth >= AppBreakpoints.medium;
          final Widget driverSide = Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              if (wide) ...<Widget>[
                Text(l.opsEvidenceDriverSide, style: text.titleSmall),
                const SizedBox(height: AppSpacing.xs),
              ],
              _EvidenceGroup(
                label: l.opsEvidenceBefore,
                set: evidence.beforeLoading,
                origin: origin,
                at: evidence.beforeLoading.at == null
                    ? null
                    : CairoDate.dateTime(evidence.beforeLoading.at!,
                        arabic: l.isArabic),
              ),
              const SizedBox(height: AppSpacing.sm),
              _EvidenceGroup(
                label: l.opsEvidenceAfter,
                set: evidence.afterDelivery,
                origin: origin,
                at: evidence.afterDelivery.at == null
                    ? null
                    : CairoDate.dateTime(evidence.afterDelivery.at!,
                        arabic: l.isArabic),
              ),
            ],
          );
          final Widget customerSide = Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              if (wide) ...<Widget>[
                Text(l.opsEvidenceCustomerSide, style: text.titleSmall),
                const SizedBox(height: AppSpacing.xs),
              ],
              Text(l.opsDisputePhotos, style: text.bodyMedium),
              const SizedBox(height: AppSpacing.xxs),
              if (row.photos.isEmpty)
                Text(
                  l.opsEvidenceNone,
                  style: text.bodySmall?.copyWith(color: AppColors.inkMuted),
                )
              else
                _Thumbs(paths: row.photos, origin: origin),
            ],
          );
          return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (wide)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(child: driverSide),
                const SizedBox(width: AppSpacing.lg),
                Expanded(child: customerSide),
              ],
            )
          else ...<Widget>[
            SegmentedButton<int>(
              showSelectedIcon: false,
              segments: <ButtonSegment<int>>[
                ButtonSegment<int>(value: 0, label: Text(l.opsEvidenceBefore)),
                ButtonSegment<int>(value: 1, label: Text(l.opsEvidenceAfter)),
                ButtonSegment<int>(
                    value: 2, label: Text(l.opsDisputePhotos)),
              ],
              selected: <int>{_tab},
              onSelectionChanged: (Set<int> next) =>
                  setState(() => _tab = next.first),
            ),
            const SizedBox(height: AppSpacing.sm),
            if (_tab == 0)
              _EvidenceGroup(
                label: l.opsEvidenceBefore,
                showLabel: false,
                set: evidence.beforeLoading,
                origin: origin,
                at: evidence.beforeLoading.at == null
                    ? null
                    : CairoDate.dateTime(evidence.beforeLoading.at!,
                        arabic: l.isArabic),
              )
            else if (_tab == 1)
              _EvidenceGroup(
                label: l.opsEvidenceAfter,
                showLabel: false,
                set: evidence.afterDelivery,
                origin: origin,
                at: evidence.afterDelivery.at == null
                    ? null
                    : CairoDate.dateTime(evidence.afterDelivery.at!,
                        arabic: l.isArabic),
              )
            else ...<Widget>[
              Text(l.opsDisputePhotos, style: text.bodyMedium),
              const SizedBox(height: AppSpacing.xxs),
              if (row.photos.isEmpty)
                Text(
                  l.opsEvidenceNone,
                  style: text.bodySmall?.copyWith(color: AppColors.inkMuted),
                )
              else
                _Thumbs(paths: row.photos, origin: origin),
            ],
          ],
          const Divider(height: AppSpacing.md),
          // The two facts the signature does not prove: whether the code was
          // verified, and whether the money was taken.
          Row(
            children: <Widget>[
              Icon(
                evidence.codeVerified == true
                    ? Icons.check_circle_rounded
                    : Icons.remove_circle_outline,
                size: 16,
                color: evidence.codeVerified == true
                    ? AppColors.success
                    : AppColors.inkMuted,
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  evidence.codeVerified == null
                      ? l.opsEvidenceCodeMissing
                      : evidence.codeVerified!
                          ? l.opsEvidenceCodeOk
                          : l.opsEvidenceCodeMissing,
                  style: text.bodySmall,
                ),
              ),
            ],
          ),
          if (cash != null)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.xxs),
              child: Row(
                children: <Widget>[
                  const Icon(Icons.payments_outlined, size: 16, color: AppColors.inkMuted),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(child: Text(cash, style: text.bodySmall)),
                ],
              ),
            ),
          if (evidence.signature != null) ...<Widget>[
            const SizedBox(height: AppSpacing.sm),
            Text(l.opsEvidenceSignature, style: text.bodyMedium),
            const SizedBox(height: AppSpacing.xxs),
            _Thumbs(paths: <String>[evidence.signature!], origin: origin),
          ],
        ],
          );
        },
      ),
    );
  }
}

class _EvidenceGroup extends StatelessWidget {
  const _EvidenceGroup({
    required this.label,
    required this.set,
    required this.origin,
    this.at,
    this.showLabel = true,
  });

  final String label;
  final DisputeEvidenceSet set;
  final String origin;
  final String? at;

  /// False when a tab above already names the set: the same words twice in a row
  /// is a heading the reader has just read.
  final bool showLabel;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l = AppLocalizations.of(context);
    final TextTheme text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        // The time sits under its own label. Pushed to the far end of the row it
        // drifted away from the set it belongs to, and in a half-width column on a
        // desk it landed nearer the other side's evidence than its own.
        if (showLabel) Text(label, style: text.bodyMedium),
        if (at != null)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.xxs),
            child:
                Text(at!, style: text.bodySmall?.copyWith(color: AppColors.inkMuted)),
          ),
        const SizedBox(height: AppSpacing.xxs),
        if (!set.captured)
          Text(
            l.opsEvidenceNotCaptured,
            style: text.bodySmall?.copyWith(color: AppColors.inkMuted),
          )
        else if (set.photos.isEmpty)
          Text(
            l.opsEvidenceNone,
            style: text.bodySmall?.copyWith(color: AppColors.inkMuted),
          )
        else
          _Thumbs(paths: set.photos, origin: origin),
      ],
    );
  }
}

class _Thumbs extends StatelessWidget {
  const _Thumbs({required this.paths, required this.origin});

  final List<String> paths;
  final String origin;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l = AppLocalizations.of(context);
    final TextTheme text = Theme.of(context).textTheme;
    return Wrap(
      spacing: AppSpacing.xs,
      runSpacing: AppSpacing.xs,
      children: <Widget>[
        for (final String photo in paths)
          ClipRRect(
            borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
            child: Image.network(
              '$origin$photo',
              width: 96,
              height: 72,
              fit: BoxFit.cover,
              errorBuilder: (BuildContext context, Object error, StackTrace? stack) =>
                  Container(
                width: 96,
                height: 72,
                color: AppColors.greenTint,
                alignment: Alignment.center,
                child: Text(l.opsPaperUnavailable,
                    style: text.labelSmall?.copyWith(color: AppColors.inkMuted, fontSize: 10)),
              ),
            ),
          ),
      ],
    );
  }
}

/// Ops asking the customer a question about this case (decision 9).
///
/// The question is written here, reaches the customer in the app, and puts the case
/// into a waiting-on-customer state. Nothing about the complaint is rewritten: the
/// question and the answer are added beside it.
Future<void> _askForInfo(BuildContext context, WidgetRef ref) async {
  final AppLocalizations l = AppLocalizations.of(context);
  final String? question = await showDialog<String>(
    context: context,
    builder: (BuildContext context) => const _AskForInfoDialog(),
  );
  if (question == null || question.trim().length < 5) return;
  try {
    await ref.read(opsRepositoryProvider).requestInfo(_askJobId!, question.trim());
    ref.read(opsDisputesProvider.notifier).load();
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l.opsCaseRequestInfoSent)));
    }
  } on Object catch (error) {
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(errorMessage(context, error))));
    }
  }
}

/// The job the open dialog is about. Set by the detail view before it asks, because
/// the dialog is built outside the row's own scope.
String? _askJobId;

class _AskForInfoDialog extends StatefulWidget {
  const _AskForInfoDialog();

  @override
  State<_AskForInfoDialog> createState() => _AskForInfoDialogState();
}

class _AskForInfoDialogState extends State<_AskForInfoDialog> {
  final TextEditingController _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l = AppLocalizations.of(context);
    final TextTheme text = Theme.of(context).textTheme;
    return AlertDialog(
      title: Text(l.opsCaseRequestInfo, textAlign: TextAlign.center),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(l.opsCaseRequestInfoHint,
              style: text.bodySmall?.copyWith(color: AppColors.inkMuted)),
          const SizedBox(height: AppSpacing.sm),
          TextField(
            controller: _text,
            minLines: 3,
            maxLines: 5,
            autofocus: true,
            decoration: InputDecoration(labelText: l.complaintInfoFieldLabel),
          ),
        ],
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_text.text),
          child: Text(l.opsCaseRequestInfoSend),
        ),
      ],
    );
  }
}
