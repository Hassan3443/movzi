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
    final ProcessResult result = Process.runSync(
      'python3',
      <String>['tool/check_glyphs.py'],
      workingDirectory: Directory.current.path,
    );
    // A machine without Python is not a missing glyph: skip rather than fail on
    // the toolchain, and say so in the output.
    if (result.exitCode == 127 || (result.stderr as String).contains('No such file')) {
      markTestSkipped('python3 not available for tool/check_glyphs.py');
      return;
    }
    expect(
      result.exitCode,
      0,
      reason: '${result.stdout}${result.stderr}',
    );
  });
}
