import 'package:movzi_app/core/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/formatting/cairo_date.dart';
import '../../core/formatting/money_format.dart';
import '../../core/theme/tokens.dart';
import '../../data/models/wallet.dart';
import '../../data/state/driver_controller.dart';
import '../../data/state/providers.dart';
import '../../l10n/app_localizations.dart';
import '../shared/async_state_view.dart';
import '../shared/bidi.dart';
import '../shared/date_filter.dart';
import '../shared/money_text.dart';
import '../shared/movzi_empty_state.dart';
import '../shared/move_status_tabs.dart';
import '../shared/offline_banner.dart';
import '../shared/primary_action_button.dart';
import '../shared/section_card.dart';
import '../shared/status_badge.dart';
import '../shared/wide_page.dart';
import 'widgets/wallet_panels.dart';
import '../shared/job_card.dart';

/// The driver's money, in the order a driver asks about it: what can leave
/// today, what is already on its way, what is cash in his own pocket, and what
/// he owes. The old screen put six numbers in one card and called the top one
/// "balance", which read as money he could withdraw twice.
class WalletScreen extends ConsumerStatefulWidget {
  const WalletScreen({super.key});

  @override
  ConsumerState<WalletScreen> createState() => _WalletScreenState();
}

class _WalletScreenState extends ConsumerState<WalletScreen> {
  bool _hidden = false;
  int _tab = 0;
  // A statement shows everything until it is filtered: opening on «this month»
  // hid older movements behind a control the driver had not touched.
  DatePeriod _period = DatePeriod.all;
  bool _requesting = false;

  void _reload() {
    ref.invalidate(walletProvider);
    ref.invalidate(payoutsProvider);
    ref.invalidate(earningsProvider);
    ref.invalidate(todayEarningsProvider);
  }

  bool _inPeriod(DateTime at) {
    final DateTime cairo = CairoDate.toCairo(at.toUtc());
    final DateTime now = CairoDate.toCairo(CairoDate.now.toUtc());
    final DateTime midnight = DateTime.utc(now.year, now.month, now.day);
    return switch (_period) {
      DatePeriod.all => true,
      DatePeriod.today => !cairo.isBefore(midnight),
      DatePeriod.week => !cairo.isBefore(midnight.subtract(const Duration(days: 6))),
      DatePeriod.month => cairo.year == now.year && cairo.month == now.month,
    };
  }

  String _periodLabel(AppLocalizations l10n) => switch (_period) {
        DatePeriod.all => l10n.dateFilterAll,
        DatePeriod.today => l10n.dateFilterToday,
        DatePeriod.week => l10n.dateFilterWeek,
        DatePeriod.month => l10n.dateFilterMonth,
      };

