import 'package:movzi_app/core/material.dart';

import '../../core/theme/tokens.dart';
import '../../data/models/job.dart';
import '../../l10n/app_localizations.dart';
import '../shared/job_card.dart' show MoveRef;
import '../shared/money_text.dart';
import '../shared/zone_label.dart';

/// One payment in the history: how it was paid, which move it was, when, and
/// what it cost - in that reading order, not amount first.
class PaymentTransactionTile extends StatelessWidget {
  const PaymentTransactionTile({
    required this.job,
    required this.arabic,
    required this.dateLabel,
    this.onTap,
    this.trailing,
    super.key,
  });

  final Job job;
  final bool arabic;
  final String dateLabel;
  final VoidCallback? onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final bool cash = job.isCashOnDelivery;
    final String from = job.pickupLabel(arabic, '').trim().isEmpty
        ? (job.pickupAddress?.trim() ?? l10n.pickupUnavailable)
        : job.pickupLabel(arabic, '');
    final String to = job.dropoffLabel(arabic, '').trim().isEmpty
        ? (job.dropoffAddress?.trim() ?? l10n.dropoffUnavailable)
        : job.dropoffLabel(arabic, '');

    return InkWell(
      key: ValueKey<String>('wallet-row-${job.id}'),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: <Widget>[
            Container(
              width: 42,
              height: 42,
              decoration: const BoxDecoration(
                color: AppColors.greenTint,
                shape: BoxShape.circle,
              ),
              child: Icon(
                cash ? Icons.payments_rounded : Icons.credit_card_rounded,
                size: AppSpacing.iconMd,
                color: AppColors.deepGreen,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    arabic ? '$from إلى $to' : '$from to $to',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyLarge
                        ?.copyWith(fontSize: 15, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${cash ? l10n.payCash : l10n.payOnline} · $dateLabel',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(color: AppColors.inkMuted),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: <Widget>[
                MoneyText(job.total,
                    arabic: arabic,
                    style: theme.textTheme.titleMedium
                        ?.copyWith(fontSize: 17, fontWeight: FontWeight.w700)),
                const SizedBox(height: 2),
                Text('#${MoveRef.shortRef(job.id).toUpperCase()}',
                    textDirection: TextDirection.ltr,
                    style: theme.textTheme.labelSmall
                        ?.copyWith(fontSize: 12, color: AppColors.inkMuted)),
              ],
            ),
            if (trailing != null) trailing!,
          ],
        ),
      ),
    );
  }
}
