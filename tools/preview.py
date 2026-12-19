#!/usr/bin/env python3
"""Draws Sirr's book pages as pictures, without the game: runs the core with its made-up test
language (tests/fake_lang.lua) against the fake game in tests/mocks.lua, works out where every
frame, texture and text sits from their anchors, and draws them with Sirr's text font (Pillow).
For checking the core's layouts. Language modules have their own preview (Sirr: Arabic's
tools/preview.py draws the pages with Arabic).

    python3 tools/preview.py [out folder]      (writes contracts.png, lesson.png, practice_*.png, ...)
"""
import os, sys
from lupa.lua51 import LuaRuntime
from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
ADDON = os.path.dirname(HERE)
OUT = sys.argv[1] if len(sys.argv) > 1 else "/tmp/sirr_preview"
TEXT_FONT = os.path.join(ADDON, "Fonts", "SirrText.ttf")    # Sirr's own text (the fake language's too)
SCALE = 1.0

lua = LuaRuntime(unpack_returned_tuples=True)
load = lua.eval("function(src, name) local f, e = loadstring(src, '@' .. name); if not f then error(e) end; return f end")
load(open(os.path.join(ADDON, "tests", "mocks.lua"), encoding="utf-8").read(), "mocks.lua")()
G = lua.globals()
G.MOCK.addonDirs.Sirr = ADDON
ns = lua.table()
toc = open(os.path.join(ADDON, "Sirr_Forever.toc"), encoding="utf-8").read()
for f in [l.strip() for l in toc.splitlines() if l.strip().endswith(".lua") and not l.startswith("#")]:
    load(open(os.path.join(ADDON, f), encoding="utf-8").read(), f)("Sirr", ns)
load(open(os.path.join(ADDON, "tests", "fake_lang.lua"), encoding="utf-8").read(), "fake_lang.lua")()
G.Sirr.RegisterLanguage(G.FAKE)
G.Sirr.RegisterLanguage(G.FAKE_B)      # a second language, for the header's switch
G.MOCK.Fire("ADDON_LOADED", "Sirr")
G.MOCK.voices = lua.table_from([lua.table_from({"voiceID": 7, "name": "Microsoft Zira - English (United States)"})])

fonts = {}
def font(size, path=None):
    """The font a text was set in (the game's path names the file), at a size."""
    size = max(6, int(round(size)))
    f = TEXT_FONT
    if (size, f) not in fonts:
        fonts[(size, f)] = ImageFont.truetype(f, size, layout_engine=ImageFont.Layout.BASIC)
    return fonts[(size, f)]

def s(v):
    if v is None: return ""
    return v.decode("utf-8") if isinstance(v, bytes) else str(v)

def kids(o):
    return list(o["__kids"].values()) if o["__kids"] else []

def regions(o):
    return list(o["__regions"].values()) if o["__regions"] else []

def cut(line, f, width):
    """One line cut to the width with "...", as the game does."""
    if not width or f.getlength(line) <= width: return line
    while line and f.getlength(line + "...") > width: line = line[:-1]
    return line + "..."

def wrap(text, f, width, o=None):
    """The lines a text takes: wrapped at the width, or (SetWordWrap(false)) one line cut with
    "...", and at most SetMaxLines lines (the last one cut)."""
    nowrap = bool(o is not None and o["__nowrap"])
    most = o["__maxLines"] if o is not None else None
    lines = []
    for para in text.split("\n"):
        if nowrap:
            lines.append(cut(para, f, width)); continue
        words, cur = para.split(" "), ""
        for w in words:
            t = (cur + " " + w) if cur else w
            if width and f.getlength(t) > width and cur:
                lines.append(cur); cur = w
            else:
                cur = t
        lines.append(cur)
    if nowrap: lines = lines[:1]
    if most and most > 0 and len(lines) > most:
        lines = lines[:most]
        last = lines[-1]
        while last and width and f.getlength(last + "...") > width: last = last[:-1]
        lines[-1] = last + "..."
    return lines

