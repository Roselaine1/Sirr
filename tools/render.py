#!/usr/bin/env python3
"""Sirr's page renderer, without the game: loads the core (and a language module, or the core's
made-up test languages) against the fake game in tests/mocks.lua, works out where every frame,
texture and text sits from their anchors, and measures every text with the real font file it was
set in (Pillow), wrapped as the game wraps it. Used by tools/preview.py (pictures) and
tools/check_layout.py (the text-fit check), in this repository and in language modules (which
find it through $SIRR_CORE, default ../Sirr).

Sizes are in screen pixels: a frame drawn at scale s is s times its size, and a text is measured
at its font size times s, rounded to whole pixels as the game draws it. A line of text is 1.76
times the font size high (Amiri's, and every Sirr font's, real line height).
"""
import os, re
from lupa.lua51 import LuaRuntime
from PIL import Image, ImageDraw, ImageFont
from fontTools.ttLib import TTFont

CORE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TEXT_FONT = os.path.join(CORE, "Fonts", "SirrText.ttf")
LINE = 1.76
POS = {"TOPLEFT": (0, 0), "TOP": (0.5, 0), "TOPRIGHT": (1, 0), "LEFT": (0, 0.5), "CENTER": (0.5, 0.5), "RIGHT": (1, 0.5),
       "BOTTOMLEFT": (0, 1), "BOTTOM": (0.5, 1), "BOTTOMRIGHT": (1, 1)}
PUA = re.compile("[\ue000-\uf8ff]")


def s(v):
    if v is None: return ""
    return v.decode("utf-8") if isinstance(v, bytes) else str(v)


def toc_files(folder, toc):
    text = open(os.path.join(folder, toc), encoding="utf-8").read()
    return [l.strip() for l in text.splitlines() if l.strip().endswith(".lua") and not l.startswith("#")]


_fonts, _cmaps, _images = {}, {}, {}
def font(path, px):
    """A font file at a whole number of pixels."""
    px = max(1, int(round(px)))
    if (path, px) not in _fonts:
        _fonts[(path, px)] = ImageFont.truetype(path, px, layout_engine=ImageFont.Layout.BASIC)
    return _fonts[(path, px)]


def image(path, w, h):
    """A picture file at a size (RGB), or None when it can't be read."""
    key = (path, w, h)
    if key not in _images:
        try:
            with Image.open(path) as im:
                _images[key] = im.convert("RGB").resize((w, h), Image.LANCZOS)
        except Exception:
            _images[key] = None
    return _images[key]


def cmap(path):
    """The characters a font file has."""
    if path not in _cmaps:
        _cmaps[path] = set(TTFont(path).getBestCmap())
    return _cmaps[path]


