import 'package:movzi_app/core/material.dart';

import '../../core/formatting/money_format.dart';

/// Money, formatted once, in one place. Every price in the app goes through
/// this widget so a stray `toString()` can never put "1250.0" on a screen.
class MoneyText extends StatelessWidget {
  const MoneyText(
    this.amount, {
    required this.arabic,
    this.style,
    this.color,
    this.signed = false,
    this.compact = false,
    super.key,
  });

  final int amount;
  final bool arabic;
  final TextStyle? style;
  final Color? color;
  final bool signed;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final String text = signed
        ? MoneyFormat.signedEgp(amount, arabic: arabic)
        : (compact
            ? MoneyFormat.egpCompact(amount, arabic: arabic)
            : MoneyFormat.egp(amount, arabic: arabic));
    return Text(
      text,
      style: (style ?? Theme.of(context).textTheme.titleMedium)?.copyWith(color: color),
      // A price keeps its own direction so "1,250 ج.م" never reorders around
      // neighbouring punctuation, and so the minus sign of an English ledger
      // row stays in front of the amount.
      textDirection: arabic ? TextDirection.rtl : TextDirection.ltr,
      textAlign: TextAlign.start,
    );
  }
}