rects = {}
def text_size(o):
    f = font((o["__fontSize"] or 14), o["__font"])
    width = o["__w"] if o["__w"] != 100 or o["__wset"] else None
    lines = wrap(s(o["__text"]), f, width if o["__wsetreal"] else None, o)
    w = max([f.getlength(l) for l in lines] + [1])
    h = len(lines) * (o["__fontSize"] or 14) * 1.76
    return w, h

POS = {"TOPLEFT": (0, 0), "TOP": (0.5, 0), "TOPRIGHT": (1, 0), "LEFT": (0, 0.5), "CENTER": (0.5, 0.5), "RIGHT": (1, 0.5),
       "BOTTOMLEFT": (0, 1), "BOTTOM": (0.5, 1), "BOTTOMRIGHT": (1, 1)}

def rect(o, depth=0):
    key = o["__id"]
    if key in rects: return rects[key]
    parent = o["__parent"]
    if parent is None or depth > 60:
        r = (0, 0, o["__w"], o["__h"], 1.0)
        rects[key] = r; return r
    pr = rect(parent, depth + 1)
    scale = pr[4] * (o["__scale"] or 1)
    pts = list(o["__points"].values()) if o["__points"] else []
    is_text = o["__kind"] == "FontString"
    w, h = o["__w"] * scale, o["__h"] * scale
    if is_text:
        tw, th = text_size(o)
        if not o["__wsetreal"]: w = tw * scale
        h = th * scale
    anchors = []
    for p in pts:
        p = [p[i] for i in range(1, len(p) + 1)]
        point = s(p[0])
        rel, rp, x, y = parent, point, 0, 0
        rest = p[1:]
        if rest and not isinstance(rest[0], (int, float)) and rest[0] is not None and not isinstance(rest[0], (str, bytes)):
            rel = rest[0]; rest = rest[1:]
        elif rest and rest[0] is None:
            rest = rest[1:]
        if rest and isinstance(rest[0], (str, bytes)):
            rp = s(rest[0]); rest = rest[1:]
        if rest: x = rest[0] or 0
        if len(rest) > 1: y = rest[1] or 0
        rr = rect(rel, depth + 1)
        ax = rr[0] + POS[rp][0] * rr[2] + x * scale
        ay = rr[1] + POS[rp][1] * rr[3] - y * scale
        anchors.append((point, ax, ay))
    left = right = top = bottom = None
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
    if is_text and left is not None and right is not None and not o["__wsetreal"]:
        o["__wsetreal"] = True; o["__w"] = w / scale
        tw, th = text_size(o); h = th * scale
    if left is None:
        left = right - w if right is not None else (locals().get("cx", pr[0]) - w / 2)
    if top is None:
        top = bottom - h if bottom is not None else (locals().get("cy", pr[1]) - h / 2)
    if not anchors:
        left, top = pr[0], pr[1]
    r = (left, top, w, h, scale)
    rects[key] = r
    return r

