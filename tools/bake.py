"""Bakes Arabic words into a font as ready-made glyphs, so a renderer with no Arabic support
(WoW's) shows them typeset properly: HarfBuzz lays each word out with Amiri (joining, vowel
marks, ligatures), and the result becomes one composite glyph at a Private Use Area code point."""
import uharfbuzz as hb
from fontTools.ttLib import TTFont
from fontTools.ttLib.tables._g_l_y_f import Glyph, GlyphComponent

PUA = 0xE000

def shape(blob_face_font, text):
    face, font = blob_face_font
    buf = hb.Buffer()
    buf.add_str(text)
    buf.guess_segment_properties()
    hb.shape(font, buf, {})
    return buf.glyph_infos, buf.glyph_positions

def bake(src, words, out):
    data = open(src, "rb").read()
    face = hb.Face(data)
    font = hb.Font(face)
    tt = TTFont(src)
    order = list(tt.getGlyphOrder())
    glyf, hmtx = tt["glyf"], tt["hmtx"]
    cmap = {}
    codes = {}
    for i, w in enumerate(words):
        infos, poss = shape((face, font), w)
        # glyphs come out in visual order (left to right) for RTL text
        comps, x = [], 0
        for info, pos in zip(infos, poss):
            gname = order[info.codepoint]
            if glyf[gname].numberOfContours != 0 or glyf[gname].isComposite():
                c = GlyphComponent()
                c.glyphName = gname
                c.x, c.y = x + pos.x_offset, pos.y_offset
                c.flags = 0x0004  # ROUND_XY_TO_GRID
                comps.append(c)
            x += pos.x_advance
        name = "sirr%04d" % i
        g = Glyph()
        g.numberOfContours = -1
        g.components = comps or []
        if not comps:
            g = Glyph()
        glyf[name] = g   # (adds the name to the glyph order too)
        hmtx[name] = (x, 0)
        cp = PUA + i
        cmap[cp] = name
        codes[w] = chr(cp)
    tt.setGlyphOrder(glyf.glyphOrder)
    for t in tt["cmap"].tables:
        if t.isUnicode():
            t.cmap.update(cmap)
    tt["maxp"].maxComponentElements = max(tt["maxp"].maxComponentElements, max(len(glyf[n].components) for n in cmap.values() if glyf[n].isComposite()))
    tt["maxp"].maxComponentDepth = max(tt["maxp"].maxComponentDepth, 3)
    tt.save(out)
    return codes
