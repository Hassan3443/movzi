import '../shared/bidi.dart';
import '../shipper/tracking_screen.dart';
import '../shared/primary_action_button.dart';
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
import '../shared/wide_page.dart';
import '../shared/job_card.dart';
import '../shared/money_text.dart';
import '../shared/offline_banner.dart';
import '../shared/section_card.dart';
import '../shared/responsive_sheet.dart';

/// The wallet: what is available, what is on the way, what the driver owes in
/// commission, and the movements that produced those three numbers.
///
/// Fast payout is the point of this screen. A driver checks it after every
/// Marks where the wide wallet splits into its two columns. Renders nothing.
class _WalletSplit extends StatelessWidget {
  const _WalletSplit();

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

/// load, so the balance is the largest number on it.
class WalletScreen extends ConsumerStatefulWidget {
  const WalletScreen({super.key});

  @override
  ConsumerState<WalletScreen> createState() => _WalletScreenState();
}

class _WalletScreenState extends ConsumerState<WalletScreen> {
  bool trips = false;
  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final AsyncValue<Wallet> walletAsync = ref.watch(walletProvider);
    final EarningsPeriod period = ref.watch(earningsPeriodProvider);
    final AsyncValue<Earnings> earningsAsync = ref.watch(earningsProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.walletTitle),
        actions: <Widget>[
          IconButton(
            onPressed: () {
              ref.invalidate(walletProvider);
              ref.invalidate(earningsProvider);
            },
            icon: const Icon(Icons.refresh_rounded),
            tooltip: l10n.retry,
          ),
        ],
      ),
      body: RefreshIndicator(
        color: AppColors.deepGreen,
        onRefresh: () async {
          ref.invalidate(walletProvider);
          ref.invalidate(earningsProvider);
          await ref.read(walletProvider.future).then<void>((_) {}, onError: (Object _) {});
        },
        child: WidePage(
          padding: EdgeInsets.zero,
          child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.driverScreen,
            AppSpacing.xs,
            AppSpacing.driverScreen,
            AppSpacing.xxl,
          ),
          children: <Widget>[
            const OfflineBanner(),
            AsyncStateView<Wallet>(
              value: walletAsync,
              onRetry: () => ref.invalidate(walletProvider),
              builder: (BuildContext context, Wallet wallet) {
                // Cash the driver already holds: the payouts of moves paid on
                // delivery, taken from the earnings rows of the chosen period.
                final int cashCollected = (earningsAsync.valueOrNull?.rows ?? const <EarningsRow>[])
                    .where((EarningsRow row) => row.paymentMethod == 'cod')
                    .fold(0, (int sum, EarningsRow row) => sum + row.payout);
                final List<Widget> blocks = <Widget>[
                    Container(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      decoration: BoxDecoration(
                        color: AppColors.deepGreen,
                        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            l10n.walletBalance,
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: AppColors.onDarkMuted,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.xxs),
                          FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                MoneyFormat.egp(wallet.balance, arabic: l10n.isArabic),
                                style: theme.textTheme.displayMedium?.copyWith(
                                  color: AppColors.onDark,
                                ),
                              )),
                          const SizedBox(height: AppSpacing.xxs),
                          // The hero is a number a driver compares against the list below
                          // it, where most rows are cash he already has in hand. Say what
                          // the number is, in the hero, so the two do not read as a
                          // contradiction.
                          Text(
                            l10n.walletBalanceHint,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: AppColors.onDarkMuted,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.md),
                          IntrinsicHeight(
                              child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: <Widget>[
                              Expanded(
                                child: _MiniStat(
                                  label: l10n.walletPending,
                                  value: MoneyFormat.egp(
                                    wallet.pendingPayout,
                                    arabic: l10n.isArabic,
                                  ),
                                ),
                              ),
                              const SizedBox(width: AppSpacing.sm),
                              Expanded(
                                child: _MiniStat(
                                  label: l10n.walletCommissionOwed,
                                  value: MoneyFormat.egp(
                                    wallet.commissionOwed,
                                    arabic: l10n.isArabic,
                                  ),
                                  warn: wallet.nearCommissionCap,
                                ),
                              ),
                            ],
                          )),
                          const SizedBox(height: AppSpacing.sm),
                          // Cash he took at the door is earnings but not balance,
                          // and the hero was the one place the two were never
                          // separated. It comes from the earnings rows, where the
                          // payment method of each move is known.
                          Row(
                            children: <Widget>[
                              Expanded(
                                child: _MiniStat(
                                  label: l10n.isArabic ? 'كاش حصّلته' : 'Cash collected',
                                  value: MoneyFormat.egp(cashCollected, arabic: l10n.isArabic),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    if (wallet.nearCommissionCap) ...<Widget>[
                      const SizedBox(height: AppSpacing.sm),
                      Container(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        decoration: BoxDecoration(
                          color: AppColors.warningTint,
                          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                        ),
                        child: Row(
                          children: <Widget>[
                            const Icon(Icons.warning_amber_rounded, color: AppColors.warning),
                            const SizedBox(width: AppSpacing.xs),
                            Expanded(
                              child: Text(
                                l10n.commissionCapWarning,
                                style: theme.textTheme.bodySmall,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    // No second card here on purpose: the only other real fact is
                    // the last settled payout, and that is the ledger's own first
                    // row. Printing it twice on one screen is the duplication the
                    // list already avoids.
                    const SizedBox(height: AppSpacing.md),
                    _PayoutCard(
                      onRequested: () {
                        ref.invalidate(payoutsProvider);
                        ref.invalidate(walletProvider);
                      },
                    ),
                    const _WalletSplit(),
                    const SizedBox(height: AppSpacing.md),
                    Wrap(spacing: AppSpacing.xs, children: [
                      ChoiceChip(
                          label: Text(l10n.walletEntries),
                          selected: !trips,
                          onSelected: (_) => setState(() => trips = false)),
                      ChoiceChip(
                          label: Text(l10n.jobEarnings),
                          selected: trips,
                          onSelected: (_) => setState(() => trips = true)),
                    ]),
                    const SizedBox(height: AppSpacing.sm),
                    if (trips)
                      SectionCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            Wrap(
                              runSpacing: AppSpacing.xxs,
                              children: <Widget>[
                                for (final EarningsPeriod option in EarningsPeriod.values)
                                  Padding(
                                    padding: const EdgeInsetsDirectional.only(end: AppSpacing.xs),
                                    child: ChoiceChip(
                                      label: Text(_periodLabel(l10n, option)),
                                      selected: period == option,
                                      onSelected: (_) =>
                                          ref.read(earningsPeriodProvider.notifier).state = option,
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            AsyncStateView<Earnings>(
                              value: earningsAsync,
                              onRetry: () => ref.invalidate(earningsProvider),
                              isEmpty: (Earnings data) => data.rows.isEmpty,
                              emptyTitle: l10n.earningsEmpty,
                              emptyBody: l10n.earningsEmptyBody,
                              builder: (BuildContext context, Earnings data) {
                                return Column(
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: <Widget>[
                                    // The fee before the platform's cut, then the cut,
                                    // then what landed. Without the first line the
                                    // commission read as a charge out of nowhere.
                                    DetailRow(
                                      label: l10n.isArabic ? 'الأجر قبل العمولة' : 'Fee before commission',
                                      value: MoneyFormat.egp(data.total + data.commission.abs(),
                                          arabic: l10n.isArabic),
                                    ),
                                    DetailRow(
                                      label: l10n.driverPayoutLabel,
                                      value: MoneyFormat.egp(data.total, arabic: l10n.isArabic),
                                      emphasized: true,
                                    ),
                                    DetailRow(
                                      label: l10n.commissionLabel,
                                      valueColor: AppColors.danger,
                                      value: MoneyFormat.signedEgp(
                                        -data.commission.abs(),
                                        arabic: l10n.isArabic,
                                      ),
                                    ),
                                    DetailRow(
                                      label: l10n.tripCount,
                                      value: '${data.jobs}',
                                    ),
                                    const SizedBox(height: AppSpacing.xs),
                                    for (final EarningsRow row in data.rows) ...[
                                      const Divider(),
                                      DetailRow(
                                          label:
                                              l10n.jobNumber(MoveRef.shortRef(row.jobId).toUpperCase()),
                                          value: CairoDate.dateTime(row.at, arabic: l10n.isArabic)),
                                      DetailRow(
                                          label: l10n.isArabic ? 'الأجر قبل العمولة' : 'Fee before commission',
                                          value: MoneyFormat.egp(row.gross, arabic: l10n.isArabic)),
                                      DetailRow(
                                          label: l10n.commissionLabel,
                                          value: MoneyFormat.signedEgp(-row.commission.abs(),
                                              arabic: l10n.isArabic),
                                          valueColor: AppColors.danger),
                                      DetailRow(
                                          label: l10n.driverPayoutLabel,
                                          value: MoneyFormat.egp(row.payout, arabic: l10n.isArabic),
                                          emphasized: true),
                                    ],
                                  ],
                                );
                              },
                            ),
                          ],
                        ),
                      )
                    else
                      SectionCard(
                        // A settlement marker moves no money: it is the ledger's
                        // note that a pending payout landed, and it printed as a
                        // zero row in the middle of the real movements, which made
                        // the driver add up a column that could never reach their
                        // balance. Markers are dropped from the list; the payout
                        // that did move the money stays.
                        child: wallet.entries
                                    .where(_isMovement)
                                    .isEmpty
                            ? EmptyView(
                                icon: Icons.account_balance_wallet_outlined,
                                title: l10n.walletEmpty,
                                body: l10n.walletEmptyBody)
                            : Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: <Widget>[
                                  ..._movements(context, l10n, wallet),
                                ],
                              ),
                      ),
                ];
                // Wide: the money the driver is owed and what is owed on it stay
                // in a column of their own, and the movements get the width they
                // need to be read as a ledger rather than a phone list.
                final bool wide =
                    MediaQuery.sizeOf(context).width >= AppBreakpoints.wide;
                final List<Widget> flat = blocks
                    .where((Widget w) => w is! _WalletSplit)
                    .toList(growable: false);
                if (!wide) {
                  return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch, children: flat);
                }
                final int split = blocks.indexWhere((Widget w) => w is _WalletSplit);
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    SizedBox(
                      width: 380,
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: blocks.sublist(0, split)),
                    ),
                    const SizedBox(width: AppSpacing.lg),
                    Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: blocks.sublist(split + 1)),
                    ),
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

  /// Rows that move the wallet balance, which is what the movements list is.
  /// A settlement marker moves nothing, and a cash-channel commission row is
  /// recorded against money the driver already collected in cash - it never
  /// touches the wallet. Both used to be listed as debits beside the payout that
  /// did move, so the column double-counted the same commission and could never
  /// add up to the balance. The lump deduction that settles those cash rows stays,
  /// and it now says what it settles.
  /// What the balance was before and after each movement, walked back from the
  /// balance on the card. The review asked for the effect of a movement on the
  /// balance on its own line: «التحصيل ٥٥٩، العمولة ٨٤، الصافي ٤٧٥» is correct
  /// arithmetic that still leaves the driver asking what the wallet is now.
  /// The movement rows, with a key each. A move can carry two movements - its
  /// payout and the commission taken on it - so a key built from the job id alone
  /// repeats, and two rows sharing a key throw "Duplicate keys found" in debug. The
  /// first row of a move keeps the plain job key; any further row for the same move
  /// adds its ledger id.
  List<Widget> _movements(BuildContext context, AppLocalizations l, Wallet w) {
    final Set<String> seen = <String>{};
    final List<Widget> out = <Widget>[];
    for (final (WalletEntry entry, int before, int after) in _withRunningBalance(w)) {
      final String base = 'wallet-row-${entry.jobId ?? entry.id}';
      final String key = seen.add(base) ? base : '$base-${entry.id}';
      out.add(_movement(context, l, entry, before: before, after: after, rowKey: key));
    }
    return out;
  }

  static List<(WalletEntry, int, int)> _withRunningBalance(Wallet w) {
    final List<WalletEntry> rows = w.entries.where(_isMovement).toList(growable: false);
    final List<(WalletEntry, int, int)> out = <(WalletEntry, int, int)>[];
    int running = w.balance;
    for (final WalletEntry e in rows) {
      final int after = running;
      final int before = after - e.driverAmount;
      out.add((e, before, after));
      running = before;
    }
    return out;
  }

  static bool _isMovement(WalletEntry e) {
    // Cash-channel rows are money the driver took from a receiver, not money in
    // the wallet: the per-trip earnings tab already lists them against their trip.
    // In one column with the wallet rows they summed to a number that matched
    // neither the balance nor the earnings, which is the review's complaint.
    // Except a cancellation fee: that is compensation for a trip the driver had
    // already loaded and driven, and the wallet is the only place he reads both
    // that the move was cancelled and what it paid him. Cash or wallet, it stays.
    if (e.kind == WalletEntryKind.cancellationFee) return true;
    if (e.channel == 'cash') return false;
    if (e.kind == WalletEntryKind.payoutSettled && e.amount == 0) return false;
    if (e.kind == WalletEntryKind.cashCommissionOwed) return false;
    // A settled commission row is the platform's cut on a job whose payout already
    // arrived net of it: it is part of that payout's arithmetic, not a second
    // charge. Listed in red beside the payout it made the column read 49 lower
    // than the balance, which is the "was the commission taken twice" question
    // the review asked. Pending commission still shows, because that money is
    // still owed.
    if (e.kind == WalletEntryKind.commission && e.status == 'settled') return false;
    return true;
  }

  Widget _movement(BuildContext context, AppLocalizations l, WalletEntry entry,
      {required int before, required int after, String? rowKey}) {
    final text = Theme.of(context).textTheme;
    final marker = entry.kind == WalletEntryKind.payoutSettled;
    final amount = entry.driverAmount;
    final color = marker
        ? AppColors.greenMid
        : amount < 0
            ? AppColors.danger
            : AppColors.success;
    // The row opens the move; the reference chip inside it copies the reference.
    // Two errands, two targets: a driver pasting a reference into a chat with
    // support should not lose the page he was reading.
    return InkWell(
      key: ValueKey<String>(rowKey ?? 'wallet-row-${entry.jobId ?? entry.id}'),
      onTap: entry.jobId == null
          ? null
          : () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => TrackingScreen(jobId: entry.jobId!),
                ),
              ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xxs,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Wrap(
                  spacing: AppSpacing.xs,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: <Widget>[
                    Text(_entryLabel(l, entry), style: text.titleSmall),
                    // A cash row is money he took at the door: it belongs in the
                    // log because the move happened, but it is not in the balance
                    // above, and an unmarked row reads as if it were.
                    if (entry.channel == 'cash')
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.xs, vertical: 1),
                        decoration: BoxDecoration(
                          color: AppColors.inkMuted.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                        ),
                        child: Text(l.isArabic ? 'كاش' : 'cash', style: text.labelSmall),
                      ),
                  ],
                ),
                // A settled payout still moved money: the tick says how, the
                // amount says how much. A tick alone read as a row with none.
                if (marker) ...<Widget>[
                  MoneyText(amount, arabic: l.isArabic, signed: true, color: color),
                  Icon(Icons.task_alt_rounded, color: color, size: AppSpacing.iconSm),
                ] else
                  MoneyText(amount, arabic: l.isArabic, signed: true, color: color),
              ]),
          Text(
              [
                CairoDate.dateTime(entry.at, arabic: l.isArabic),
                // One reference shape everywhere: the same short ref the
                // tracking chip shows, not a slice of the raw id.
                if (entry.jobId != null)
                  isolateLtr('#${MoveRef.shortRef(entry.jobId!).toUpperCase()}')
              ].join('  '),
              style: text.bodySmall),
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              l.walletBalanceAround(MoneyFormat.egp(before, arabic: l.isArabic),
                  MoneyFormat.egp(after, arabic: l.isArabic)),
              style: text.bodySmall?.copyWith(color: AppColors.inkMuted),
            ),
          ),
          if (entry.kind == WalletEntryKind.deduction)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(l.entryDeductionReason, style: text.bodySmall),
            ),
          const SizedBox(height: AppSpacing.xs),
          const Divider(),
        ])),
    );
  }

  String _periodLabel(AppLocalizations l10n, EarningsPeriod period) {
    switch (period) {
      case EarningsPeriod.today:
        return l10n.earningsToday;
      case EarningsPeriod.week:
        return l10n.earningsWeek;
      case EarningsPeriod.month:
        return l10n.earningsMonth;
    }
  }

  /// Every row is labelled from the catalogue, never from the ledger's own note:
  /// the note is the server's English sentence ("Driver payout 85% to wallet") and
  /// it was printed verbatim inside an Arabic wallet.
  String _entryLabel(AppLocalizations l10n, WalletEntry entry) {
    switch (entry.kind) {
      case WalletEntryKind.commission:
        return l10n.entryCommission;
      case WalletEntryKind.cashCommissionOwed:
        return l10n.entryCashCommissionOwed;
      case WalletEntryKind.payout:
        if (entry.channel == 'cash') return l10n.cashEarnings;
        if (entry.status == 'pending') return l10n.pendingEarnings;
        return l10n.entryPayout;
      case WalletEntryKind.payoutSettled:
        return l10n.entryPayoutSettled;
      case WalletEntryKind.deduction:
        return l10n.entryDeduction;
      case WalletEntryKind.remittance:
        return l10n.entryRemittance;
      case WalletEntryKind.reversal:
        return l10n.entryReversal;
      case WalletEntryKind.cancellationFee:
        return l10n.entryCancellationFee;
      case WalletEntryKind.bonus:
        return l10n.entryBonus;
      case WalletEntryKind.adjustment:
        return l10n.entryAdjustment;
    }
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat({required this.label, required this.value, this.warn = false});

  final String label;
  final String value;
  final bool warn;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: AppColors.glass,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
      ),
      // A tile is exactly as tall as what it says. A Spacer, and then a
      // Flexible, both made the tile claim a height it could not fill once the
      // text scaled up, and the value fell outside it.
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            label,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelSmall?.copyWith(color: AppColors.onDarkMuted),
          ),
          const SizedBox(height: AppSpacing.micro),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleMedium?.copyWith(
              color: warn ? AppColors.danger : AppColors.onDark,
            ),
          ),
        ],
      ),
    );
  }
}


