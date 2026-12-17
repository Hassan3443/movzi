import json, re, collections, io

# Run from apps/movzi_app/lib/l10n:
#   python3 ../../tool/gen_l10n.py


en = json.load(open('app_en.arb'), object_pairs_hook=collections.OrderedDict)
ar = json.load(open('app_ar.arb'), object_pairs_hook=collections.OrderedDict)

keys = [k for k in en if not k.startswith('@')]

def dart_lit(s):
    return '"' + s.replace('\\', '\\\\').replace('"', '\\"').replace('$', '\\$') + '"'

out = io.StringIO()
out.write('''// GENERATED from lib/l10n/app_ar.arb and app_en.arb.
// Regenerate by running the repo's own generator from lib/l10n:
//   python3 ../../tool/gen_l10n.py
// There is deliberately no l10n.yaml: Flutter's gen-l10n emits a different class
// without the isArabic getter that the app calls, so `pub get` must not touch
// this file. Hand-edits here are lost.
//
// Arabic is the default: [supportedLocales] puts ar first, and the fallback
// catalogue is Arabic. English is complete, not a partial translation.

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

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

# getters / methods
for k in keys:
    val = en[k]
    holders = sorted(set(re.findall(r'\{(\w+)\}', val)))
    if not holders:
        out.write('  String get %s => _s(%s);\n' % (k, dart_lit(k)))
    else:
        params = ', '.join('String %s' % h for h in holders)
        body = '_s(%s)' % dart_lit(k)
        for h in holders:
            body += ".replaceAll('{%s}', %s)" % (h, h)
        out.write('  String %s(%s) => %s;\n' % (k, params, body))

out.write('\n  static const Map<String, Map<String, String>> _catalog = '
          '<String, Map<String, String>>{\n')
for code, table in (('ar', ar), ('en', en)):
    out.write("    '%s': <String, String>{\n" % code)
    for k in keys:
        out.write('      %s: %s,\n' % (dart_lit(k), dart_lit(table[k])))
    out.write('    },\n')
out.write('  };\n}\n')
out.write('''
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
open('app_localizations.dart', 'w').write(out.getvalue())
print('wrote app_localizations.dart', len(out.getvalue()), 'bytes')
