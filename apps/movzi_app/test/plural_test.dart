import 'package:flutter_test/flutter_test.dart';
import 'package:movzi_app/core/formatting/plural.dart';

void main() {
  test('Arabic counts fall in the right category', () {
    expect(arabicPluralOf(0), ArabicPlural.zero);
    expect(arabicPluralOf(1), ArabicPlural.one);
    expect(arabicPluralOf(2), ArabicPlural.two);
    for (final int n in <int>[3, 4, 7, 10]) {
      expect(arabicPluralOf(n), ArabicPlural.few, reason: '$n');
    }
    for (final int n in <int>[11, 25, 99]) {
      expect(arabicPluralOf(n), ArabicPlural.many, reason: '$n');
    }
    for (final int n in <int>[100, 101, 102]) {
      expect(arabicPluralOf(n), ArabicPlural.other, reason: '$n');
    }
    // The category looks at the last two digits, not the whole number.
    expect(arabicPluralOf(103), ArabicPlural.few);
    expect(arabicPluralOf(111), ArabicPlural.many);
  });

  test('the sentence follows the category', () {
    String moves(int n) => pluralAr(
          n,
          zero: 'مفيش نقلات',
          one: 'نقلة واحدة',
          two: 'نقلتين',
          few: '$n نقلات',
          many: '$n نقلة',
          other: '$n نقلة',
        );
    expect(moves(0), 'مفيش نقلات');
    expect(moves(1), 'نقلة واحدة');
    expect(moves(2), 'نقلتين');
    expect(moves(3), '3 نقلات');
    expect(moves(11), '11 نقلة');
    expect(moves(100), '100 نقلة');
  });
}
