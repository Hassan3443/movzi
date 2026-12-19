import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// One numeral system for the whole product: Latin digits, in Arabic and in
/// English, for money, counts and dates alike.
///
/// Egyptian apps print Latin digits, the API sends whole pounds as integers, and
/// a screen that mixes «٢» into a column of «2» reads as two different numbers.
/// The rule lives here as a test rather than in a comment, because the next
/// string someone writes is the one that breaks it.
void main() {
  test('the Arabic catalogue uses Latin digits only', () {
    final String source = File('lib/l10n/app_localizations.dart').readAsStringSync();
    final int start = source.indexOf("'ar': <String, String>{");
    final int end = source.indexOf("    'en': <String, String>{", start);
    expect(start, greaterThan(0));
    expect(end, greaterThan(start));
    final List<String> offenders = source
        .substring(start, end)
        .split('\n')
        // Only the catalogue values matter; comments explain the rule in prose.
        .where((String line) => line.trimLeft().startsWith('"'))
        .where((String line) => RegExp('[٠-٩]').hasMatch(line))
        .toList(growable: false);
    expect(offenders, isEmpty,
        reason: 'Arabic-Indic digits in the Arabic catalogue:\n${offenders.join('\n')}');
  });
}