def draw(o, img, d, clip=None):
    if not o["__shown"]: return
    r = rect(o)
    if o["__clips"] or o["__kind"] == "ScrollFrame":
        clip = (r[0], r[1], r[0] + r[2], r[1] + r[3])
    layer_order = {"BACKGROUND": 0, "BORDER": 1, "ARTWORK": 2, "OVERLAY": 3, "HIGHLIGHT": 9}
    regs = sorted(regions(o), key=lambda x: layer_order.get(s(x["__layer"]) or "ARTWORK", 2))
    for reg in regs:
        if not reg["__shown"] or s(reg["__layer"]) == "HIGHLIGHT": continue
        rr = rect(reg)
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
                pr = rect(o)
                d.line([(pr[0] + st[1], pr[1] + pr[3] - st[2]), (pr[0] + en[1], pr[1] + pr[3] - en[2])], fill=col + (int(255 * a),), width=8)
                continue
            if x1 - x0 < 0.5 or y1 - y0 < 0.5: continue
            d.rectangle([x0, y0, x1, y1], fill=col + (int(255 * a),))
        elif reg["__kind"] == "FontString":
            text = s(reg["__text"])
            if not text: continue
            c = reg["__color"]
            col = tuple(int(255 * (c[i] or 0)) for i in (1, 2, 3)) if c else (40, 20, 10)
            size = (reg["__fontSize"] or 14) * rr[4]
            f = font(size, reg["__font"])
            lines = wrap(text, f, rr[2] if reg["__wsetreal"] else None, reg)
            just = s(reg["__justify"]) or "LEFT"
            for i, line in enumerate(lines):
                ly = y0 + i * size * 1.76
                if clip and (ly < clip[1] - 2 or ly + size * 1.76 > clip[3] + 2): continue
                lw = f.getlength(line)
                x = x0 if just == "LEFT" else (x1 - lw if just == "RIGHT" else x0 + (rr[2] - lw) / 2)
                d.text((x, ly), line, font=f, fill=col + (255,))
    for k in sorted(kids(o), key=lambda k: k["__level"] or 1):
        draw(k, img, d, clip)

def shot(name, frame=None):
    rects.clear()
    book = frame or G.SirrBook
    book.__scale = 1
    book.__points = lua.table()
    book.__parent = None
    img = Image.new("RGB", (int(book.__w), int(book.__h)), (0, 0, 0))
    d = ImageDraw.Draw(img, "RGBA")
    draw(book, img, d)
    os.makedirs(OUT, exist_ok=True)
    img.convert("RGB").save(os.path.join(OUT, name + ".png"))

# texts measure themselves with the real font (the pop quiz sizes its rows from them)
G.MOCK.measure = lambda path, size, text: font(size, s(path) or None).getlength(s(text))
B = ns.Book
B.Show("home"); shot("home")
B.Show("contracts"); shot("contracts")
B.Show("lesson", "x1"); shot("lesson_words")
B.Show("lesson", "x2"); shot("lesson_talk")
P = ns.Practice
XX = ns.LANG["xx"]
for kind, iid in [("say", "W:hola"), ("shadow", "W:adios"), ("reply", "W:Si, gracias.")]:
    P.Start(G.SirrBook, lua.table_from([P.Make(XX["items"][iid], kind)]), lua.eval("{ onDone = function() end }"))
    shot("speak_" + kind)
    if kind == "say":
        P.Reveal(); shot("speak_say_checked")
    P.Hide()
B.Show("lesson", "x1")
G.MOCK.Button(G.SirrBook, "Start the test").Click(G.MOCK.Button(G.SirrBook, "Start the test"))
for i in range(12):
    ex = ns.Practice.Current()
    if ex is None: break
    shot("practice_%02d_%s" % (i, s(ex.kind)))
    if ex.self:
        if ex.reveal: ns.Practice.Reveal()
        ns.Practice.Grade(True)
    elif ex.build:
        for want in range(1, len(list(ex.build.answer.values())) + 1):
            for idx, slot in ex.build.tiles.items():
                if slot == want: ns.Practice.Tile(idx)
        ns.Practice.Check()
    else:
        for idx, o in ex.opts.items():
            if o.right: ns.Practice.Choose(idx)
    if i == 0: shot("practice_answered")
    ns.Practice.Next()
shot("practice_end")
B.Show("review"); shot("review")
B.Show("dictionary"); shot("dictionary")
B.Show("settings"); shot("settings")
# Home with a deck: reviews due, a contract half done, a long title; and a quick round
lua.execute("""
  local p = Sirr.P()
  for _, id in ipairs({ "W:hola", "W:adios" }) do p.srs[id].d = p.srs[id].d - 3 end
  Sirr.Lang().lessons[2].t = "Water, please, and a much longer title that has to fit on one row of the list"
""")
B.Show("lesson", "x3")
G.MOCK.Button(G.SirrBook, "Start the test").Click(G.MOCK.Button(G.SirrBook, "Start the test"))
ex = ns.Practice.Current()
for idx, o in ex.opts.items():
    if o.right: ns.Practice.Choose(idx)
