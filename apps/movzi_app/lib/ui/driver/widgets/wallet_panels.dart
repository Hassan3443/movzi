import 'package:movzi_app/core/material.dart';
import 'package:flutter/services.dart';

import '../../../core/formatting/money_format.dart';
import '../../../core/formatting/cairo_date.dart';
import '../../../core/formatting/phone_format.dart';
import '../../../core/theme/tokens.dart';
import '../../../data/models/wallet.dart';
import '../../../l10n/app_localizations.dart';
import '../../shared/money_text.dart';
import '../../shared/primary_action_button.dart';
import '../../shared/responsive_sheet.dart';
import '../../shared/section_card.dart';
import '../../shared/status_badge.dart';

/// The withdrawal flow, in one sheet: what can go, where it goes, what it
/// costs, and a summary before the ask is sent.
///
/// The old card had a channel chip row and one text field, and pressing the
/// button posted whatever had been typed. The destination is now checked
/// against the channel it belongs to - an Egyptian mobile number for the
/// wallet, an InstaPay address for InstaPay - and the driver reads the amount,
/// the fee and the arrival before confirming.
Future<bool> showPayoutSheet(
  BuildContext context, {
  required PayoutInfo info,
  required Future<bool> Function(String channel, String destination) onSubmit,
}) async {
  final AppLocalizations l10n = AppLocalizations.of(context);
  final String initial =
      info.channels.contains('instapay') ? 'instapay' : info.channels.first;
  final TextEditingController destination = TextEditingController();
  String channel = initial;
  String? error;
  bool busy = false;
  bool done = false;

  String channelLabel(String code) => switch (code) {
        'wallet' => l10n.payoutWallet,
        'bank' => l10n.payoutBank,
        _ => l10n.payoutInstapay,
      };

  String fieldLabel(String code) => switch (code) {
        'wallet' => l10n.payoutWalletNumber,
        'bank' => l10n.payoutBankAccount,
        _ => l10n.payoutInstapayHandle,
      };

  String? validate(String code, String value) {
    final String trimmed = value.trim();
    if (trimmed.length < 4) return null;
    switch (code) {
      case 'wallet':
        return PhoneFormat.national(trimmed) != null ? null : l10n.payoutInvalidWallet;
      case 'instapay':
        return (trimmed.contains('@') || PhoneFormat.national(trimmed) != null)
            ? null
            : l10n.payoutInvalidInstapay;
      default:
        return trimmed.replaceAll(RegExp(r'[^0-9]'), '').length >= 8
            ? null
            : l10n.payoutInvalidBank;
    }
  }

  final bool? sent = await showSheet<bool>(
    context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (BuildContext sheet) => StatefulBuilder(
      builder: (BuildContext sheet, StateSetter setSheet) {
        final TextTheme text = Theme.of(sheet).textTheme;
        final String value = destination.text.trim();
        final String? invalid = validate(channel, value);
        final bool ready = value.length >= 4 && invalid == null && !busy && !done;
        return SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              AppSpacing.md,
              0,
              AppSpacing.md,
              MediaQuery.viewInsetsOf(sheet).bottom + AppSpacing.md,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(l10n.payoutTitle,
                    style: text.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  l10n.payoutSheetBody(
                      MoneyFormat.egp(info.availableToWithdraw, arabic: l10n.isArabic)),
                  style: text.bodyMedium,
                ),
                const SizedBox(height: AppSpacing.sm),
                if (info.channels.length > 1)
                  Wrap(
                    spacing: AppSpacing.xs,
                    runSpacing: AppSpacing.xs,
                    children: <Widget>[
                      for (final String option in info.channels)
                        ChoiceChip(
                          label: Text(channelLabel(option)),
                          selected: channel == option,
                          onSelected: busy
                              ? null
                              : (_) => setSheet(() {
                                    channel = option;
                                    error = null;
                                  }),
                        ),
                    ],
                  ),
                const SizedBox(height: AppSpacing.sm),
                TextField(
                  controller: destination,
                  enabled: !busy && !done,
                  textDirection: TextDirection.ltr,
                  keyboardType: channel == 'wallet'
                      ? TextInputType.phone
                      : TextInputType.text,
                  inputFormatters: channel == 'wallet'
                      ? <TextInputFormatter>[FilteringTextInputFormatter.digitsOnly]
                      : null,
                  decoration: InputDecoration(
                    labelText: fieldLabel(channel),
                    errorText: error ?? invalid,
                  ),
                  onChanged: (_) => setSheet(() => error = null),
                ),
                const SizedBox(height: AppSpacing.sm),
                Container(
                  padding: const EdgeInsets.all(AppSpacing.sm),
                  decoration: BoxDecoration(
                    color: AppColors.offWhite,
                    borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      DetailRow(
                        label: l10n.payoutSummaryAmount,
                        value: MoneyFormat.egp(info.availableToWithdraw, arabic: l10n.isArabic),
                        emphasized: true,
                      ),
                      DetailRow(
                        label: l10n.payoutChannelLabel,
                        value: channelLabel(channel),
                      ),
                      DetailRow(
                        label: l10n.payoutFees,
                        value: info.fee == 0
                            ? l10n.payoutNoFee
                            : MoneyFormat.egp(info.fee, arabic: l10n.isArabic),
                      ),
                      DetailRow(
                        label: l10n.payoutMinLabel,
                        value: MoneyFormat.egp(info.minAmount, arabic: l10n.isArabic),
                      ),
                      if (info.availableToWithdraw < info.minAmount)
                        Padding(
                          padding: const EdgeInsets.only(top: AppSpacing.xxs),
                          child: Text(
                            l10n.payoutBelowMinimum(
                                MoneyFormat.egp(info.minAmount, arabic: l10n.isArabic)),
                            style: text.bodySmall?.copyWith(color: AppColors.danger),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                if (done)
                  Row(children: <Widget>[
                    const Icon(Icons.check_circle_rounded, color: AppColors.success),
                    const SizedBox(width: AppSpacing.xs),
                    Expanded(child: Text(l10n.payoutStateRequested, style: text.bodyMedium)),
                  ])
                else
                  PrimaryActionButton(
                    label: l10n.payoutConfirm,
                    icon: Icons.account_balance_outlined,
                    busy: busy,
                    onPressed: !ready
                        ? null
                        : () async {
                            setSheet(() {
                              busy = true;
                              error = null;
                            });
                            final bool ok = await onSubmit(channel, value);
                            if (!sheet.mounted) return;
                            setSheet(() {
                              busy = false;
                              if (ok) {
                                done = true;
                              } else {
                                error = l10n.payoutFailedTry;
                              }
                            });
                          },
                  ),
                const SizedBox(height: AppSpacing.xs),
                TextButton(
                  onPressed: busy ? null : () => Navigator.of(sheet).pop(done),
                  child: Text(done ? l10n.close : l10n.cancel),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
  return sent == true;
}

/// The dark card at the top of the wallet: the number that can leave today,
/// and the four numbers behind it, each named for what it actually is.
class WalletBalanceCard extends StatelessWidget {
  const WalletBalanceCard({
    required this.balance,
    required this.pendingPayout,
    required this.commissionOwed,
    required this.availableToWithdraw,
    required this.arabic,
    required this.hidden,
    required this.onToggleHidden,
    required this.onWithdraw,
    this.payoutEnabled = true,
    this.pendingRequestStatus,
    super.key,
  });

  final int balance;
  final int pendingPayout;
  final int commissionOwed;
  final int availableToWithdraw;
  final bool arabic;
  final bool hidden;
  final VoidCallback onToggleHidden;
  final VoidCallback? onWithdraw;
  final bool payoutEnabled;
  final String? pendingRequestStatus;

  String _money(int amount) => hidden ? '••••' : MoneyFormat.egp(amount, arabic: arabic);

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final TextTheme text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.deepGreen,
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(l10n.walletWithdrawable,
                    style: text.labelMedium?.copyWith(color: AppColors.onDarkMuted)),
              ),
              IconButton(
                onPressed: onToggleHidden,
                tooltip: hidden ? l10n.walletShowAmounts : l10n.walletHideAmounts,
                icon: Icon(
                  hidden ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                  color: AppColors.onDarkMuted,
                  size: 20,
                ),
              ),
            ],
          ),
          Text(
            _money(availableToWithdraw < 0 ? 0 : availableToWithdraw),
            style: text.headlineMedium?.copyWith(
              color: AppColors.onDark,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (balance != availableToWithdraw || pendingPayout > 0 || commissionOwed > 0) ...[
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.md,
              runSpacing: AppSpacing.xs,
              children: <Widget>[
                _Stat(label: l10n.walletTotalBalance, value: _money(balance)),
                if (pendingPayout > 0)
                  _Stat(label: l10n.walletPendingWithdrawals, value: _money(pendingPayout)),
                if (commissionOwed > 0)
                  _Stat(label: l10n.walletCommissionDue, value: _money(commissionOwed)),
              ],
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          if (!payoutEnabled)
            Text(
              pendingRequestStatus ?? l10n.payoutUnavailable,
              style: text.bodySmall?.copyWith(color: AppColors.onDarkMuted),
            )
          else
            PrimaryActionButton(
              label: l10n.payoutRequest,
              icon: Icons.account_balance_outlined,
              tone: ActionTone.lime,
              onPressed: onWithdraw,
            ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(label, style: text.labelSmall?.copyWith(color: AppColors.onDarkMuted)),
        Text(value,
            style: text.titleSmall?.copyWith(
                color: AppColors.onDark, fontWeight: FontWeight.w700)),
      ],
    );
  }
}

/// Cash in hand and commission owed, kept apart from the wallet balance: the
/// money a driver collected at the door was never in the wallet, and saying so
/// is the difference between a clear screen and one that looks short by a few
/// thousand pounds.
class CashCommissionCard extends StatelessWidget {
  const CashCommissionCard({
    required this.cashCollected,
    required this.commissionOwed,
    required this.arabic,
    required this.hidden,
    this.periodLabel,
    this.onSettle,
    super.key,
  });

  final int cashCollected;
  final int commissionOwed;
  final bool arabic;
  final bool hidden;
  final String? periodLabel;
  final VoidCallback? onSettle;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final TextTheme text = Theme.of(context).textTheme;
    return SectionCard(
      title: l10n.walletCashSection,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (periodLabel != null) ...[
            Text(periodLabel!, style: text.labelSmall?.copyWith(color: AppColors.inkMuted)),
            const SizedBox(height: AppSpacing.xs),
          ],
          DetailRow(
            label: l10n.walletCashCollected,
            value: hidden ? '••••' : MoneyFormat.egp(cashCollected, arabic: arabic),
          ),
          DetailRow(
            label: l10n.walletCommissionDue,
            value: hidden ? '••••' : MoneyFormat.egp(commissionOwed, arabic: arabic),
            valueColor: commissionOwed > 0 ? AppColors.danger : null,
          ),
          const SizedBox(height: AppSpacing.xxs),
          Text(l10n.walletCashNote,
              style: text.bodySmall?.copyWith(color: AppColors.inkMuted)),
          if (commissionOwed > 0 && onSettle != null) ...<Widget>[
            const SizedBox(height: AppSpacing.sm),
            OutlinedButton.icon(
              onPressed: onSettle,
              icon: const Icon(Icons.handshake_outlined, size: 18),
              label: Text(l10n.walletSettleCommission),
            ),
          ],
        ],
      ),
    );
  }
}

/// One withdrawal and where it is. The status is a sentence, not a code, and a
/// failed transfer says why in the words ops used.
class PendingPayoutCard extends StatelessWidget {
  const PendingPayoutCard({required this.request, required this.arabic, super.key});

  final PayoutRequest request;
  final bool arabic;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final TextTheme text = Theme.of(context).textTheme;
    final StatusTone tone = switch (request.status) {
      'paid' => StatusTone.success,
      'failed' || 'rejected' => StatusTone.danger,
      'processing' => StatusTone.progress,
      _ => StatusTone.pending,
    };
    final String label = switch (request.status) {
      'paid' => l10n.payoutStatePaid,
      'failed' => l10n.payoutStateFailed,
      'rejected' => l10n.payoutStateRejected,
      'processing' => l10n.payoutStateProcessing,
      _ => l10n.payoutStateRequested,
    };
    return SectionCard(
      title: l10n.payoutRequestsRow,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xxs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              MoneyText(request.amount,
                  arabic: arabic,
                  style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
              StatusBadge(label: label, tone: tone, dense: true),
            ],
          ),
          const SizedBox(height: AppSpacing.xxs),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xxs,
            children: <Widget>[
              Text(
                l10n.payoutRequestedOn(
                    CairoDate.dayOrDate(request.requestedAt, arabic: arabic)),
                style: text.bodySmall?.copyWith(color: AppColors.inkMuted),
              ),
              if (request.destination != null)
                Text(_mask(request.destination!),
                    style: text.bodySmall?.copyWith(color: AppColors.inkMuted)),
              if (request.reference != null && request.reference!.isNotEmpty)
                Text(request.reference!, style: text.bodySmall),
            ],
          ),
          if (request.isFailed && (request.failureReason ?? '').isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.xxs),
              child: Text(l10n.payoutFailedReason(request.failureReason!),
                  style: text.bodySmall?.copyWith(color: AppColors.danger)),
            ),
        ],
      ),
    );
  }

  /// A destination is a phone number or a handle: show the ends, hide the middle.
  static String _mask(String value) {
    if (value.length <= 4) return value;
    final String tail = value.substring(value.length - 3);
    return '${value.substring(0, 2)}•••$tail';
  }
}
