import 'package:movzi_app/core/material.dart';

import '../../core/formatting/money_format.dart';
import '../../core/theme/tokens.dart';

/// What the customer has actually spent, in one compact block.
///
/// The old card was a third of the screen tall and its number was set at
/// display size, which made a payment history look like a dashboard. This is
/// one label, one figure, one line of context and two facts, and it stays a
/// lifetime total: the list below is what the period filter changes.
class PaymentSummaryCard extends StatelessWidget {
  const PaymentSummaryCard({
    required this.label,
    required this.amount,
    required this.hint,
    required this.completedLabel,
    required this.completedValue,
    required this.runningLabel,
    required this.runningValue,
    required this.arabic,
    super.key,
  });

  final String label;
  final int amount;
  final String hint;
  final String completedLabel;
  final String completedValue;
  final String runningLabel;
  final String runningValue;
  final bool arabic;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.deepGreen,
        borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(label,
              style: text.bodyMedium?.copyWith(color: AppColors.onDarkMuted)),
          const SizedBox(height: AppSpacing.xxs),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: RichText(
              textDirection: arabic ? TextDirection.rtl : TextDirection.ltr,
              text: TextSpan(children: <InlineSpan>[
                TextSpan(
                  text: MoneyFormat.egp(amount, arabic: arabic),
                  style: text.headlineMedium?.copyWith(
                    color: AppColors.onDark,
                    fontSize: 32,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ]),
            ),
          ),
          const SizedBox(height: AppSpacing.xxs),
          Text(hint,
              style: text.bodySmall?.copyWith(color: AppColors.onDarkMuted, height: 1.4)),
          const SizedBox(height: AppSpacing.sm),
          Container(height: 1, color: AppColors.onDark.withValues(alpha: 0.14)),
          const SizedBox(height: AppSpacing.sm),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: _Fact(label: completedLabel, value: completedValue, text: text),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: _Fact(label: runningLabel, value: runningValue, text: text),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact({required this.label, required this.value, required this.text});

  final String label;
  final String value;
  final TextTheme text;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(label,
            maxLines: 2,
            style: text.bodySmall?.copyWith(color: AppColors.onDarkMuted)),
        const SizedBox(height: AppSpacing.xxs),
        Text(value,
            style: text.titleSmall?.copyWith(
                color: AppColors.onDark, fontWeight: FontWeight.w600)),
      ],
    );
  }
}
