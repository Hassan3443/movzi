import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// An image that fails to load must say so.
///
/// A branch that renders nothing is how a screen lies by omission: a payout card
/// hid itself this way, and a driver's photo left a gap with no reason in it. The
/// rule is a test rather than a comment, because the next errorBuilder someone
/// writes is the one that breaks it.
void main() {
  test('no errorBuilder renders nothing', () {
    final List<String> offenders = <String>[];
    for (final FileSystemEntity entity
        in Directory('lib/ui').listSync(recursive: true, followLinks: false)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      final String source = entity.readAsStringSync();
      if (source.contains('errorBuilder') &&
          RegExp(r'errorBuilder:\s*\([^)]*\)\s*=>\s*const SizedBox\.shrink\(\)')
              .hasMatch(source)) {
        offenders.add(entity.path);
      }
    }
    expect(offenders, isEmpty,
        reason: 'These files render nothing when an image fails:\n${offenders.join('\n')}');
  });
}
