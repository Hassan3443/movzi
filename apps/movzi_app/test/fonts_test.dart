import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

/// Every font the app ships has to be a font.
///
/// All four Tajawal files were once run through a lossy UTF-8 round trip: every
/// byte above 0x7F came back as U+FFFD, the table directory turned to noise, and
/// nothing failed at build time - the browser simply fell back to its own Arabic
/// face, so the app was reviewed and shipped in a typeface it never chose. This
/// test is the guard: the files parse, the tables point inside the file, and the
/// face actually has Arabic in it.

class _Ttf {
  _Ttf(this.bytes);

  final Uint8List bytes;

  int _u16(int at) => (bytes[at] << 8) | bytes[at + 1];
  int _u32(int at) => (bytes[at] << 24) | (bytes[at + 1] << 16) | (bytes[at + 2] << 8) | bytes[at + 3];

  void validate() {
    expect(bytes.length, greaterThan(1000), reason: 'a font of this size is a stub');
    final int magic = _u32(0);
    expect(magic == 0x00010000 || magic == 0x4F54544F, isTrue,
        reason: 'not a TrueType or OpenType file: magic ${magic.toRadixString(16)}');
    final int tables = _u16(4);
    expect(tables, inInclusiveRange(6, 64), reason: 'a table directory of $tables entries is not a font');
    for (int i = 0; i < tables; i++) {
      final int record = 12 + i * 16;
      final int offset = _u32(record + 8);
      final int length = _u32(record + 12);
      expect(offset + length, lessThanOrEqualTo(bytes.length),
          reason: 'table ${i} runs past the end of the file at $offset+$length of ${bytes.length}');
    }
    // The replacement character, anywhere in a binary file, means the bytes have
    // been through a text encoding. No font contains that sequence by accident.
    int replacements = 0;
    for (int i = 0; i + 2 < bytes.length; i++) {
      if (bytes[i] == 0xEF && bytes[i + 1] == 0xBF && bytes[i + 2] == 0xBD) replacements++;
    }
    expect(replacements, 0, reason: 'U+FFFD bytes found $replacements times: this file was text-mangled');
  }

  /// True when the cmap maps this code point to a real glyph.
  bool hasCodePoint(int codePoint) {
    final int tables = _u16(4);
    int? cmap;
    for (int i = 0; i < tables; i++) {
      final int record = 12 + i * 16;
      if (String.fromCharCodes(bytes.sublist(record, record + 4)) == 'cmap') {
        cmap = _u32(record + 8);
      }
    }
    if (cmap == null) return false;
    final int subtables = _u16(cmap + 2);
    for (int i = 0; i < subtables; i++) {
      final int rec = cmap + 4 + i * 8;
      final int sub = cmap + _u32(rec + 4);
      if (_u16(sub) != 4) continue; // format 4 is what Arabic sits in
      final int segX2 = _u16(sub + 6);
      final int ends = sub + 14;
      final int starts = ends + segX2 + 2;
      final int deltas = starts + segX2;
      final int ranges = deltas + segX2;
      for (int s = 0; s < segX2; s += 2) {
        final int end = _u16(ends + s);
        final int start = _u16(starts + s);
        if (codePoint < start || codePoint > end) continue;
        final int delta = _u16(deltas + s);
        final int rangeOffset = _u16(ranges + s);
        if (rangeOffset == 0) return ((codePoint + delta) & 0xFFFF) != 0;
        final int glyphAt = ranges + s + rangeOffset + (codePoint - start) * 2;
        if (glyphAt + 1 >= bytes.length) return false;
        final int glyph = _u16(glyphAt);
        return glyph != 0 && ((glyph + delta) & 0xFFFF) != 0;
      }
    }
    return false;
  }
}

void main() {
  final Directory dir = Directory('assets/fonts');
  final List<File> fonts = dir
      .listSync()
      .whereType<File>()
      .where((File f) => f.path.endsWith('.ttf') || f.path.endsWith('.otf'))
      .toList();

  test('the app ships fonts at all', () {
    expect(fonts, isNotEmpty);
  });

  for (final File file in fonts) {
    final String name = file.uri.pathSegments.last;
    test('$name parses and carries Arabic', () {
      final _Ttf ttf = _Ttf(file.readAsBytesSync());
      ttf.validate();
      // ج and ة: a letter and the feminine ending, the two shapes that prove
      // the Arabic block is in the cmap at all. Presentation forms are not
      // checked - Tajawal joins through GSUB, so it carries none.
      for (final int cp in <int>[0x062C, 0x0629]) {
        expect(ttf.hasCodePoint(cp), isTrue,
            reason: '$name has no glyph for U+${cp.toRadixString(16).toUpperCase()}');
      }
    });
  }
}
