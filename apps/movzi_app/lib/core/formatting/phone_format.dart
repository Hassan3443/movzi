import 'package:flutter/services.dart';

/// Egyptian mobile numbers, in the shapes people actually type them.
///
/// The API takes one shape: `+201012345678`. Everything else - the local
/// `01012345678`, the bare `1012345678`, `0020...`, spaces, dashes, and digits
/// typed on an Arabic keyboard (٠١٠...) - is the customer's way of writing the
/// same number, and it is this file's job to find that number or say plainly that
/// there is not one.
///
/// A number is valid when it is an Egyptian mobile: the operators' prefixes are
/// 010, 011, 012, 015, and the national number is 10 digits after the country
/// code. Landlines are not accepted - a move is coordinated on a mobile.
abstract final class PhoneFormat {
  static const String countryCode = '+20';
  static const String flag = '🇪🇬';

  static const List<String> _mobilePrefixes = <String>['10', '11', '12', '15'];

  /// Arabic-Indic and Eastern Arabic-Indic digits to Latin. A customer typing on
  /// an Arabic keyboard produces these and expects them to work.
  static String toLatinDigits(String input) {
    final StringBuffer out = StringBuffer();
    for (final int rune in input.runes) {
      if (rune >= 0x0660 && rune <= 0x0669) {
        out.writeCharCode(0x30 + (rune - 0x0660));
      } else if (rune >= 0x06F0 && rune <= 0x06F9) {
        out.writeCharCode(0x30 + (rune - 0x06F0));
      } else {
        out.writeCharCode(rune);
      }
    }
    return out.toString();
  }

  /// The national part (10 digits, starting with the operator prefix) or null.
  static String? national(String input) {
    String digits = toLatinDigits(input).replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) {
      return null;
    }
    // 0020 1012345678 -> 1012345678
    if (digits.startsWith('0020')) {
      digits = digits.substring(4);
    } else if (digits.startsWith('20') && digits.length > 10) {
      digits = digits.substring(2);
    }
    // 01012345678 -> 1012345678
    if (digits.length == 11 && digits.startsWith('0')) {
      digits = digits.substring(1);
    }
    if (digits.length != 10) {
      return null;
    }
    for (final String prefix in _mobilePrefixes) {
      if (digits.startsWith(prefix)) {
        return digits;
      }
    }
    return null;
  }

  /// The one shape the API accepts, or null when this is not an Egyptian mobile.
  static String? e164(String input) {
    final String? digits = national(input);
    return digits == null ? null : '$countryCode$digits';
  }

  /// What the customer sees while typing: `010 1234 5678`, without inventing a
  /// leading zero they did not type. The field keeps the digits it was given and
  /// only groups them, so editing never fights the cursor.
  static String group(String input) {
    final String digits = toLatinDigits(input).replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) {
      return '';
    }
    final StringBuffer out = StringBuffer();
    final String local = digits.startsWith('0') || digits.length <= 10 ? digits : digits.substring(digits.length - 10);
    for (int i = 0; i < local.length; i++) {
      if (i == 3 || i == 7) {
        out.write(' ');
      }
      out.write(local[i]);
    }
    return out.toString();
  }

  /// `+20 10 1234 5678` for display on the verification screen, where the number
  /// is a fact to check rather than something to edit.
  static String pretty(String input) {
    final String? digits = national(input);
    if (digits == null) {
      return input;
    }
    return '$countryCode ${digits.substring(0, 2)} ${digits.substring(2, 6)} ${digits.substring(6)}';
  }
}

/// Keeps a phone field's contents to digits and separators as they are typed, in
/// either digit set, and never longer than an international Egyptian number.
class PhoneInputFormatter extends TextInputFormatter {
  const PhoneInputFormatter();

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final String latin = PhoneFormat.toLatinDigits(newValue.text);
    final StringBuffer kept = StringBuffer();
    for (int i = 0; i < latin.length; i++) {
      final String ch = latin[i];
      if (RegExp(r'[0-9]').hasMatch(ch) || (ch == '+' && kept.isEmpty)) {
        kept.write(ch);
      }
    }
    final String text = kept.toString();
    if (text.length > 16) {
      return oldValue;
    }
    return TextEditingValue(text: text, selection: TextSelection.collapsed(offset: text.length));
  }
}
