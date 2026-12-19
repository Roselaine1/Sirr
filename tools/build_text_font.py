#!/usr/bin/env python3
"""Builds Fonts/SirrText.ttf, the core's own font for Sirr's text: Amiri cut down to Latin and the
transliteration letters (the same set Sirr: Arabic's font keeps, LATIN in its tools/build_data.py:
change both together). Languages bring their own font for their text (Sirr: Arabic's
Fonts/SirrNaskh.ttf, with its baked words). The core keeps its own copy of Amiri in tools/.

Run:  python3 tools/build_text_font.py      (needs fonttools)
"""
import os
from fontTools import subset
from fontTools.ttLib import TTFont

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
SRC_FONT = os.path.join(HERE, "Amiri-Regular.ttf")
# Latin text and the transliteration letters (ā, ḥ, ṣ, ʿ, ʾ ...), kept in every Sirr font.
LATIN = set(range(0x20, 0x7F)) | set(range(0xA0, 0x180)) | {0x2BE, 0x2BF, 0x1E0C, 0x1E0D, 0x1E24, 0x1E25,
        0x1E62, 0x1E63, 0x1E6C, 0x1E6D, 0x1E92, 0x1E93, 0x2013, 0x2014, 0x2018, 0x2019, 0x201C, 0x201D, 0x2026, 0x00B7}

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