  Future<void> _openFilter(AppLocalizations l10n) async {
    final DatePeriod? picked = await showDateFilter(
      context,
      current: _period,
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
    if (picked != null && mounted) setState(() => _period = picked);
  }

  Future<void> _withdraw(AppLocalizations l10n, PayoutInfo info) async {
    if (_requesting) return;
    setState(() => _requesting = true);
    final bool sent = await showPayoutSheet(
      context,
      info: info,
      onSubmit: (String channel, String destination) async {
        try {
          await ref.read(driverRepositoryProvider).requestPayout(
                channel: channel,
                destination: destination,
              );
          _reload();
          return true;
        } on Object {
          return false;
        }
      },
    );
    if (!mounted) return;
    setState(() => _requesting = false);
    if (sent) _reload();
  }

  Future<void> _settleCommission(AppLocalizations l10n, int owed) async {
    final TextEditingController amount = TextEditingController(text: '$owed');
    String method = 'cash';
    final bool? sent = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext ctx, StateSetter update) => AlertDialog(
          title: Text(l10n.commissionSettleTitle),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(l10n.commissionSettleBody,
                  style: Theme.of(ctx).textTheme.bodySmall),
              const SizedBox(height: AppSpacing.sm),
              TextField(
                controller: amount,
                keyboardType: TextInputType.number,
                textDirection: TextDirection.ltr,
                decoration: InputDecoration(labelText: l10n.commissionAmount),
              ),
              const SizedBox(height: AppSpacing.xs),
              SegmentedButton<String>(
                segments: <ButtonSegment<String>>[
                  ButtonSegment<String>(value: 'cash', label: Text(l10n.commissionCash)),
                  ButtonSegment<String>(value: 'bank', label: Text(l10n.commissionTransfer)),
                ],
                selected: <String>{method},
                onSelectionChanged: (Set<String> value) => update(() => method = value.first),
              ),
            ],
          ),
          actions: <Widget>[
            TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text(l10n.cancel)),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: Text(l10n.confirm),
            ),
          ],
        ),
      ),
    );
    if (sent != true || !mounted) return;
    final int? parsed = int.tryParse(amount.text.trim());
    try {
      await ref.read(driverRepositoryProvider).requestRemittance(
            amount: parsed == null || parsed <= 0 ? owed : parsed,
            method: method,
          );
      _reload();
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.commissionSent)));
    } on Object catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(errorMessage(context, error))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final AsyncValue<Wallet> walletAsync = ref.watch(walletProvider);
    final AsyncValue<PayoutInfo> payoutsAsync = ref.watch(payoutsProvider);
    final AsyncValue<Earnings> earningsAsync = ref.watch(earningsProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.walletTitle),
        actions: <Widget>[
          IconButton(
            onPressed: _reload,
            icon: const Icon(Icons.refresh_rounded),
            tooltip: l10n.retry,
          ),
        ],
      ),
      body: RefreshIndicator(
        color: AppColors.deepGreen,
        onRefresh: () async {
          _reload();
          await ref.read(walletProvider.future).then<void>((_) {}, onError: (Object _) {});
        },
        child: WidePage(
          padding: EdgeInsets.zero,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.screen,
              AppSpacing.xs,
              AppSpacing.screen,
              AppSpacing.navBarHeight + AppSpacing.md,
            ),
            children: <Widget>[
              const OfflineBanner(),
              AsyncStateView<Wallet>(
                value: walletAsync,
                onRetry: _reload,
                builder: (BuildContext context, Wallet wallet) {
                  final PayoutInfo? info = payoutsAsync.valueOrNull;
                  final int available = info?.availableToWithdraw ??
                      (wallet.balance - wallet.pendingPayout);
                  final PayoutRequest? open = info?.requests
                      .where((PayoutRequest r) => r.isOpen)
                      .firstOrNull;
                  final int cashCollected = (earningsAsync.valueOrNull?.rows ??
                          const <EarningsRow>[])
                      .where((EarningsRow row) => row.paymentMethod == 'cod')
                      .fold<int>(0, (int sum, EarningsRow row) => sum + row.payout);

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      WalletBalanceCard(
                        balance: wallet.balance,
                        pendingPayout: wallet.pendingPayout,
                        commissionOwed: wallet.commissionOwed,
                        availableToWithdraw: available,
                        arabic: l10n.isArabic,
                        hidden: _hidden,
                        onToggleHidden: () => setState(() => _hidden = !_hidden),
                        payoutEnabled: (info?.available ?? true) && open == null,
                        pendingRequestStatus: open == null
                            ? (info?.unavailableReason ?? l10n.payoutUnavailable)
                            : l10n.payoutOpenRequest(
                                MoneyFormat.egp(open.amount, arabic: l10n.isArabic)),
                        onWithdraw: info == null ? null : () => _withdraw(l10n, info),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      CashCommissionCard(
                        cashCollected: cashCollected,
                        commissionOwed: wallet.commissionOwed,
                        arabic: l10n.isArabic,
                        hidden: _hidden,
                        periodLabel: _periodLabel(l10n),
                        onSettle: () => _settleCommission(l10n, wallet.commissionOwed),
                      ),
                      if (info != null && info.requests.isNotEmpty) ...<Widget>[
                        const SizedBox(height: AppSpacing.md),
                        for (final PayoutRequest request in info.requests.take(3))
                          Padding(
                            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                            child: PendingPayoutCard(request: request, arabic: l10n.isArabic),
                          ),
                      ],
                      const SizedBox(height: AppSpacing.md),
                      MoveStatusTabs(
                        labels: <String>[l10n.statementTab, l10n.earningsTab],
                        index: _tab,
                        onChanged: (int index) => setState(() => _tab = index),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      if (_tab == 0) ...<Widget>[
                        _statement(context, wallet, l10n, theme),
                      ] else ...<Widget>[
                        _earnings(context, earningsAsync, l10n, theme),
                      ],
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _statement(
      BuildContext context, Wallet wallet, AppLocalizations l10n, ThemeData theme) {
    final List<WalletEntry> entries =
        wallet.entries.where((WalletEntry entry) => _inPeriod(entry.at)).toList(growable: false);
    // A row with no channel came from a ledger that only ever had the wallet, so
    // it belongs there. Cash rows are the fare collected at the door and the
    // commission owed on it; nothing else in the ledger uses the cash channel.
    final List<WalletEntry> walletRows =
        entries.where((WalletEntry e) => e.channel != 'cash').toList(growable: false);
    final List<WalletEntry> cashRows =
        entries.where((WalletEntry e) => e.channel == 'cash').toList(growable: false);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            DateFilterButton(
              label: _periodLabel(l10n),
              active: _period != DatePeriod.all,
              tooltip: l10n.dateFilterTooltip,
              onTap: () => _openFilter(l10n),
            ),
            const SizedBox(width: AppSpacing.xs),
            Expanded(
              child: Text(
                l10n.entryCount('${entries.length}'),
                style: theme.textTheme.bodySmall?.copyWith(color: AppColors.inkMuted),
              ),
            ),
          ],
        ),
        if (entries.isEmpty)
          MovziEmptyState(
            icon: Icons.receipt_long_outlined,
            title: l10n.walletEmpty,
            body: l10n.walletEmptyBody,
          )
        else ...<Widget>[
          // Two ledgers, because a driver has two questions and one list answered
          // neither: what is in my wallet, and what do I still owe on cash. Mixed
          // together the rows summed to a number that was not the balance - the
          // cash fares never touch the wallet - so each column now closes on its
          // own total.
          if (walletRows.isNotEmpty)
            _StatementSection(
              title: l10n.statementWalletSection,
              note: l10n.statementWalletNote,
              totalLabel: l10n.statementWalletTotal,
              total: wallet.balance,
              arabic: l10n.isArabic,
              hidden: _hidden,
              rows: walletRows,
            ),
          if (cashRows.isNotEmpty) ...<Widget>[
            const SizedBox(height: AppSpacing.md),
            _StatementSection(
              title: l10n.statementCashSection,
              note: l10n.statementCashNote,
              totalLabel: l10n.statementCashNet,
              // Cash payout entries are already net of platform commission.
              total: cashRows.where((e) => e.kind != WalletEntryKind.cashCommissionOwed &&
                  e.kind != WalletEntryKind.commission)
                  .fold<int>(0, (sum, e) => sum + e.driverAmount),
              arabic: l10n.isArabic,
              hidden: _hidden,
              rows: cashRows,
            ),
          ],
        ],
      ],
    );
  }

  Widget _earnings(
      BuildContext context, AsyncValue<Earnings> earningsAsync, AppLocalizations l10n, ThemeData theme) {
    final EarningsPeriod period = ref.watch(earningsPeriodProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SegmentedButton<EarningsPeriod>(
          segments: <ButtonSegment<EarningsPeriod>>[
            ButtonSegment<EarningsPeriod>(
                value: EarningsPeriod.today, label: Text(l10n.earningsToday)),
            ButtonSegment<EarningsPeriod>(
                value: EarningsPeriod.week, label: Text(l10n.earningsWeek)),
            ButtonSegment<EarningsPeriod>(
                value: EarningsPeriod.month, label: Text(l10n.earningsMonth)),
          ],
          selected: <EarningsPeriod>{period},
          onSelectionChanged: (Set<EarningsPeriod> value) =>
              ref.read(earningsPeriodProvider.notifier).state = value.first,
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        earningsAsync.when(
          loading: () => const Padding(
            padding: EdgeInsets.symmetric(vertical: AppSpacing.lg),
            child: LoadingView(),
          ),
          error: (Object error, StackTrace stack) => ErrorView(
            message: errorMessage(context, error),
            onRetry: () => ref.invalidate(earningsProvider),
          ),
          data: (Earnings earnings) {
            if (earnings.rows.isEmpty) {
              return MovziEmptyState(
                icon: Icons.payments_outlined,
                title: l10n.earningsEmpty,
                body: l10n.earningsEmptyBody,
              );
            }
            return SectionCard(
              padding:
                  const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.xs),
              child: Column(
                children: <Widget>[
                  for (int i = 0; i < earnings.rows.length; i++) ...<Widget>[
                    _EarningRow(row: earnings.rows[i], arabic: l10n.isArabic, hidden: _hidden),
                    if (i < earnings.rows.length - 1) const Divider(height: 1),
                  ],
                ],
              ),
            );
          },
        ),
      ],
    );
  }
}