class Game:
    """The fake game with Sirr loaded. module: a language module's folder (its addon name is the
    folder's toc); fake: the core's made-up languages (Fake A "xx", Fake B "yy") instead."""

    def __init__(self, module=None, fake=False, screen=(1920, 1080)):
        self.lua = lua = LuaRuntime(unpack_returned_tuples=True)
        load = lua.eval("function(src, name) local f, e = loadstring(src, '@' .. name); if not f then error(e) end; return f end")
        self.load = load
        load(open(os.path.join(CORE, "tests", "mocks.lua"), encoding="utf-8").read(), "mocks.lua")()
        G = self.G = lua.globals()
        G.UIParent["__w"], G.UIParent["__h"] = screen
        G.MOCK.addonDirs.Sirr = CORE
        self.ns = lua.table()
        for f in toc_files(CORE, "Sirr_Forever.toc"):
            load(open(os.path.join(CORE, f), encoding="utf-8").read(), "Sirr/" + f)("Sirr", self.ns)
        self.mod = None
        if fake:
            load(open(os.path.join(CORE, "tests", "fake_lang.lua"), encoding="utf-8").read(), "fake_lang.lua")()
            G.Sirr.RegisterLanguage(G.FAKE)
            G.Sirr.RegisterLanguage(G.FAKE_B)      # a second language, for the header's switch
            G.MOCK.Fire("ADDON_LOADED", "Sirr")
        else:
            G.MOCK.Fire("ADDON_LOADED", "Sirr")    # as in the game: the core is loaded before its modules
        if module:
            module = os.path.abspath(module)
            toc = [f for f in os.listdir(module) if f.endswith("_Forever.toc")][0]
            name = toc[:-len("_Forever.toc")]
            G.MOCK.addonDirs[name] = module
            self.mod = lua.table()
            for f in toc_files(module, toc):
                load(open(os.path.join(module, f), encoding="utf-8").read(), f)(name, self.mod)
        # texts measure themselves with the real font (the pop quiz sizes its rows from them)
        G.MOCK.measure = lambda path, size, text: font(self.font_file(path), size).getlength(s(text))

    def texture_file(self, path):
        """The image file a texture path names (no extension in the game: .tga, .png or .blp),
        or None when it isn't on disk."""
        base = self.font_file(path)
        if not base: return None
        for ext in ("", ".tga", ".png", ".blp"):
            if os.path.isfile(base + ext): return base + ext
        return None

    def screen(self, w, h):
        self.G.UIParent["__w"], self.G.UIParent["__h"] = w, h

    def font_file(self, path):
        """The file a text's font path names (the game's fonts, which Sirr never uses: None)."""
        m = re.match(r"^Interface\\AddOns\\([^\\]+)\\(.+)$", s(path))
        if not m: return None
        folder = self.G.MOCK.addonDirs[m.group(1)]
        return folder and os.path.join(s(folder), m.group(2).replace("\\", "/"))


def kids(o):
    return list(o["__kids"].values()) if o["__kids"] else []


def regions(o):
    return list(o["__regions"].values()) if o["__regions"] else []


def visible(o):
    while o is not None:
        if not o["__shown"]: return False
        o = o["__parent"]
    return True


def split_lines(text, f, width, nowrap):
    """The lines a text takes in the font, wrapped at the width (None: no wrapping)."""
    lines = []
    for para in text.split("\n"):
        if nowrap or not width:
            lines.append(para); continue
        cur = None
        for w in para.split(" "):
            t = (cur + " " + w) if cur is not None else w
            if cur is not None and f.getlength(t) > width + 0.01:
                lines.append(cur); cur = w
            else:
                cur = t
        lines.append(cur or "")
    return lines


class Text:
    """How a font string's text is laid out at a scale: its lines, their widths, the pixel size,
    the line height, and why it's cut short (None when it isn't)."""

    def __init__(self, game, o, scale, width):
        self.o = o
        self.text = s(o["__text"])
        self.file = game.font_file(o["__font"])
        self.size = o["__fontSize"] or 14
        self.px = max(1, int(round(self.size * scale)))
        f = self.font = font(self.file or TEXT_FONT, self.px)
        self.lh = self.px * LINE
        nowrap = bool(o["__nowrap"])
        self.lines = split_lines(self.text, f, width, nowrap)
        self.widths = [f.getlength(l) for l in self.lines]
        self.cut = None
        if nowrap and width and max(self.widths) > width + 0.5:
            self.cut = "cut short with \"...\" (one line, %dpx too long)" % round(max(self.widths) - width)
        most = o["__maxLines"]
        if most and most > 0 and len(self.lines) > most:
            self.cut = "cut short with \"...\" (%d lines, %d allowed)" % (len(self.lines), most)

    @property
    def width(self): return max(self.widths + [1])

    @property
    def height(self): return len(self.lines) * self.lh


