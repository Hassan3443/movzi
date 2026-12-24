import 'package:intl/intl.dart';

/// EGP formatting. The API stores and sends whole pounds as integers: the
/// commission is rounded on the server (`Math.round(total * 0.15)`), so a
/// payout is a whole pound and no piastre is ever truncated on the way to the
/// screen. Every formatter here takes an `int` for that reason, and none of them
/// divides by 100 - a value that looked like "361.25 printed as 361" was a
/// fixture written in piastres, not a fractional amount being dropped.
///
/// Digits are Latin in both locales on purpose: Egyptian price boards, bank
/// apps and receipts use Latin digits, and mixing Arabic-Indic digits into a
/// price next to a Latin-digit odometer reads as two different numbers.
abstract final class MoneyFormat {
  static final NumberFormat _grouped = NumberFormat.decimalPattern('en_US');

  /// `1,250 ج.م` in Arabic, `EGP 1,250` in English.
  static String egp(int amount, {required bool arabic}) {
    final String digits = _grouped.format(amount);
    return arabic ? '$digits ج.م' : 'EGP $digits';
  }

  /// The same amount as words a screen reader can read in one breath: "850 جنيه".
  /// The visible `850 ج.م` is two tokens with a currency mark, and a reader that
  /// spells it out gives a number, a pause and two letters (audit page 12).
  static String spoken(int amount, {required bool arabic}) {
    final String digits = _grouped.format(amount);
    return arabic ? '$digits جنيه مصري' : '$digits Egyptian pounds';
  }

  /// Compact form for dense rows: `1.2 ألف ج.م` above 10,000.
  static String egpCompact(int amount, {required bool arabic}) {
    if (amount.abs() < 10000) {
      return egp(amount, arabic: arabic);
    }
    final double thousands = amount / 1000;
    final String digits = NumberFormat('#,##0.#', 'en_US').format(thousands);
    return arabic ? '$digits ألف ج.م' : 'EGP $digits k';
  }

  /// Signed amount for ledger rows: `+850 ج.م`, `−127 ج.م`.
  static String signedEgp(int amount, {required bool arabic}) {
    final String sign = amount < 0 ? '\u2212' : '+';
    if (arabic) return '\u2066$sign${_grouped.format(amount.abs())}\u2069 ج.م';
    return '$sign${egp(amount.abs(), arabic: false)}';
  }

  /// Plain number with grouping, for distances, counts and percentages.
  static String volume(double value) =>
      NumberFormat('#,##0.##', 'en_US').format(value);

  static String number(num value, {int decimals = 0}) {
    return NumberFormat.decimalPatternDigits(
      locale: 'en_US',
      decimalDigits: decimals,
    ).format(value);
  }

  /// `12.4 كم` / `12.4 km`.
  static String distanceKm(double km, {required bool arabic}) {
    final String value = number(km, decimals: km % 1 == 0 ? 0 : 1);
    return arabic ? '$value كم' : '$value km';
  }
}
