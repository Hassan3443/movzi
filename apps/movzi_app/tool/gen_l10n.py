import json, collections, sys, os, difflib, re

# Run from apps/movzi_app/lib/l10n:
#   python3 ../../tool/gen_l10n.py            write app_localizations.dart
#   python3 ../../tool/gen_l10n.py --check    regenerate in memory and diff; non-zero on a difference
#
# Audit page 12: the old generator derived its keys from app_en.arb alone, so a key that
# existed only in the Arabic catalogue (or was added to the Dart file by hand) silently
# disappeared from the output on the next run. It now takes the union of both catalogues,
# refuses to write when a key is missing on one side, and --check makes a regeneration
# that changes anything a loud failure instead of a quiet diff nobody reads.

HERE = os.path.dirname(os.path.abspath(__file__))
CUSTOM_PART = os.path.join(HERE, 'l10n_custom.part')

en = json.load(open('app_en.arb'), object_pairs_hook=collections.OrderedDict)
ar = json.load(open('app_ar.arb'), object_pairs_hook=collections.OrderedDict)

def keys_of(table):
    return [k for k in table if not k.startswith('@')]

en_keys = keys_of(en)
ar_keys = keys_of(ar)
# Union, in a stable order: English order first, then anything only Arabic has.
keys = list(en_keys) + [k for k in ar_keys if k not in en_keys]

missing_en = [k for k in keys if k not in en]
missing_ar = [k for k in keys if k not in ar]
if missing_en or missing_ar:
    # A key in one language and not the other is the bug this file is here to prevent:
    # the app would show a key name instead of a sentence.
    for k in missing_en:
        print('missing from app_en.arb: %s' % k, file=sys.stderr)
    for k in missing_ar:
        print('missing from app_ar.arb: %s' % k, file=sys.stderr)
    sys.exit(1)

# The methods that are not a plain substitution (plural selection, a couple of switches)
# live in tool/l10n_custom.part and are spliced in verbatim, so a regeneration cannot
# delete them.
with open(CUSTOM_PART, encoding='utf8') as f:
    CUSTOM_BLOCK = f.read()
CUSTOM_KEYS = set()
for line in CUSTOM_BLOCK.splitlines():
    m = re.match(r'\s+String (?:get )?(\w+)\(', line)
    if m:
        CUSTOM_KEYS.add(m.group(1))


def dart_lit(s):
    return '"' + s.replace('\\', '\\\\').replace('"', '\\"').replace('$', '\\$') + '"'


def holders_of(value):
    out = []
    for token in value.split('{'):
        if '}' in token:
            name = token.split('}')[0].strip()
            if name and name.replace('_', '').isalnum() and name not in out:
                out.append(name)
    return out


def render():
    out = []
    out.append('''// GENERATED from lib/l10n/app_ar.arb and app_en.arb. Do not edit by hand.
// Regenerate by running the repo's own generator from lib/l10n:
//   python3 ../../tool/gen_l10n.py
// Check that a regeneration changes nothing:
//   python3 ../../tool/gen_l10n.py --check
// There is deliberately no l10n.yaml: Flutter's gen-l10n emits a different class
// without the isArabic getter that the app calls, so `pub get` must not touch
// this file.
//
// Arabic is the default: [supportedLocales] puts ar first, and the fallback
// catalogue is Arabic. English is complete, not a partial translation.

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../core/formatting/money_format.dart';
import '../core/formatting/plural.dart';

class AppLocalizations {
  const AppLocalizations(this.locale);

  final Locale locale;

  static const List<Locale> supportedLocales = <Locale>[
    Locale('ar'),
    Locale('en'),
  ];

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  static AppLocalizations of(BuildContext context) {
    final AppLocalizations? instance =
        Localizations.of<AppLocalizations>(context, AppLocalizations);
    assert(
      instance != null,
      'AppLocalizations.of() called with a context that has no '
      'AppLocalizations above it. Wrap the app in MaterialApp with '
      'AppLocalizations.delegate.',
    );
    return instance!;
  }

  /// True when the active locale is Arabic. Screens use this only for
  /// formatters and for choosing between Arabic and Latin numerals; layout
  /// direction comes from [Directionality], never from this flag.
  bool get isArabic => locale.languageCode == 'ar';

  String _s(String key) {
    final Map<String, String> table =
        _catalog[locale.languageCode] ?? _catalog['ar']!;
    return table[key] ?? _catalog['en']![key] ?? key;
  }

''')
    for k in keys:
        if k in CUSTOM_KEYS:
            # Emitted from the checked-in part file further down, with the helpers.
            continue
        holders = holders_of(en[k])
        if not holders:
            out.append('  String get %s => _s(%s);\n' % (k, dart_lit(k)))
        else:
            params = ', '.join('String %s' % h for h in holders)
            body = '_s(%s)' % dart_lit(k)
            for h in holders:
                body += ".replaceAll('{%s}', %s)" % (h, h)
            out.append('  String %s(%s) => %s;\n' % (k, params, body))

    out.append('\n')
    out.append(CUSTOM_BLOCK)
    out.append('\n  static const Map<String, Map<String, String>> _catalog = '
               '<String, Map<String, String>>{\n')
    for code, table in (('ar', ar), ('en', en)):
        out.append("    '%s': <String, String>{\n" % code)
        for k in keys:
            out.append('      %s: %s,\n' % (dart_lit(k), dart_lit(table[k])))
        out.append('    },\n')
    out.append('  };\n}\n')
    out.append('''
class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) =>
      locale.languageCode == 'ar' || locale.languageCode == 'en';

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(AppLocalizations(locale));
  }

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}
''')
    return ''.join(out)


generated = render()
path = 'app_localizations.dart'

if '--check' in sys.argv:
    current = open(path, encoding='utf8').read()
    if current == generated:
        print('l10n is up to date (%d keys, both languages)' % len(keys))
        sys.exit(0)
    diff = list(
        difflib.unified_diff(
            current.splitlines(keepends=True),
            generated.splitlines(keepends=True),
            fromfile='app_localizations.dart (checked in)',
            tofile='app_localizations.dart (regenerated)',
            n=2,
        )
    )
    print(''.join(diff[:80]), file=sys.stderr)
    print(
        'l10n is stale: the catalogue and the generated file disagree. '
        'Run `python3 ../../tool/gen_l10n.py` and commit the result.',
        file=sys.stderr,
    )
    sys.exit(1)

open(path, 'w', encoding='utf8').write(generated)
print('wrote %s: %d keys, ar %d, en %d' % (path, len(keys), len(ar_keys), len(en_keys)))
