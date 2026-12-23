import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Every character the app can print has to be one the app's own fonts can draw.
///
/// A missing glyph does not fail the compiler, the analyser or a widget test: the
/// string is valid, the font is valid, and the phone draws a box in the middle of
/// a sentence. That is how an arrow got into the contact page twice, once fixed by
/// editing the string that showed it. This runs the check over both catalogues and
/// every Arabic-bearing literal under lib/ so the next one fails here instead.
void main() {
  test('every user-facing character is drawn by a bundled font', () {
    final candidates = Platform.isWindows
        ? <String>['py', 'python', 'python3']
        : <String>['python3', 'python'];
    for (final executable in candidates) {
      final args = <String>[if (executable == 'py') '-3'];
      try {
        final probe = Process.runSync(executable, [...args, '--version']);
        if (probe.exitCode != 0 ||
            !'${probe.stdout}${probe.stderr}'.contains('Python 3.')) {
          continue;
        }
      } on ProcessException {
        continue;
      }
      final result = Process.runSync(
        executable, [...args, '-X', 'utf8', 'tool/check_glyphs.py'],
        stdoutEncoding: utf8, stderrEncoding: utf8,
      );
      expect(result.exitCode, 0,
          reason: '${result.stdout}${result.stderr}');
      return;
    }
    markTestSkipped('Python 3 not available for tool/check_glyphs.py');
  });
}
