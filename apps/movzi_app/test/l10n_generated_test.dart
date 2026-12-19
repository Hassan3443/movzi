import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The build check the report asks for: regenerate the localisations into a buffer and
/// diff them against the checked-in file. A drift between the catalogues and the Dart
/// class fails here instead of shipping a screen that renders a key name.
void main() {
  test('the generated localisations match the catalogues', () {
    final String python = <String>['python3', 'python'].firstWhere((String bin) {
          try {
            return Process.runSync(bin, <String>['--version']).exitCode == 0;
          } on ProcessException {
            return false;
          }
        }, orElse: () => '');
    if (python.isEmpty) {
      // No interpreter on this machine: the check is `tool/check_l10n.sh` in CI.
      return;
    }
    final ProcessResult result = Process.runSync(
      python,
      <String>['../../tool/gen_l10n.py', '--check'],
      workingDirectory: 'lib/l10n',
    );
    expect(result.exitCode, 0, reason: '${result.stdout}\n${result.stderr}');
  });
}