class Layout:
    """Where everything under a frame sits when that frame is drawn at a scale (its top left at 0,0)."""

    def __init__(self, game, root, scale=1.0):
        self.game, self.root, self.scale = game, root, scale
        self.root_id = root["__id"]
        self.rects, self.texts = {}, {}

    def text(self, o, scale, width):
        key = (o["__id"], width)
        if key not in self.texts:
            self.texts[key] = Text(self.game, o, scale, width)
        return self.texts[key]

    def rect(self, o, depth=0):
        """(left, top, width, height, scale) in pixels."""
        key = o["__id"]
        if key in self.rects: return self.rects[key]
        parent = o["__parent"]
        is_root = key == self.root_id
        if is_root or parent is None or depth > 60:
            sc = self.scale if is_root else 1.0
            r = (0, 0, o["__w"] * sc, o["__h"] * sc, sc)
            self.rects[key] = r; return r
        pr = self.rect(parent, depth + 1)
        scale = pr[4] * (o["__scale"] or 1)
        pts = list(o["__points"].values()) if o["__points"] else []
        is_text = o["__kind"] == "FontString"
        w, h = o["__w"] * scale, o["__h"] * scale
        anchors = []
        for p in pts:
            p = [p[i] for i in range(1, len(p) + 1)]
            point = s(p[0])
            rel, rp, x, y = parent, point, 0, 0
            rest = p[1:]
            if rest and rest[0] is not None and not isinstance(rest[0], (int, float, str, bytes)):
                rel = rest[0]; rest = rest[1:]
            elif rest and rest[0] is None:
                rest = rest[1:]
            if rest and isinstance(rest[0], (str, bytes)):
                rp = s(rest[0]); rest = rest[1:]
            if rest: x = rest[0] or 0
            if len(rest) > 1: y = rest[1] or 0
            rr = self.rect(rel, depth + 1)
            anchors.append((point, rr[0] + POS[rp][0] * rr[2] + x * scale, rr[1] + POS[rp][1] * rr[3] - y * scale))
        left = right = top = bottom = cx = cy = None
        for point, ax, ay in anchors:
            fx, fy = POS[point]
            if fx == 0: left = ax
            if fx == 1: right = ax
            if fy == 0: top = ay
            if fy == 1: bottom = ay
            if fx == 0.5: cx = ax
            if fy == 0.5: cy = ay
        if left is not None and right is not None: w = right - left
        if top is not None and bottom is not None: h = bottom - top
        if is_text:
            wrap = w if (o["__wsetreal"] or (left is not None and right is not None)) else None
            t = self.text(o, scale, wrap)
            if wrap is None: w = t.width
            if not ((top is not None and bottom is not None) or o["__hset"]): h = t.height
        if left is None:
            left = right - w if right is not None else ((cx if cx is not None else pr[0] + pr[2] / 2) - w / 2)
        if top is None:
            top = bottom - h if bottom is not None else ((cy if cy is not None else pr[1] + pr[3] / 2) - h / 2)
        if not anchors:
            left, top = pr[0], pr[1]
        r = (left, top, w, h, scale)
        self.rects[key] = r
        return r

    def text_of(self, o):
        """The text laid out in its box: (Text, box, drawn extent (x0, y0, x1, y1), lines' left edges)."""
        r = self.rect(o)
        wrap = r[2] if (o["__wsetreal"] or self._both(o)) else None
        t = self.text(o, r[4], wrap)
        just = s(o["__justify"]) or "LEFT"
        xs = []
        for lw in t.widths:
            xs.append(r[0] if just == "LEFT" else (r[0] + r[2] - lw if just == "RIGHT" else r[0] + (r[2] - lw) / 2))
        x0 = min(xs) if xs else r[0]
        x1 = max(x + lw for x, lw in zip(xs, t.widths)) if xs else r[0]
        jv = s(o["__justifyV"]) or "TOP"
        th = t.height
        y0 = r[1] if jv == "TOP" else (r[1] + r[3] - th if jv == "BOTTOM" else r[1] + (r[3] - th) / 2)
        return t, r, (x0, y0, x1, y0 + th), xs

    def _both(self, o):
        pts = [s(p[1]) for p in (o["__points"].values() if o["__points"] else [])]
        return any(POS[p][0] == 0 for p in pts) and any(POS[p][0] == 1 for p in pts)


