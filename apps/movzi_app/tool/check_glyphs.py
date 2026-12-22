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

from fontTools.ttLib import TTFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FONTS = sorted(glob.glob(os.path.join(ROOT, "assets/fonts/*.ttf")))
CATALOGUES = [
    os.path.join(ROOT, "lib/l10n/app_ar.arb"),
    os.path.join(ROOT, "lib/l10n/app_en.arb"),
]
ARABIC = re.compile(r"[\u0600-\u06FF]")
LITERAL = re.compile(r"'([^'\\\n]*(?:\\.[^'\\\n]*)*)'")


def drawn_codepoints():
    covered = set()
    for path in FONTS:
        font = TTFont(path)
        for table in font["cmap"].tables:
            covered |= set(table.cmap.keys())
    return covered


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
