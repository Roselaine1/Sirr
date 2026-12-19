#!/usr/bin/env python3
"""Builds Fonts/SirrText.ttf, the core's own font for Sirr's text: Amiri cut down to Latin and the
transliteration letters (the same set the Arabic font keeps, LATIN in build_data.py). Languages
bring their own font for their text (Arabic: Fonts/SirrNaskh.ttf, with its baked words).

Run:  python3 tools/build_text_font.py      (needs fonttools)
"""
import os, sys
from fontTools import subset
from fontTools.ttLib import TTFont

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, HERE)
from build_data import LATIN, SRC_FONT  # noqa: E402

OUT_FONT = os.path.join(ROOT, "Fonts", "SirrText.ttf")
FAMILY = "Sirr Text"


def make_font():
    opts = subset.Options()
    opts.layout_features = []
    opts.name_IDs = ["*"]
    opts.notdef_outline = True
    opts.glyph_names = False
    opts.hinting = False
    font = TTFont(SRC_FONT)
    sub = subset.Subsetter(opts)
    sub.populate(unicodes=LATIN)
    sub.subset(font)
    cmap = font.getBestCmap()
    missing = sorted(c for c in LATIN if c not in cmap and c not in (0x7F,) and not 0x80 <= c < 0xA0)
    for rec in font["name"].names:
        if rec.nameID in (1, 4, 16):
            rec.string = FAMILY
        elif rec.nameID == 6:
            rec.string = FAMILY.replace(" ", "")
        elif rec.nameID == 3:
            rec.string = FAMILY + " (made from Amiri for Sirr)"
    font.save(OUT_FONT)
    return missing


if __name__ == "__main__":
    missing = make_font()
    print("font %d KB" % (os.path.getsize(OUT_FONT) // 1024))
    if missing:
        print("not in Amiri:", " ".join("U+%04X" % c for c in missing))