/// Asking for the balance. The terms sit above the button, not after it: a
/// driver who taps first and reads second has already agreed to something.
class _PayoutCard extends ConsumerWidget {
  const _PayoutCard({required this.onRequested});

  final VoidCallback onRequested;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final TextTheme text = Theme.of(context).textTheme;
    final AsyncValue<PayoutInfo> infoAsync = ref.watch(payoutsProvider);
    return infoAsync.when(
      loading: () => const SectionCard(child: LoadingView()),
      // A card that renders nothing when it fails is a card that lies by
      // omission: the driver sees a wallet with no way to ask for their money
      // and no reason why. This says so, and offers the retry.
      error: (Object e, StackTrace s) {
        debugPrint('payouts card failed: $e');
        return SectionCard(
          title: l10n.payoutTitle,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(l10n.payoutUnavailable, style: text.bodySmall),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton(
                  onPressed: () => ref.invalidate(payoutsProvider),
                  child: Text(l10n.retry),
                ),
              ),
            ],
          ),
        );
      },
      data: (PayoutInfo info) {
        return SectionCard(
          title: l10n.payoutTitle,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                l10n.payoutTermsLine(
                  MoneyFormat.egp(info.minAmount, arabic: l10n.isArabic),
                  info.fee,
                ),
                style: text.bodySmall,
              ),
              const SizedBox(height: AppSpacing.sm),
              for (final PayoutRequest r in info.requests)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: <Widget>[
                          Text(l10n.payoutState(r.status), style: text.titleSmall),
                          Text(MoneyFormat.egp(r.amount, arabic: l10n.isArabic),
                              style: text.titleSmall),
                        ],
                      ),
                      Text(
                        [
                          l10n.payoutRequestedOn(
                              CairoDate.dateTime(r.requestedAt, arabic: l10n.isArabic)),
                          if (r.paidAt != null)
                            l10n.payoutPaidOn(
                                CairoDate.dateTime(r.paidAt!, arabic: l10n.isArabic)),
                          if (r.reference != null && r.reference!.isNotEmpty)
                            isolateValue(r.reference!),
                        ].join('  '),
                        style: text.bodySmall,
                      ),
                      // A rejected transfer says why, in the ops user's own words: a
                      // state with no reason is the dead end the audit found.
                      if (r.isFailed && (r.failureReason ?? '').isNotEmpty)
                        Text(
                          l10n.payoutReasonLine(r.failureReason!),
                          style: text.bodySmall?.copyWith(color: AppColors.danger),
                        ),
                    ],
                  ),
                ),
              // The balance, what is held for an open request, and what is left to ask
              // for are three different numbers, and a driver has to see all three: the
              // balance alone reads as money he can withdraw twice.
              if (info.reserved > 0)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.xs),
                  child: Text(
                    l10n.payoutAvailableNow(MoneyFormat.egp(info.availableToWithdraw, arabic: l10n.isArabic)),
                    style: text.bodySmall,
                  ),
                ),
              if (!info.available)
                Text(info.unavailableReason ?? l10n.payoutUnavailable, style: text.bodySmall)
              else if (info.canRequest)
                PrimaryActionButton(
                  label: l10n.payoutRequest,
                  icon: Icons.account_balance_outlined,
                  onPressed: () => _request(context, ref, info),
                )
              else if (info.requests.every((PayoutRequest r) => r.status == 'paid'))
                Text(l10n.payoutBelowMinimum(MoneyFormat.egp(info.minAmount, arabic: l10n.isArabic)),
                    style: text.bodySmall),
            ],
          ),
        );
      },
    );
  }

  /// The three destinations the server pays on, named in the driver's language.
  String _channelLabel(AppLocalizations l10n, String code) {
    switch (code) {
      case 'wallet':
        return l10n.payoutWallet;
      case 'bank':
        return l10n.payoutBank;
      default:
        return l10n.payoutInstapay;
    }
  }

  Future<void> _request(BuildContext context, WidgetRef ref, PayoutInfo info) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    String channel = info.channels.contains('instapay') ? 'instapay' : info.channels.first;
    final TextEditingController destination = TextEditingController();
    final bool? sent = await showSheet<bool>(
      context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (BuildContext sheet) => StatefulBuilder(
        builder: (BuildContext sheet, StateSetter setSheet) => Padding(
          padding: EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.none,
            AppSpacing.md,
            MediaQuery.viewInsetsOf(sheet).bottom + AppSpacing.md,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(l10n.payoutTitle, style: Theme.of(sheet).textTheme.titleLarge),
              const SizedBox(height: AppSpacing.xs),
              Text(
                  l10n.payoutSheetBody(
                      MoneyFormat.egp(info.availableToWithdraw, arabic: l10n.isArabic)),
                  style: Theme.of(sheet).textTheme.bodyMedium),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                children: <Widget>[
                  for (final String option in info.channels)
                    ChoiceChip(
                      label: Text(_channelLabel(l10n, option)),
                      selected: channel == option,
                      onSelected: (_) => setSheet(() => channel = option),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              TextField(
                controller: destination,
                textDirection: TextDirection.ltr,
                decoration: InputDecoration(
                  labelText: channel == 'instapay'
                      ? l10n.payoutInstapayHandle
                      : channel == 'bank'
                          ? l10n.payoutBankAccount
                          : l10n.payoutWalletNumber,
                ),
                onChanged: (_) => setSheet(() {}),
              ),
              const SizedBox(height: AppSpacing.md),
              PrimaryActionButton(
                label: l10n.payoutConfirm,
                onPressed: destination.text.trim().length < 4
                    ? null
                    : () => Navigator.of(sheet).pop(true),
              ),
            ],
          ),
        ),
      ),
    );
    if (sent != true) return;
    try {
      await ref.read(driverRepositoryProvider).requestPayout(
            channel: channel,
            destination: destination.text.trim(),
          );
      onRequested();
    } on Object {
      // The card reloads either way; a refusal (below the floor, a request
      // already open) is the server's sentence and the reload shows its state.
      onRequested();
    }
  }
}
