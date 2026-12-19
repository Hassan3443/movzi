/// Arabic counts change the word, not just the number.
///
/// «3 نقلات» and «11 نقلة» are the same quantity in two different shapes, and a
/// screen that prints «3 نقلة» reads as translated rather than written. The
/// categories are the ones Arabic actually uses: zero, one, two, a few (3–10),
/// many (11–99), and the singular again from 100 up.
enum ArabicPlural { zero, one, two, few, many, other }

ArabicPlural arabicPluralOf(int count) {
  final int n = count.abs();
  if (n == 0) return ArabicPlural.zero;
  if (n == 1) return ArabicPlural.one;
  if (n == 2) return ArabicPlural.two;
  final int mod100 = n % 100;
  if (mod100 >= 3 && mod100 <= 10) return ArabicPlural.few;
  if (mod100 >= 11 && mod100 <= 99) return ArabicPlural.many;
  return ArabicPlural.other;
}

/// Picks the sentence for a count. Every form is written out in the catalogue;
/// nothing here builds Arabic by pasting a number onto a noun.
String pluralAr(
  int count, {
  required String zero,
  required String one,
  required String two,
  required String few,
  required String many,
  required String other,
}) {
  switch (arabicPluralOf(count)) {
    case ArabicPlural.zero:
      return zero;
    case ArabicPlural.one:
      return one;
    case ArabicPlural.two:
      return two;
    case ArabicPlural.few:
      return few;
    case ArabicPlural.many:
      return many;
    case ArabicPlural.other:
      return other;
  }
}
