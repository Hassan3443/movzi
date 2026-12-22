import 'package:movzi_app/core/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/formatting/cairo_date.dart';
import '../../core/formatting/money_format.dart';
import '../../core/theme/tokens.dart';
import '../../data/repositories/ops_repository.dart';
import '../../data/state/ops_controllers.dart';
import '../../data/state/providers.dart';
import '../../l10n/app_localizations.dart';
import '../shared/movzi_empty_state.dart';
import 'ops_common.dart';
import '../shared/primary_action_button.dart';
import '../shared/responsive_sheet.dart';
import '../shared/section_card.dart';
import '../shared/status_badge.dart';

/// Second looks at decided complaints. Each row carries the decision being
/// appealed beside the reason it is being appealed, because a reviewer who has
/// to open another screen to see what they are reviewing decides on the reason
/// alone.
class OpsAppealsTab extends ConsumerStatefulWidget {
  const OpsAppealsTab({super.key});

  @override
  ConsumerState<OpsAppealsTab> createState() => _OpsAppealsTabState();
}

class _OpsAppealsTabState extends ConsumerState<OpsAppealsTab> {
  final TextEditingController _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  String _statusLabel(AppLocalizations l, String status) {
    switch (status) {
      case 'upheld':
        return l.appealUpheld;
      case 'overturned':
        return l.appealOverturned;
      default:
        return l.appealUnderReview;
    }
  }

  StatusTone _statusTone(String status) {
    switch (status) {
      case 'upheld':
        return StatusTone.neutral;
      case 'overturned':
        return StatusTone.success;
      default:
        return StatusTone.pending;
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l = AppLocalizations.of(context);
    final OpsAppealsState state = ref.watch(opsAppealsProvider);
    final OpsAppealsController ctrl = ref.read(opsAppealsProvider.notifier);

    final int filterIndex = const <String>['open', 'decided', 'all'].indexOf(state.status).clamp(0, 2);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        OpsToolbar(
          controller: _search,
          hint: l.opsAppealsSearch,
          clearTooltip: l.searchClear,
          onSearch: (String value) => ctrl.load(search: value),
          filters: <String>[l.opsAppealsOpenTab, l.opsAppealsDecidedTab, l.opsAppealsAllTab],
          filterIndex: filterIndex,
          onFilter: (int index) =>
              ctrl.load(status: const <String>['open', 'decided', 'all'][index]),
        ),
        Expanded(child: _body(l, state, ctrl)),
      ],
    );
  }

  Widget _body(AppLocalizations l, OpsAppealsState state, OpsAppealsController ctrl) {
    if (state.rows.isEmpty) {
      if (state.loading) {
        return const Center(child: CircularProgressIndicator());
      }
      if (state.error != null) {
        return Center(
          child: MovziEmptyState(
            icon: Icons.cloud_off_rounded,
            title: l.opsAppealsEmptyTitle,
            body: l.opsAppealsEmptyBody,
            actionLabel: l.retry,
            onAction: () => ctrl.load(),
          ),
        );
      }
      return Center(
        child: MovziEmptyState(
          icon: Icons.gavel_outlined,
          title: l.opsAppealsEmptyTitle,
          body: l.opsAppealsEmptyBody,
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(
          AppSpacing.md, 0, AppSpacing.md, AppSpacing.lg),
      itemCount: state.rows.length + 1,
      separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.xs),
      itemBuilder: (BuildContext context, int index) {
        if (index == state.rows.length) {
          final bool wide = MediaQuery.sizeOf(context).width >= AppBreakpoints.wide;
          return OpsPagedFooter(
            shown: state.rows.length,
            total: state.total,
            hasMore: state.hasMore,
            busy: state.loading,
            onMore: ctrl.loadMore,
            pageSize: wide ? ctrl.pageSize : null,
            onPageSize: wide ? (int size) => ctrl.setPageSize(size) : null,
          );
        }
        return _AppealCard(
          row: state.rows[index],
          statusLabel: _statusLabel(l, state.rows[index].status),
          tone: _statusTone(state.rows[index].status),
          onTap: () => _openDecision(context, state.rows[index]),
        );
      },
    );
  }

  Future<void> _openDecision(BuildContext context, OpsAppeal row) async {
    final bool? done = await showSheet<bool>(
      context,
      builder: (BuildContext ctx) => _AppealDecisionSheet(row: row),
    );
    if (done == true) {
      ref.read(opsAppealsProvider.notifier).load();
    }
  }
}

class _AppealCard extends StatelessWidget {
  const _AppealCard({
    required this.row,
    required this.statusLabel,
    required this.tone,
    required this.onTap,
  });

