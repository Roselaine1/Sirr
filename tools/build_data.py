#!/usr/bin/env python3
"""Builds Sirr's Data.lua and Fonts/SirrNaskh.ttf from tools/course.py.

WoW draws text without any Arabic support: no joining, no vowel-mark placement, left to right.
So every Arabic word the addon shows is typeset here, with HarfBuzz and the Amiri font, and baked
into the font as one ready-made glyph at a Private Use Area code point (tools/bake.py). In the
data each Arabic text has two forms:
  the real text (for the game's text-to-speech, and searching), and
  "shown" text: the same with every Arabic word swapped for its glyph, words in right-to-left
  order, so English and Arabic can share one line.

Run:  python3 tools/build_data.py      (needs uharfbuzz and fonttools)
Then run the tests: python3 tests/run.py
"""
import os, re, sys, unicodedata
from fontTools import subset
from fontTools.ttLib import TTFont

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, HERE)
from course import LETTERS, LESSONS, UNITS, EXTRA, UI  # noqa: E402
from bake import bake  # noqa: E402

SRC_FONT = os.path.join(HERE, "Amiri-Regular.ttf")
OUT_FONT = os.path.join(ROOT, "Fonts", "SirrNaskh.ttf")
OUT_DATA = os.path.join(ROOT, "Data.lua")
FAMILY = "Sirr Naskh"

ARABIC = "\u0600-\u06FF\u0750-\u077F\uFB50-\uFDFF\uFE70-\uFEFF"
TATWEEL = "\u0640"
AR_CHAR = re.compile("[" + ARABIC + "]")
# A run of Arabic: Arabic words (with their marks and punctuation) and the spaces between them.
AR_RUN = re.compile("[" + ARABIC + "](?:[" + ARABIC + r"!?.,:]|\s(?=[" + ARABIC + "]))*[!?.]?")
HARAKAT = re.compile("[\u064B-\u065F\u0670]")
# Latin text and the transliteration letters (ā, ḥ, ṣ, ʿ, ʾ ...), kept in every Sirr font.
LATIN = set(range(0x20, 0x7F)) | set(range(0xA0, 0x180)) | {0x2BE, 0x2BF, 0x1E0C, 0x1E0D, 0x1E24, 0x1E25,
        0x1E62, 0x1E63, 0x1E6C, 0x1E6D, 0x1E92, 0x1E93, 0x2013, 0x2014, 0x2018, 0x2019, 0x201C, 0x201D, 0x2026, 0x00B7}


def bare(s):
    return HARAKAT.sub("", s).replace(TATWEEL, "")


class Baker:
    """Collects every Arabic word, then bakes them all at once."""

    def __init__(self):
        self.words = []
        self.index = {}

    def word(self, w):
        if w not in self.index:
            self.index[w] = len(self.words)
            self.words.append(w)
        return ("W", w)

    def show(self, text):
        """Mixed text: a list of plain strings and ("W", word) tokens, in left-to-right order."""
        out, pos = [], 0
        for m in AR_RUN.finditer(text):
            if m.start() > pos:
                out.append(text[pos:m.start()])
            words = m.group(0).split()
            for i, w in enumerate(reversed(words)):   # right to left: the first word goes rightmost
                if i:
                    out.append(" ")
                out.append(self.word(w))
            pos = m.end()
        if pos < len(text):
            out.append(text[pos:])
        return out


def lua_str(s):
    return '"' + s.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n") + '"'


def tiles_letters(word):
    """The letters of a one-word item, one tile each (bare, alone), or None."""
    b = bare(word)
    if " " in b or not (2 <= len(b) <= 7):
        return None
    return list(b)


