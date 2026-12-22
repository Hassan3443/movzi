/// A written address and the floor selector answer the same question.
///
/// Customers type the floor into the address out of habit - «٧ شارع ٢٧،
/// المعادي، الدور الثالث» - and then leave the selector on its default. The
/// screen then states two different floors for one door: the addresses step
/// showed exactly that, «الدور الثالث» over a selector reading «أرضي»
/// (Hassan, section 12). One of the two has to carry the fact, and the
/// structured one does, because it is the one the app can act on.
///
/// This reads the floor out of the text and removes it, so the selector is the
/// only place a floor is stated and the two cannot disagree.
abstract final class AddressFloor {
  /// The Arabic floor words a customer writes, with the spellings that reach
  /// the field from a keyboard: «التالت» and «الثالث», «أرضي» and «الارضي».
  static const Map<String, int> _words = <String, int>{
    'ارضي': 0, 'أرضي': 0, 'ارضى': 0, 'أرضى': 0,
    'الارضي': 0, 'الأرضي': 0, 'الارضى': 0, 'الأرضى': 0,
    'الاول': 1, 'الأول': 1, 'اول': 1, 'أول': 1,
    'التاني': 2, 'الثاني': 2, 'تاني': 2, 'ثاني': 2,
    'التالت': 3, 'الثالث': 3, 'تالت': 3, 'ثالث': 3,
    'الرابع': 4, 'رابع': 4,
    'الخامس': 5, 'خامس': 5,
    'السادس': 6, 'سادس': 6,
    'السابع': 7, 'سابع': 7,
    'الثامن': 8, 'ثامن': 8,
    'التاسع': 9, 'تاسع': 9,
    'العاشر': 10, 'عاشر': 10,
    'الحادي عشر': 11, 'الحادى عشر': 11, 'الحداشر': 11,
    'الثاني عشر': 12, 'الثانى عشر': 12, 'التاني عشر': 12,
    'الثالث عشر': 13, 'الرابع عشر': 14, 'الخامس عشر': 15,
    'السادس عشر': 16, 'السابع عشر': 17, 'الثامن عشر': 18,
    'التاسع عشر': 19, 'العشرين': 20,
  };

  /// «الدور», «دور», «الطابق», «طابق». The floor is the word that follows.
  static final RegExp _key = RegExp(r'(?:ال)?(?:دور|طابق)');

  static final RegExp _separators = RegExp(r'[\s،,\-–/]');

  static final RegExp _separatorsAtEnd = RegExp(r'[\s،,\-–/]+$');

  static final RegExp _separatorsAtStart = RegExp(r'^[\s،,\-–/]+');

  /// The floor a written address names, or null when it names none.
  static int? read(String text) => _find(text)?.floor;

  /// The address with the floor it names taken out, because the selector says
  /// it. Text with no floor in it comes back untouched.
  static String strip(String text) {
    final _Written? written = _find(text);
    if (written == null) {
      return text;
    }
    final String before = text
        .substring(0, written.start)
        .replaceAll(_separatorsAtEnd, '');
    final String after =
        text.substring(written.end).replaceFirst(_separatorsAtStart, '');
    final String joined = <String>[before, after].where((String s) => s.isNotEmpty).join('، ');
    return joined.isEmpty ? '' : joined;
  }

  static _Written? _find(String text) {
    for (final RegExpMatch match in _key.allMatches(text)) {
      final String rest = text.substring(match.end);
      // «رقم» is the customer spelling out which number the floor is.
      final String afterNumber = rest.replaceFirst(RegExp(r'^\s*(?:رقم\s+)?'), '');
      final int lead = rest.length - afterNumber.length;
      final List<String> words = afterNumber.split(RegExp(r'\s+'));
      for (int take = 2; take >= 1; take--) {
        if (words.length < take) {
          continue;
        }
        final String phrase = words.take(take).join(' ');
        final int? floor = _value(phrase);
        if (floor == null) {
          continue;
        }
        int end = match.end + lead + phrase.length;
        while (end < text.length && _separators.hasMatch(text[end])) {
          end++;
        }
        return _Written(floor, match.start, end);
      }
    }
    return null;
  }

  static int? _value(String phrase) {
    final String cleaned = phrase.replaceAll(RegExp(r'[.،,\-–]+$'), '');
    final int? digits = int.tryParse(_latinDigits(cleaned));
    if (digits != null) {
      return digits;
    }
    return _words[cleaned];
  }

  /// Arabic-Indic digits reach a field as often as Latin ones.
  static String _latinDigits(String text) {
    const String arabicIndic = '٠١٢٣٤٥٦٧٨٩';
    final StringBuffer out = StringBuffer();
    for (final int rune in text.runes) {
      final int index = arabicIndic.indexOf(String.fromCharCode(rune));
      out.write(index < 0 ? String.fromCharCode(rune) : '$index');
    }
    return out.toString();
  }
}

class _Written {
  const _Written(this.floor, this.start, this.end);

  final int floor;
  final int start;
  final int end;
}
