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
# Latin text, the transliteration letters (ā, ḥ, ṣ, ʿ, ʾ ...) and the Arabic digits (٠-٩, which
# stand alone and run left to right, so they need no baking), kept in every Sirr font.
LATIN = set(range(0x20, 0x7F)) | set(range(0xA0, 0x180)) | {0x2BE, 0x2BF, 0x1E0C, 0x1E0D, 0x1E24, 0x1E25,
        0x1E62, 0x1E63, 0x1E6C, 0x1E6D, 0x1E92, 0x1E93, 0x2013, 0x2014, 0x2018, 0x2019, 0x201C, 0x201D, 0x2026, 0x00B7} | set(range(0x660, 0x66A))

# Symbols the book shows that Amiri hasn't got, drawn here (outlines in font units, clockwise):
# ✕ (close) and ▾ (a menu that drops down). Add any new symbol the UI uses: the layout check
# (tools/check_layout.py) fails on a character a text's font lacks.
def _bar(x0, y0, x1, y1, t):
    import math
    dx, dy = x1 - x0, y1 - y0
    n = math.hypot(dx, dy)
    ox, oy = -dy / n * t / 2, dx / n * t / 2
    return [(x0 - ox, y0 - oy), (x0 + ox, y0 + oy), (x1 + ox, y1 + oy), (x1 - ox, y1 - oy)]

SYMBOLS = {
    0x2715: (560, [_bar(110, 20, 450, 440, 64), _bar(110, 440, 450, 20, 64)]),   # ✕
    0x25BE: (520, [[(90, 360), (430, 360), (260, 90)]]),                             # ▾
}

OUT_FONT = os.path.join(ROOT, "Fonts", "SirrText.ttf")
FAMILY = "Sirr Text"


def add_symbols(font):
    """Draws SYMBOLS into the font (glyphs named uniXXXX)."""
    from fontTools.pens.ttGlyphPen import TTGlyphPen
    order = font.getGlyphOrder()
    for code, (advance, shapes) in SYMBOLS.items():
        name = "uni%04X" % code
        pen = TTGlyphPen(None)
        for pts in shapes:
            pts = [(round(x), round(y)) for x, y in pts]
            area = sum(a[0] * b[1] - b[0] * a[1] for a, b in zip(pts, pts[1:] + pts[:1]))
            if area > 0: pts = pts[::-1]      # TrueType outer contours run clockwise
            pen.moveTo(pts[0])
            for p in pts[1:]: pen.lineTo(p)
            pen.closePath()
        if name not in order: order.append(name)
        font["glyf"][name] = pen.glyph()
        font["hmtx"][name] = (advance, min(x for pts in shapes for x, _ in pts))
        for t in font["cmap"].tables:
            if t.isUnicode(): t.cmap[code] = name
    font.setGlyphOrder(order)
    font["maxp"].numGlyphs = len(order)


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
    add_symbols(font)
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