def build():
    bk = Baker()

    def word_item(k, a, t, m, f=None, v=None):
        it = dict(k=k, a=a, s=bk.show(a), t=t, m=m, id="W:" + a)
        if f:
            it["f"], it["fa"] = bk.show(f), f
        if v:
            it["v"] = v
        if k == "W":
            lt = tiles_letters(a)
            if lt:
                it["lt"] = [bk.show(x) for x in lt]
                it["lta"] = lt
        ws = a.split()
        if 2 <= len(ws) <= 8:
            it["wt"] = [bk.show(x) for x in ws]
            it["wta"] = ws
        return it

    letters = []
    for (c, n, name, t, tip, w, wt, wm, j) in LETTERS:
        forms = [c, c + TATWEEL, TATWEEL + c + TATWEEL, TATWEEL + c] if j else [c, c, TATWEEL + c, TATWEEL + c]
        letters.append(dict(c=c, cs=bk.show(c), n=n, ns=bk.show(n), name=name, t=t, tip=bk.show(tip), w=w,
                            ws=bk.show(w), wt=wt, wm=wm, j=j, forms=[bk.show(f) for f in forms]))
    lessons = []
    for L in LESSONS:
        items = []
        for c in L.get("letters", ""):
            items.append(dict(k="L", c=c, id="L:" + c))
        for a, t, m in L.get("w", []):
            items.append(word_item("W", a, t, m))
        for row in L.get("p", []):
            a, t, m = row[:3]
            f = row[3] if len(row) > 3 else None
            v = row[4] if len(row) > 4 else None
            items.append(word_item("P", a, t, m, f=f, v=v))
        prev = None
        for row in L.get("d", []):
            sp, a, t, m = row[:4]
            v = row[4] if len(row) > 4 else None
            it = word_item("D", a, t, m, v=v)
            it["sp"] = sp
            if prev and sp == "a" and prev["sp"] == "b":
                it["ps"], it["pa"], it["pt"], it["pm"] = prev["s"], prev.get("v") or prev["a"], prev["t"], prev["m"]
            prev = it
            items.append(it)
        lessons.append(dict(id=L["id"], u=L["u"], t=bk.show(L["t"]), sub=bk.show(L["sub"]), who=L.get("who"),
                            speak=L["u"] == 0, intro=[bk.show(p) for p in L["intro"]],
                            letters=list(L.get("letters", "")), items=items))
    # every letter alone, for answer tiles and anywhere a letter stands by itself
    for c, *_ in LETTERS:
        bk.word(c)
    for c, *_ in EXTRA:
        bk.word(c)
    for w in UI:
        bk.word(w)
    return bk, letters, lessons


def render(tokens, codes):
    parts = []
    for t in tokens:
        parts.append(codes[t[1]] if isinstance(t, tuple) else t)
    return "".join(parts)


