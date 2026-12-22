import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Audit page 12: the generator derived its keys from app_en.arb alone, so a string that
/// existed in one catalogue and not the other disappeared from the output. These checks
/// are the acceptance the report asks for: both languages carry the same keys, and every
/// string the UI asks for exists in both.
void main() {
  final File arFile = File('lib/l10n/app_ar.arb');
  final File enFile = File('lib/l10n/app_en.arb');

  Set<String> keysOf(File file) {
    final Map<String, Object?> json =
        jsonDecode(file.readAsStringSync()) as Map<String, Object?>;
    return json.keys.where((String key) => !key.startsWith('@')).toSet();
  }

  test('both catalogues carry the same keys', () {
    final Set<String> ar = keysOf(arFile);
    final Set<String> en = keysOf(enFile);
    expect(en.difference(ar), isEmpty, reason: 'keys in English only');
    expect(ar.difference(en), isEmpty, reason: 'keys in Arabic only');
    expect(ar.length, greaterThan(600));
  });

  test('every string the UI asks for exists in both languages', () {
    // A string is valid when the catalogue carries it OR the localisation class declares
    // it as a method (the plural helpers and the few switches are code, not copy).
    final Set<String> keys = keysOf(arFile)..addAll(keysOf(enFile));
    final RegExp declared = RegExp(r'String (?:get )?(\w+)');
    for (final String path in <String>[
      'lib/l10n/app_localizations.dart',
      'tool/l10n_custom.part',
    ]) {
      final File file = File(path);
      if (!file.existsSync()) continue;
      for (final RegExpMatch match in declared.allMatches(file.readAsStringSync())) {
        keys.add(match.group(1)!);
      }
    }
    final RegExp usage = RegExp(r'\b(?:l|l10n|l10nOf|loc|t)\.([a-z][A-Za-z0-9_]*)');
    final Set<String> missing = <String>{};
    final Set<String> used = <String>{};

    for (final FileSystemEntity entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      // The generated class and its catalogue are the answer, not a call site.
      if (entity.path.replaceAll('\\', '/').contains('lib/l10n/')) continue;
      final String source = entity.readAsStringSync();
      for (final RegExpMatch match in usage.allMatches(source)) {
        final String name = match.group(1)!;
        // Only names that look like a localisation key are judged: a widget's own
        // variable called `l.something` is not a string.
        if (name == 'isArabic' || name == 'of' || name == 'delegate') continue;
        if (keys.contains(name)) {
          used.add(name);
          continue;
        }
        // A name used on a localisation object but absent from both catalogues is a
        // string the app will render as its own key.
        final String line = source.substring(
          source.lastIndexOf('\n', match.start) + 1,
          source.indexOf('\n', match.end) == -1 ? source.length : source.indexOf('\n', match.end),
        );
        if (line.contains('l10n.') || line.contains('l.') || line.contains('loc.')) {
          missing.add(name);
        }
      }
    }

    expect(used.length, greaterThan(300), reason: 'the scan found almost no strings');
    // Names that are members of something else (a controller, a model) are filtered by
    // the allowlist below; anything else is a string the catalogues do not carry.
    const Set<String> notStrings = <String>{
      // Job / wallet / status members reached through a variable named `l` or `l10n`.
      'length',
      'isEmpty',
      'first',
      'last',
    };
    expect(missing.difference(notStrings), isEmpty, reason: 'strings missing from the catalogues');
  });
}
