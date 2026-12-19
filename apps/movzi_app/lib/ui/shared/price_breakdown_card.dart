import 'package:movzi_app/core/material.dart';

import '../../core/formatting/money_format.dart';
import '../../core/theme/tokens.dart';
import '../../data/models/quote.dart';
import '../../l10n/app_localizations.dart';
import 'money_text.dart';
import 'section_card.dart';

/// The price, itemised. The customer sees what they pay; the driver sees what
/// they keep after commission. Same widget, one flag, because a breakdown that
/// says different things on the two sides is how disputes start.
class PriceBreakdownCard extends StatelessWidget {
  const PriceBreakdownCard({
    required this.quote,
    required this.arabic,
    this.showDriverSplit = false,
    this.totalOverride,
    this.title,
    super.key,
  });

  final Quote quote;
  final bool arabic;
  final bool showDriverSplit;

  /// The total for the class the customer picked, when it is not the one the
  /// estimator recommended.
  final int? totalOverride;
  final String? title;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final int total = totalOverride ?? quote.total;
    final int commission = quote.commission;

    return SectionCard(
      title: title ?? l10n.priceBreakdownTitle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          for (final QuoteLineItem item in quote.lineItems)
            DetailRow(label: _labelFor(l10n, item), value: _money(item.amount)),
          if (quote.lineItems.isNotEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: AppSpacing.xs),
              child: Divider(height: 1),
            ),
          DetailRow(
            label: l10n.totalLabel,
            value: _money(total),
            emphasized: true,
          ),
          if (showDriverSplit) ...<Widget>[
            const SizedBox(height: AppSpacing.xs),
            DetailRow(
              label: l10n.commissionLabel,
              value: _money(commission),
              valueColor: AppColors.inkMuted,
            ),
            DetailRow(
              label: l10n.driverPayoutLabel,
              value: _money(quote.driverPayout),
              valueColor: AppColors.success,
            ),
          ],
        ],
      ),
    );
  }

  String _money(int amount) => MoneyFormat.egp(amount, arabic: arabic);

  /// The API sends its own labels; a localised label is used when the line
  /// kind is one this build knows, so the breakdown is not half English.
  ///
  /// When the kind is one this build does not know, the server's label is used
  /// rather than «رسوم أخرى»: three unrelated charges - the fare, the distance
  /// and the minimum-fare top-up - were all printed under that one word, and a
  /// breakdown whose lines all say "other" is not a breakdown.
  String _labelFor(AppLocalizations l10n, QuoteLineItem item) {
    switch (item.kind) {
      case 'base':
        return l10n.baseFare;
      case 'distance':
        return l10n.distanceCharge;
      case 'loading':
        return l10n.loadingHelp;
      case 'stairs':
        return l10n.stairsCharge;
      case 'waiting':
        return l10n.waitingCharge;
      case 'return':
        return l10n.returnLeg;
      default:
        final String? server = arabic ? item.labelAr : item.label;
        return server != null && server.trim().isNotEmpty ? server : item.label;
    }
  }
}

/// A small price pill used in lists: "1,250 ج.م" on a lime ground.
class PricePill extends StatelessWidget {
  const PricePill({required this.amount, required this.arabic, super.key});

  final int amount;
  final bool arabic;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xxs,
      ),
      decoration: BoxDecoration(
        color: AppColors.limeTint,
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
      ),
      child: MoneyText(
        amount,
        arabic: arabic,
        style: Theme.of(context).textTheme.titleSmall?.copyWith(
              color: AppColors.deepGreen,
              fontWeight: FontWeight.w700,
            ),
      ),
    );
  }
}