def write_lua(bk, letters, lessons, codes):
    S = lambda toks: lua_str(render(toks, codes))  # noqa: E731
    out = [
        "-- Sirr — the course (generated by tools/build_data.py from tools/course.py; don't edit by hand).",
        "-- Every Arabic text has its real spelling (a, for speech and search) and a shown form (s):",
        "-- each Arabic word there is one ready-typeset glyph in Fonts\\SirrNaskh.ttf, laid out right to left.",
        "",
        "local _, ns = ...",
        "ns.UNITS = { " + ", ".join(lua_str(u) for u in UNITS) + " }",
        "ns.LETTERS = {",
    ]
    for L in letters:
        out.append("    { c = %s, cs = %s, n = %s, ns = %s, name = %s, t = %s, tip = %s, w = %s, ws = %s, wt = %s, wm = %s, j = %s,\n"
                   "      forms = { %s } }," % (
                       lua_str(L["c"]), S(L["cs"]), lua_str(L["n"]), S(L["ns"]), lua_str(L["name"]), lua_str(L["t"]),
                       S(L["tip"]), lua_str(L["w"]), S(L["ws"]), lua_str(L["wt"]), lua_str(L["wm"]),
                       "true" if L["j"] else "false", ", ".join(S(f) for f in L["forms"])))
    out.append("}")
    out.append("ns.LESSONS = {")
    for L in lessons:
        out.append("    { id = %s, u = %d, t = %s, sub = %s, letters = { %s }%s%s," % (
            lua_str(L["id"]), L["u"] + 1, S(L["t"]), S(L["sub"]), ", ".join(lua_str(c) for c in L["letters"]),
            ", speak = true" if L["speak"] else "", (", who = " + lua_str(L["who"])) if L["who"] else ""))
        out.append("      intro = { %s }," % ", ".join(S(p) for p in L["intro"]))
        out.append("      items = {")
        for it in L["items"]:
            if it["k"] == "L":
                out.append("        { k = \"L\", c = %s, id = %s }," % (lua_str(it["c"]), lua_str(it["id"])))
                continue
            extra = ""
            if "lt" in it:
                extra += ", lt = { %s }, lta = { %s }" % (", ".join(S(x) for x in it["lt"]), ", ".join(lua_str(x) for x in it["lta"]))
            if "wt" in it:
                extra += ", wt = { %s }, wta = { %s }" % (", ".join(S(x) for x in it["wt"]), ", ".join(lua_str(x) for x in it["wta"]))
            if "f" in it:
                extra += ", f = %s, fa = %s" % (S(it["f"]), lua_str(it["fa"]))
            if "v" in it:
                extra += ", v = %s" % lua_str(it["v"])
            if "ps" in it:
                extra += ", ps = %s, pa = %s, pt = %s, pm = %s" % (S(it["ps"]), lua_str(it["pa"]), lua_str(it["pt"]), lua_str(it["pm"]))
            sp = ", sp = %s" % lua_str(it["sp"]) if it["k"] == "D" else ""
            out.append("        { k = %s%s, a = %s, s = %s, t = %s, m = %s, id = %s%s }," % (
                lua_str(it["k"]), sp, lua_str(it["a"]), S(it["s"]), lua_str(it["t"]), lua_str(it["m"]), lua_str(it["id"]), extra))
        out.append("      } },")
    out.append("}")
    out.append("-- the shown form of each letter on its own (answer tiles, sound breakdowns)")
    out.append("ns.ALONE = { %s }" % ", ".join("[%s] = %s" % (lua_str(c), lua_str(codes[c])) for c, *_ in LETTERS + EXTRA))
    out.append("-- letters and signs beyond the 28: name, sound, tip")
    out.append("ns.EXTRA = {")
    for c, name, t, tip in EXTRA:
        out.append("    [%s] = { name = %s, t = %s, tip = %s }," % (lua_str(c), lua_str(name), lua_str(t), lua_str(tip)))
    out.append("}")
    out.append("-- Arabic in the addon's own interface: real text = shown text")
    out.append("ns.UI_AR = { %s }" % ", ".join("[%s] = %s" % (lua_str(w), lua_str(codes[w])) for w in UI))
    open(OUT_DATA, "w", encoding="utf-8", newline="\n").write("\n".join(out) + "\n")


def make_font(bk):
    tmp = OUT_FONT + ".full.ttf"
    codes = bake(SRC_FONT, bk.words, tmp)
    # keep only what's used: the baked words (and the glyphs they're built from) and Latin text
    keep = LATIN | {ord(v) for v in codes.values()}
    opts = subset.Options()
    opts.layout_features = []
    opts.name_IDs = ["*"]
    opts.notdef_outline = True
    opts.glyph_names = False
    opts.hinting = False
    font = TTFont(tmp)
    sub = subset.Subsetter(opts)
    sub.populate(unicodes=keep)
    sub.subset(font)
    for rec in font["name"].names:
        if rec.nameID in (1, 4, 16):
            rec.string = FAMILY
        elif rec.nameID == 6:
            rec.string = FAMILY.replace(" ", "")
        elif rec.nameID == 3:
            rec.string = FAMILY + " (made from Amiri for Sirr)"
    font.save(OUT_FONT)
    os.remove(tmp)
    return codes


if __name__ == "__main__":
    bk, letters, lessons = build()
    codes = make_font(bk)
    write_lua(bk, letters, lessons, codes)
    print("%d Arabic words baked; font %d KB; %d lessons" % (len(bk.words), os.path.getsize(OUT_FONT) // 1024, len(lessons)))