ns.Practice.Next()
B.Show("home"); shot("home_due")
B.Show("lesson", "x3"); shot("lesson_continue")
B.Show("home")
G.MOCK.Button(G.SirrBook, "Go").Click(G.MOCK.Button(G.SirrBook, "Go"))
for i in range(10):
    ex = ns.Practice.Current()
    if ex is None: break
    shot("quick_%02d_%s" % (i, s(ex.kind)))
    if ex.self:
        if ex.reveal: ns.Practice.Reveal()
        ns.Practice.Grade(True)
    else:
        for idx, o in ex.opts.items():
            if o.right: ns.Practice.Choose(idx)
    ns.Practice.Next()
shot("quick_end")
ns.SetLang("yy"); B.Show("home"); shot("home_fake_b")
lua.execute("""
  local p, today = Sirr.P(), 0
  for i = 1, 40 do p.srs["B:" .. i] = { b = i <= 30 and 4 or 1, d = 99999 } end
  for i = 1, 3 do p.done["x" .. i] = true end
""")
B.Show("home"); shot("home_ready")
# pop quizzes (the small card): say it aloud, checked, a choice, answered, the end, and long texts
B.Show("settings"); shot("settings_fake_b")
G.SirrBook.Hide(G.SirrBook)
lua.execute("""
  local p = Sirr.P("xx")
  for _, id in ipairs({ "W:hola", "W:adios", "W:gracias" }) do p.srs[id] = p.srs[id] or { b = 1, d = 1 } end
""")
def quiz_shot(name):
    shot(name, G.SirrPopQuiz)
def quiz_answer(right=True):
    ex = Q.Current()
    if ex.self:
        if ex.reveal and not Q.Frame().yes.IsShown(Q.Frame().yes):
            G.MOCK.Button(G.SirrPopQuiz, "Check").Click(G.MOCK.Button(G.SirrPopQuiz, "Check"))
        b = Q.Frame().yes if right else Q.Frame()["no"]
        b.Click(b)
    else:
        for idx, o in ex.opts.items():
            if bool(o.right) == right:
                b = Q.Frame().opts[idx]; b.Click(b); break
Q = ns.Quiz
seen = set()
for i in range(40):
    Q.Show("xx")
    ex = Q.Current()
    kind = s(ex.kind)
    if kind in seen: continue
    seen.add(kind)
    quiz_shot("quiz_%s" % kind)
    if ex.reveal:
        G.MOCK.Button(G.SirrPopQuiz, "Check").Click(G.MOCK.Button(G.SirrPopQuiz, "Check"))
        quiz_shot("quiz_%s_checked" % kind)
    quiz_answer(False)
    quiz_shot("quiz_%s_answered_wrong" % kind)
    if len(seen) >= 3: break
for i in range(3):
    if Q.Current() is None: break
    if not Q.Current().answered: quiz_answer(True)
    Q.Frame().next.Click(Q.Frame().next)
quiz_shot("quiz_end")
# long texts: a long meaning and a long phrase
for it in ns.LANG["xx"]["words"].values():
    it.m = "Hello there, and good morning to you and to everyone in the whole guild hall tonight"
    it.s = it.t = "hola hola buenos dias a todos y a todas en la sala del gremio esta noche"
for kind in ["say", "mean", "rev"]:
    for i in range(80):
        Q.Show("xx")
        ex = Q.Current()
        if s(ex.kind) == kind: break
    quiz_shot("quiz_long_%s" % kind)
    if ex.reveal:
        G.MOCK.Button(G.SirrPopQuiz, "Check").Click(G.MOCK.Button(G.SirrPopQuiz, "Check"))
        quiz_shot("quiz_long_%s_checked" % kind)
    quiz_answer(False); quiz_shot("quiz_long_%s_wrong" % kind)
print("pictures in", OUT)