/// One ledger: a titled group of rows that closes on its own total.
class _StatementSection extends StatelessWidget {
  const _StatementSection({
    required this.title,
    required this.note,
    required this.totalLabel,
    required this.total,
    required this.arabic,
    required this.hidden,
    required this.rows,
  });

  final String title;
  final String note;
  final String totalLabel;
  final int total;
  final bool arabic;
  final bool hidden;
  final List<WalletEntry> rows;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.only(bottom: 2),
          child: Text(title, style: theme.textTheme.titleSmall?.copyWith(color: AppColors.deepGreen)),
        ),
        Text(
          note,
          style: theme.textTheme.bodySmall?.copyWith(color: AppColors.inkMuted, height: 1.5),
        ),
        const SizedBox(height: AppSpacing.xs),
        SectionCard(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.xs),
          child: Column(
            children: <Widget>[
              for (int i = 0; i < rows.length; i++) ...<Widget>[
                _EntryRow(entry: rows[i], arabic: arabic, hidden: hidden),
                if (i < rows.length - 1) const Divider(height: 1),
              ],
              const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
                // The label on one side, the total on the other - while the total
                // leaves the label a line to live on. At 200% text on a 320 phone
                // it does not: the amount is drawn at its own width, and a Row has
                // nowhere to put it but over the edge. Then the total takes its own
                // line instead of being clipped.
                child: LayoutBuilder(
                  builder: (BuildContext context, BoxConstraints c) {
                    final TextStyle amountStyle =
                        theme.textTheme.titleSmall!.copyWith(fontWeight: FontWeight.w700);
                    final String amountText = hidden ? '••••' : MoneyFormat.egp(total, arabic: arabic);
                    final TextPainter measure = TextPainter(
                      text: TextSpan(text: amountText, style: amountStyle),
                      textDirection: TextDirection.ltr,
                      textScaler: MediaQuery.textScalerOf(context),
                    )..layout();
                    final bool roomOnOneLine = measure.width <= c.maxWidth * 0.6;
                    final Widget label = Text(
                      totalLabel,
                      style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                    );
                    final Widget amount = Text(
                      amountText,
                      textDirection: TextDirection.ltr,
                      style: amountStyle,
                    );
                    if (roomOnOneLine) {
                      return Row(
                        children: <Widget>[
                          Expanded(child: label),
                          const SizedBox(width: AppSpacing.xs),
                          amount,
                        ],
                      );
                    }
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        label,
                        Align(alignment: AlignmentDirectional.centerStart, child: amount),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _EntryRow extends StatelessWidget {
  const _EntryRow({required this.entry, required this.arabic, required this.hidden});

  final WalletEntry entry;
  final bool arabic;
  final bool hidden;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final TextTheme text = Theme.of(context).textTheme;
    final int amount = entry.driverAmount;
    final bool credit = amount > 0;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Row(
        children: <Widget>[
          Icon(_icon(entry.kind), size: 20, color: AppColors.inkMuted),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                // Two lines: «عمولة كاش مستحقة» and «سحب على المحفظة» are the
                // whole difference between money owed and money taken, and cut to
                // one line both read «عمولة كاش مس...» and «سحب على المح...».
                Text(_label(l10n, entry.kind),
                    style: text.titleSmall?.copyWith(fontWeight: FontWeight.w600),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis),
                // A Wrap, not a Row: the date and the reference each stay on one
                // piece, and a narrow column drops the reference to its own line
                // instead of breaking the date into four.
                Wrap(
                  spacing: AppSpacing.xxs,
                  runSpacing: 2,
                  children: <Widget>[
                    Text(
                      CairoDate.dayOrDate(entry.at, arabic: arabic),
                      style: text.labelSmall?.copyWith(color: AppColors.inkMuted),
                    ),
                    if (entry.jobId != null)
                      // The reference is Latin and reads left to right even in an
                      // Arabic line: joined into one string it came out "#Z-2277".
                      Text(
                        '#${MoveRef.shortRef(entry.jobId!)}',
                        textDirection: TextDirection.ltr,
                        style: text.labelSmall?.copyWith(color: AppColors.inkMuted),
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          if (amount == 0)
            // A settlement badge is a sentence, not a number: at a large text
            // scale it is the widest thing in the row and has to give way.
            Flexible(
              child: StatusBadge(
                  label: l10n.entryPayoutSettled, tone: StatusTone.neutral, dense: true),
            )
          else
            Flexible(
              child: Text(
                hidden ? '••••' : MoneyFormat.signedEgp(amount, arabic: arabic),
                textAlign: TextAlign.end,
                maxLines: 2,
                style: text.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: credit ? AppColors.success : AppColors.danger,
                ),
              ),
            ),
        ],
      ),
    );
  }

  static IconData _icon(WalletEntryKind kind) => switch (kind) {
        WalletEntryKind.commission => Icons.percent_rounded,
        WalletEntryKind.cashCommissionOwed => Icons.payments_outlined,
        WalletEntryKind.payout => Icons.account_balance_outlined,
        WalletEntryKind.payoutSettled => Icons.check_circle_outline_rounded,
        WalletEntryKind.deduction => Icons.remove_circle_outline_rounded,
        WalletEntryKind.remittance => Icons.handshake_outlined,
        WalletEntryKind.payoutWithdrawal => Icons.account_balance_wallet_outlined,
        WalletEntryKind.reversal => Icons.undo_rounded,
        WalletEntryKind.cancellationFee => Icons.event_busy_outlined,
        WalletEntryKind.bonus => Icons.card_giftcard_rounded,
        WalletEntryKind.adjustment => Icons.tune_rounded,
      };

  static String _label(AppLocalizations l10n, WalletEntryKind kind) => switch (kind) {
        WalletEntryKind.commission => l10n.entryCommission,
        WalletEntryKind.cashCommissionOwed => l10n.entryCashCommissionOwed,
        WalletEntryKind.payout => l10n.entryPayout,
        WalletEntryKind.payoutSettled => l10n.entryPayoutSettled,
        WalletEntryKind.deduction => l10n.entryDeduction,
        WalletEntryKind.remittance => l10n.entryRemittance,
        WalletEntryKind.payoutWithdrawal => l10n.entryPayoutWithdrawal,
        WalletEntryKind.reversal => l10n.entryReversal,
        WalletEntryKind.cancellationFee => l10n.entryCancellationFee,
        WalletEntryKind.bonus => l10n.entryBonus,
        WalletEntryKind.adjustment => l10n.entryAdjustment,
      };
}

class _EarningRow extends StatelessWidget {
  const _EarningRow({required this.row, required this.arabic, required this.hidden});

  final EarningsRow row;
  final bool arabic;
  final bool hidden;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final TextTheme text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Row(
        children: <Widget>[
          const Icon(Icons.local_shipping_outlined, size: 20, color: AppColors.inkMuted),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text('#${MoveRef.shortRef(row.jobId)}',
                    textDirection: TextDirection.ltr,
                    style: text.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
                Text(
                  [
                    CairoDate.dayOrDate(row.at, arabic: arabic),
                    if (row.paymentMethod == 'cod') l10n.payCashShort,
                  ].join(' · '),
                  style: text.labelSmall?.copyWith(color: AppColors.inkMuted),
                ),
              ],
            ),
          ),
          Flexible(
            child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(hidden ? '••••' : MoneyFormat.egp(row.payout, arabic: arabic),
                  style: text.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700, color: AppColors.deepGreen)),
              if (row.commission > 0)
                Text(
                  hidden
                      ? '••••'
                      : l10n.platformCommissionShort(
                          MoneyFormat.egp(row.commission, arabic: arabic)),
                  style: text.labelSmall?.copyWith(color: AppColors.inkMuted),
                  maxLines: 2,
                  textAlign: TextAlign.end,
                ),
            ],
          ),
          ),
        ],
      ),
    );
  }
}

/// The move reference a person reads, without the id namespace.
// The reference used to be shortened here, by a copy of the rule that kept the
// last six characters of the id: "MVZ-2277" became "Z-2277", a number nobody
// could quote. It comes from MoveRef.shortRef now, which keeps a reference that
// already reads as one.