  final OpsAppeal row;
  final String statusLabel;
  final StatusTone tone;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l = AppLocalizations.of(context);
    final TextTheme text = Theme.of(context).textTheme;
    return SectionCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  row.jobId,
                  style: text.titleSmall,
                  textDirection: TextDirection.ltr,
                ),
              ),
              StatusBadge(label: statusLabel, tone: tone, dense: true),
            ],
          ),
          const SizedBox(height: AppSpacing.xxs),
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  '${l.opsAppealAppellant}: ${row.shipper}',
                  style: text.bodySmall,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Text(
                MoneyFormat.egp(row.amount, arabic: l.isArabic),
                style: text.bodySmall?.copyWith(fontWeight: FontWeight.w600),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            '${l.opsAppealReasonLabel}: ${row.reason}',
            style: text.bodyMedium,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          if (row.originalNote != null && row.originalNote!.trim().isNotEmpty) ...<Widget>[
            const SizedBox(height: AppSpacing.xs),
            Text(
              '${l.opsAppealOriginalLabel}: ${row.originalNote}',
              style: text.bodySmall,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
          if (row.createdAt != null) ...<Widget>[
            const SizedBox(height: AppSpacing.xxs),
            Text(
              CairoDate.relative(row.createdAt!, arabic: l.isArabic),
              style: text.bodySmall,
            ),
          ],
        ],
      ),
    );
  }
}

/// Uphold or overturn, with the note that reaches the customer. The settlement
/// only appears on an overturn: keeping a decision that already settled money
/// owes nothing new.
class _AppealDecisionSheet extends ConsumerStatefulWidget {
  const _AppealDecisionSheet({required this.row});

  final OpsAppeal row;

  @override
  ConsumerState<_AppealDecisionSheet> createState() => _AppealDecisionSheetState();
}

class _AppealDecisionSheetState extends ConsumerState<_AppealDecisionSheet> {
  final TextEditingController _note = TextEditingController();
  final TextEditingController _settlement = TextEditingController();
  String _outcome = 'upheld';
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _note.dispose();
    _settlement.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final AppLocalizations l = AppLocalizations.of(context);
    final String note = _note.text.trim();
    if (_outcome == 'overturned' && note.isEmpty) {
      setState(() => _error = l.opsAppealNoteRequired);
      return;
    }
    final int? settlement = _settlement.text.trim().isEmpty
        ? null
        : int.tryParse(_settlement.text.replaceAll(RegExp(r'[^0-9]'), ''));
    if (_settlement.text.trim().isNotEmpty && (settlement == null || settlement <= 0)) {
      setState(() => _error = l.opsAppealSettlementBad);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(opsRepositoryProvider).decideAppeal(
            widget.row.id,
            outcome: _outcome,
            note: note,
            settlementAmount: settlement,
          );
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = error.toString();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l = AppLocalizations.of(context);
    final TextTheme text = Theme.of(context).textTheme;
    final OpsAppeal row = widget.row;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(l.appealTitle, style: text.titleMedium),
            const SizedBox(height: AppSpacing.xxs),
            Text('${row.jobId} · ${row.shipper}', style: text.bodySmall),
            const SizedBox(height: AppSpacing.md),
            SectionCard(
              title: l.opsAppealReasonLabel,
              child: Text(row.reason, style: text.bodyMedium),
            ),
            if (row.originalNote != null && row.originalNote!.trim().isNotEmpty) ...<Widget>[
              const SizedBox(height: AppSpacing.xs),
              SectionCard(
                title: l.opsAppealOriginalLabel,
                child: Text(row.originalNote!, style: text.bodyMedium),
              ),
            ],
            if (row.reviewedByOriginalOperator) ...<Widget>[
              const SizedBox(height: AppSpacing.xs),
              Row(
                children: <Widget>[
                  const Icon(Icons.info_outline_rounded, size: 18),
                  const SizedBox(width: AppSpacing.xxs),
                  Expanded(
                    child: Text(l.opsAppealSelfReview, style: text.bodySmall),
                  ),
                ],
              ),
            ],
            const SizedBox(height: AppSpacing.md),
            Row(
              children: <Widget>[
                Expanded(
                  child: PrimaryActionButton(
                    label: l.opsAppealUphold,
                    tone: _outcome == 'upheld' ? ActionTone.primary : ActionTone.quiet,
                    onPressed: _busy ? null : () => setState(() => _outcome = 'upheld'),
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: PrimaryActionButton(
                    label: l.opsAppealOverturn,
                    tone: _outcome == 'overturned' ? ActionTone.primary : ActionTone.quiet,
                    onPressed: _busy ? null : () => setState(() => _outcome = 'overturned'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: _note,
              maxLines: 3,
              decoration: InputDecoration(
                labelText: l.opsAppealNoteLabel,
                hintText: l.opsAppealNoteHint,
                errorText: _error,
              ),
            ),
            if (_outcome == 'overturned') ...<Widget>[
              const SizedBox(height: AppSpacing.xs),
              Text(l.opsAppealOverturnNote, style: text.bodySmall),
              const SizedBox(height: AppSpacing.xs),
              TextField(
                controller: _settlement,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: l.opsAppealSettlementLabel,
                  hintText: l.opsAppealSettlementHint,
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.md),
            PrimaryActionButton(
              label: l.opsAppealSubmit,
              busy: _busy,
              onPressed: _busy ? null : _submit,
            ),
          ],
        ),
      ),
    );
  }
}
