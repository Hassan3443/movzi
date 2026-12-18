/// Egyptian plates, as drivers write them. Letters may be Arabic or Latin and
/// digits Arabic-Indic or Latin, so a plate is normalised to one shape before it
/// is checked: Arabic-Indic digits become Latin, Latin letters are upper-cased,
/// and the parts are separated by a single space.
library;

const String _arabicIndic = '٠١٢٣٤٥٦٧٨٩';
const String _extendedIndic = '۰۱۲۳۴۵۶۷۸۹';

/// Digits a driver may type, mapped to the Latin digit we store.
String normaliseDigits(String input) => input
    .replaceAllMapped(RegExp('[٠-٩]'), (Match m) => _arabicIndic.indexOf(m[0]!).toString())
    .replaceAllMapped(RegExp('[۰-۹]'), (Match m) => _extendedIndic.indexOf(m[0]!).toString());

String normalisePlate(String input) {
  final String cleaned = normaliseDigits(input)
      .replaceAll(RegExp('[أإآ]'), 'ا')
      .replaceAll('ى', 'ي')
      .toUpperCase()
      .replaceAll(RegExp(r'[^0-9A-Z\u0621-\u064A\s]+'), ' ')
      .trim()
      .replaceAll(RegExp(r'\s+'), ' ');
  // The letters keep the spacing he wrote, and the digits follow after one space.
  final RegExpMatch? m =
      RegExp(r'^([\u0621-\u064AA-Z][\u0621-\u064AA-Z\s]*?)\s*([0-9]+)$').firstMatch(cleaned);
  if (m != null) return '${m[1]!.trim()} ${m[2]}';
  return cleaned;
}

/// Two to six letters and two to six digits, one group of each. Loose on the
/// letters because Egyptian plates use two to four; firm on the digits, because
/// a plate with no numbers is a typo.
bool isValidPlate(String input) =>
    RegExp(r'^[\u0621-\u064AA-Z](?:\s?[\u0621-\u064AA-Z]){1,5}\s[0-9]{2,6}$')
        .hasMatch(normalisePlate(input));
