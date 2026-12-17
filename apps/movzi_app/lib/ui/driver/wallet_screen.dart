import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/formatting/cairo_date.dart';
import '../../core/formatting/money_format.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../data/models/wallet.dart';
import '../../data/state/driver_controller.dart';
import '../../l10n/app_localizations.dart';
import '../shared/async_state_view.dart';
import '../shared/money_text.dart';
import '../shared/offline_banner.dart';
import '../shared/section_card.dart';

/// The wallet: what is available, what is on the way, what the driver owes in
/// commission, and the movements that produced those three numbers.
///
/// Fast payout is the point of this screen. A driver checks it after every
/// load, so the balance is the largest number on it.
class WalletScreen extends ConsumerWidget {
  const WalletScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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
          await ref.read(walletProvider.future);
        },
        child: ListView(
          // The last entry used to sit under the shell's bottom bar: the list keeps room
          // for the bar and the safe area, not just a small gap.
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.driverScreen,
            AppSpacing.xs,
            AppSpacing.driverScreen,
            AppSpacing.xxl + AppSpacing.navBarHeight,
          ),
          children: <Widget>[
            const OfflineBanner(),
            AsyncStateView<Wallet>(
              value: walletAsync,
              onRetry: () => ref.invalidate(walletProvider),
              builder: (BuildContext context, Wallet wallet) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Container(
                      padding: const EdgeInsets.all(AppSpacing.lg),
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
                          const SizedBox(height: 4),
                          Text(
                            MoneyFormat.egp(wallet.balance, arabic: l10n.isArabic),
                            style: theme.textTheme.displaySmall?.copyWith(
                              color: AppColors.lime,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.md),
                          Row(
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
                            const Icon(Icons.warning_amber_rounded,
                                color: AppColors.warning),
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
                    const SizedBox(height: AppSpacing.md),
                    Text(l10n.withdrawalInfo, style: theme.textTheme.bodySmall),
                    const SizedBox(height: AppSpacing.md),
                    SectionCard(
                      title: l10n.jobEarnings,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          Row(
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
                                  DetailRow(
                                    label: l10n.driverPayoutLabel,
                                    value: MoneyFormat.egp(data.total, arabic: l10n.isArabic),
                                    emphasized: true,
                                  ),
                                  DetailRow(
                                    label: l10n.commissionLabel,
                                    value: MoneyFormat.egp(
                                      data.commission,
                                      arabic: l10n.isArabic,
                                    ),
                                  ),
                                  DetailRow(
                                    label: l10n.jobEarnings,
                                    value: '${data.jobs}',
                                  ),
                                  const SizedBox(height: AppSpacing.xs),
                                  for (final EarningsRow row in data.rows)
                                    Padding(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: AppSpacing.xxs,
                                      ),
                                      child: Row(
                                        children: <Widget>[
                                          Expanded(
                                            child: Text(
                                              CairoDate.dayOrDate(
                                                row.at,
                                                arabic: l10n.isArabic,
                                              ),
                                              style: theme.textTheme.bodySmall,
                                            ),
                                          ),
                                          Text(
                                            MoneyFormat.egp(row.payout, arabic: l10n.isArabic),
                                            style: theme.textTheme.titleSmall,
                                          ),
                                        ],
                                      ),
                                    ),
                                ],
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    SectionCard(
                      title: l10n.walletEntries,
                      child: wallet.entries.isEmpty
                          ? Padding(
                              padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                              child: Text(
                                l10n.walletEmptyBody,
                                style: theme.textTheme.bodySmall,
                              ),
                            )
                          : Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: <Widget>[
                                for (final WalletEntry entry in wallet.entries)
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: AppSpacing.xs,
                                    ),
                                    child: Row(
                                      children: <Widget>[
                                        Container(
                                          width: 36,
                                          height: 36,
                                          decoration: BoxDecoration(
                                            color: entry.amount < 0
                                                ? AppColors.dangerTint
                                                : AppColors.successTint,
                                            borderRadius: BorderRadius.circular(8),
                                          ),
                                          child: Icon(
                                            entry.amount < 0
                                                ? Icons.remove_rounded
                                                : Icons.add_rounded,
                                            size: 18,
                                            color: entry.amount < 0
                                                ? AppColors.danger
                                                : AppColors.success,
                                          ),
                                        ),
                                        const SizedBox(width: AppSpacing.sm),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: <Widget>[
                                              Text(
                                                _entryLabel(l10n, entry),
                                                style: theme.textTheme.bodyMedium,
                                              ),
                                              Text(
                                                CairoDate.dayOrDate(
                                                  entry.at,
                                                  arabic: l10n.isArabic,
                                                ),
                                                style: theme.textTheme.bodySmall,
                                              ),
                                            ],
                                          ),
                                        ),
                                        MoneyText(
                                          entry.amount,
                                          arabic: l10n.isArabic,
                                          signed: true,
                                          style: theme.textTheme.titleSmall?.copyWith(
                                            color: entry.amount < 0
                                                ? AppColors.danger
                                                : AppColors.success,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                              ],
                            ),
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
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
        color: const Color(0x1FFFFFFF),
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(color: AppColors.onDarkMuted),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: theme.textTheme.titleMedium?.copyWith(
              color: warn ? AppColors.lime : AppColors.onDark,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
