import 'package:flutter/material.dart';

import '../../core/config/vehicle_classes.dart';
import '../../core/formatting/money_format.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../data/models/quote.dart';
import '../../l10n/app_localizations.dart';

/// The three classes, as cards the customer can switch between.
///
/// The estimator picks one and the customer is never asked to choose up front;
/// this is where they change the recommendation if they disagree. A class the
/// server did not price is shown disabled with a dash instead of a number.
class VehicleClassPicker extends StatelessWidget {
  const VehicleClassPicker({
    required this.quote,
    required this.selectedCode,
    required this.onSelected,
    required this.arabic,
    this.enabled = true,
    super.key,
  });

  final Quote quote;
  final String selectedCode;
  final ValueChanged<String> onSelected;
  final bool arabic;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (final VehicleClassInfo info in VehicleCatalog.all)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: _ClassCard(
              info: info,
              arabic: arabic,
              selected: info.code == selectedCode,
              recommended: info.code == quote.vehicle.code,
              price: _priceFor(info.code),
              enabled: enabled && _priceFor(info.code) != null,
              onTap: () => onSelected(info.code),
              recommendedLabel: l10n.recommendedVehicle,
              capacityLabel: l10n.vehicleCapacity(
                MoneyFormat.number(info.payloadKg),
                MoneyFormat.number(info.volumeM3),
              ),
            ),
          ),
      ],
    );
  }

  /// The chosen class always has a total; the others only when the server
  /// offered them as alternatives.
  int? _priceFor(String code) {
    if (code == quote.vehicle.code) {
      return quote.total;
    }
    for (final QuoteAlternative alternative in quote.alternatives) {
      if (alternative.vehicleCode == code) {
        return alternative.total;
      }
    }
    return null;
  }
}

class _ClassCard extends StatelessWidget {
  const _ClassCard({
    required this.info,
    required this.arabic,
    required this.selected,
    required this.recommended,
    required this.price,
    required this.enabled,
    required this.onTap,
    required this.recommendedLabel,
    required this.capacityLabel,
  });

  final VehicleClassInfo info;
  final bool arabic;
  final bool selected;
  final bool recommended;
  final int? price;
  final bool enabled;
  final VoidCallback onTap;
  final String recommendedLabel;
  final String capacityLabel;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final Color border = selected
        ? AppColors.deepGreen
        : (enabled ? AppColors.divider : AppColors.divider);
    return Opacity(
      opacity: enabled ? 1 : 0.55,
      child: Material(
        color: selected ? AppColors.limeTint : AppColors.surface,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        child: InkWell(
          onTap: enabled ? onTap : null,
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          child: Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
              border: Border.all(color: border, width: selected ? 2 : 1),
            ),
            child: Row(
              children: <Widget>[
                Icon(
                  info.code == 'V3'
                      ? Icons.local_shipping_rounded
                      : (info.code == 'V2' ? Icons.airport_shuttle_rounded : Icons.delivery_dining_rounded),
                  size: 28,
                  color: AppColors.deepGreen,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Flexible(
                            child: Text(
                              info.name(arabic: arabic),
                              style: text.titleMedium,
                            ),
                          ),
                          if (recommended) ...<Widget>[
                            const SizedBox(width: AppSpacing.xs),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.xs,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.deepGreen,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                recommendedLabel,
                                style: text.labelSmall?.copyWith(
                                  color: AppColors.onDark,
                                  fontSize: 10,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(capacityLabel, style: text.bodySmall),
                      Text(
                        info.description(arabic: arabic),
                        style: text.bodySmall?.copyWith(color: AppColors.inkMuted),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Text(
                  price == null
                      ? '—'
                      : MoneyFormat.egp(price!, arabic: arabic),
                  style: text.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: enabled ? AppColors.deepGreen : AppColors.inkMuted,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
