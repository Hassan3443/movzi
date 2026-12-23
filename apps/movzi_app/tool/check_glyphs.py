#!/usr/bin/env python3
"""Every character the app can print has to be one the app's own fonts can draw.

A missing glyph is invisible in code review and in a diff: the string is fine,
the font is fine, and the phone shows a box. The bundled Arabic fonts cover
Arabic, Latin and punctuation, but not arrows or dingbats, so a separator like
"←" renders as a tofu box in the middle of a sentence.

Run from apps/movzi_app:

    python3 tool/check_glyphs.py          # exits 1 and lists what is missing
    python3 tool/check_glyphs.py --quiet  # prints nothing when clean

It reads every value in both ARB catalogues and every Arabic-bearing string
literal under lib/, and checks each character against the union of the cmap of
every font in assets/fonts. Icons are not covered: they come from the icon font,
whose codepoints are private-use and never appear in a text literal.
"""

import glob
import json
import os
import re
import sys

from pathlib import Path
from struct import unpack_from


def unicode_cmap(path):
    """Read Unicode BMP and full-Unicode maps from bundled TrueType fonts."""
    data = Path(path).read_bytes()

    def u16(i):
        return unpack_from(">H", data, i)[0]

    def u32(i):
        return unpack_from(">I", data, i)[0]

    offsets = [i for i in range(12, 12 + 16 * u16(4), 16)
               if data[i:i + 4] == b"cmap"]
    if not offsets:
        raise ValueError("No cmap in " + str(path))
    base = u32(offsets[0] + 8)
    result = set()
    seen = set()
    for record in range(base + 4, base + 4 + u16(base + 2) * 8, 8):
        platform, encoding, relative = unpack_from(">HHI", data, record)
        if platform != 0 and not (platform == 3 and encoding in (1, 10)):
            continue
        pos = base + relative
        if pos in seen:
            continue
        seen.add(pos)
        fmt = u16(pos)
        if fmt == 4:
            count = u16(pos + 6) // 2
            for i in range(count):
                end = u16(pos + 14 + 2 * i)
                start = u16(pos + 16 + 2 * (count + i))
                delta = u16(pos + 16 + 2 * (2 * count + i))
                slot = pos + 16 + 2 * (3 * count + i)
                offset = u16(slot)
                for code in range(start, min(end + 1, 0xffff)):
                    glyph = code
                    if offset:
                        glyph = u16(slot + offset + 2 * (code - start))
                        if not glyph:
                            continue
                    if (glyph + delta) & 0xffff:
                        result.add(code)
        elif fmt in (12, 13):
            for i in range(u32(pos + 12)):
                first, last, glyph = unpack_from(">III", data, pos + 16 + 12 * i)
                if fmt == 13 and not glyph:
                    continue
                result.update(range(first + int(glyph == 0), min(last + 1, 0x110000)))
    if not result:
        raise ValueError("Unsupported or empty Unicode cmap in " + str(path))
    return result


ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FONTS = sorted(glob.glob(os.path.join(ROOT, "assets/fonts/*.ttf")))
CATALOGUES = [
    os.path.join(ROOT, "lib/l10n/app_ar.arb"),
    os.path.join(ROOT, "lib/l10n/app_en.arb"),
]
ARABIC = re.compile(r"[\u0600-\u06FF]")
LITERAL = re.compile(r"'([^'\\\n]*(?:\\.[^'\\\n]*)*)'")


def drawn_codepoints():
    return set().union(*(unicode_cmap(path) for path in FONTS))


def used_characters():
    """Every character in a user-facing string, with where it was found."""
    uses = {}

    def note(ch, where):
        uses.setdefault(ch, set()).add(where)

    for path in CATALOGUES:
        with open(path, encoding="utf-8") as handle:
            for key, value in json.load(handle).items():
                if isinstance(value, str):
                    for ch in value:
                        note(ch, "%s:%s" % (os.path.relpath(path, ROOT), key))

    for path in glob.glob(os.path.join(ROOT, "lib/**/*.dart"), recursive=True):
        with open(path, encoding="utf-8") as handle:
            source = handle.read()
        for match in LITERAL.finditer(source):
            text = match.group(1)
            # Only strings that carry Arabic: those are the user-facing ones. A
            # code comment or a key never reaches a screen, and checking every
            # ASCII literal would flag the parser's own syntax.
            if not ARABIC.search(text):
                continue
            line = source.count("\n", 0, match.start()) + 1
            for ch in text:
                note(ch, "%s:%d" % (os.path.relpath(path, ROOT), line))

    return uses


def main():
    quiet = "--quiet" in sys.argv[1:]
    if not FONTS:
        print("check_glyphs: no fonts in assets/fonts")
        return 2
    covered = drawn_codepoints()
    missing = {
        ch: sorted(where)
        for ch, where in used_characters().items()
        if ord(ch) not in covered
    }
    if not missing:
        if not quiet:
            print("check_glyphs: every character is drawn by a bundled font")
        return 0
    print("check_glyphs: %d character(s) the bundled fonts cannot draw:" % len(missing))
    for ch, where in sorted(missing.items(), key=lambda item: ord(item[0])):
        print("  U+%04X %r" % (ord(ch), ch))
        for place in where[:6]:
            print("      %s" % place)
        if len(where) > 6:
            print("      ... and %d more" % (len(where) - 6))
    print("Replace it with a character the fonts have: a word, a comma, or a real icon.")
    return 1


if __name__ == "__main__":
    sys.exit(main())