def draw(lay, o, d, clip=None):
    """Draws a frame and everything on it (the preview's pictures)."""
    if not o["__shown"]: return
    r = lay.rect(o)
    if o["__clips"] or o["__kind"] == "ScrollFrame":
        clip = (r[0], r[1], r[0] + r[2], r[1] + r[3])
    layer_order = {"BACKGROUND": 0, "BORDER": 1, "ARTWORK": 2, "OVERLAY": 3, "HIGHLIGHT": 9}
    regs = sorted(regions(o), key=lambda x: layer_order.get(s(x["__layer"]) or "ARTWORK", 2))
    for reg in regs:
        if not reg["__shown"] or s(reg["__layer"]) == "HIGHLIGHT": continue
        rr = lay.rect(reg)
        x0, y0, x1, y1 = rr[0], rr[1], rr[0] + rr[2], rr[1] + rr[3]
        if clip:
            if y1 < clip[1] or y0 > clip[3]: continue
            if reg["__kind"] == "Texture":
                y0, y1 = max(y0, clip[1]), min(y1, clip[3])
        if reg["__kind"] in ("Texture", "Line"):
            c = reg["__color"]
            col = tuple(int(255 * (c[i] if c and c[i] is not None else 1)) for i in (1, 2, 3)) if c else (200, 200, 200)
            a = (c[4] if c and len(list(c.values())) >= 4 and c[4] is not None else 1) * (o["__alpha"] or 1)
            if reg["__kind"] == "Line" and reg["__start"]:
                st, en = reg["__start"], reg["__finish"]
                pr = lay.rect(o)
                sc = pr[4]
                d.line([(pr[0] + st[1] * sc, pr[1] + pr[3] - st[2] * sc), (pr[0] + en[1] * sc, pr[1] + pr[3] - en[2] * sc)],
                       fill=col + (int(255 * a),), width=max(1, int(8 * sc)))
                continue
            if x1 - x0 < 0.5 or y1 - y0 < 0.5: continue
            if reg["picture"] and reg["edges"]:
                # a card's picture (UI.lua U.Picture): its file when it's there, else a grey box
                f = lay.game.texture_file(reg["__texture"])
                pw, ph = max(1, int(round(x1 - x0))), max(1, int(round(y1 - y0)))
                im = f and getattr(lay, "img", None) is not None and image(f, pw, ph)
                if im:
                    lay.img.paste(im, (int(round(x0)), int(round(y0))))
                else:
                    d.rectangle([x0, y0, x1, y1], fill=(150, 150, 150, 255))
                continue
            d.rectangle([x0, y0, x1, y1], fill=col + (int(255 * a),))
        elif reg["__kind"] == "FontString":
            if not s(reg["__text"]): continue
            c = reg["__color"]
            col = tuple(int(255 * (c[i] or 0)) for i in (1, 2, 3)) if c else (40, 20, 10)
            t, box, ext, xs = lay.text_of(reg)
            for i, line in enumerate(t.lines):
                ly = ext[1] + i * t.lh
                if clip and (ly < clip[1] - 2 or ly + t.lh > clip[3] + 2): continue
                d.text((xs[i], ly), line, font=t.font, fill=col + (255,))
    for k in sorted(kids(o), key=lambda k: k["__level"] or 1):
        draw(lay, k, d, clip)


def picture(game, frame, scale=1.0):
    """A frame drawn on its own, at a scale (an RGB image)."""
    lay = Layout(game, frame, scale)
    r = lay.rect(frame)
    img = Image.new("RGB", (max(1, int(r[2])), max(1, int(r[3]))), (0, 0, 0))
    lay.img = img
    d = ImageDraw.Draw(img, "RGBA")
    draw(lay, frame, d)
    return img
