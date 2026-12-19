#!/usr/bin/env python3
"""The text-fit check: opens every page of the book (every tab, every lesson page, one of each
exercise kind with the course's longest texts, the end cards, the pop quiz) and checks, at three
screen sizes with the Window size slider at its min, default and max, that no text leaves its
box. Texts are measured with the real font file they're set in (tools/render.py).

    python3 tools/check_layout.py [--langs xx,yy] [--sizes small,default,4k]

Languages: the core's made-up ones (xx: Fake A, yy: Fake B; the default here), or a language
module's (Sirr: Arabic's tools/check_layout.py runs this with --langs ar). Sizes: small is a
1280x720 screen, default 1920x1080, 4k 3840x2160, each with Window size at 60%, 100% and 160%.

A problem is any of these, one line each (exit 1 when there is one, else 0):
  - a text's drawn extent (its lines at its font's real widths, wrapped at its width, 1.76x the
    size per line) reaches out of its own box or out of the nearest frame that draws a background
    or border (a card, a button, the page, the pop quiz): "spills right by 14px"
  - two visible texts overlap by more than 1px: 'overlaps "<other text>"'; a text runs over a
    bar, line, meter or picture, or over a button or card it isn't on (its own are fine). In a
    scrolling list the whole list is checked, not just what's in view
  - a card's picture (UI.lua U.Picture, with its ink frame) under a text, a button or a card, or
    reaching out of the card it's on
  - a text is cut short with "..." (one line that doesn't fit, more lines than allowed, or more
    lines than its box's height holds): long text wraps or shrinks instead
  - a character the text's font doesn't have (it would show as a box)
  - right-to-left text (a language's baked words) wrapped between two of its words: the game
    wraps left to right, so its lines would read in the wrong order
  - a card or button that reaches out of the frame it sits in; the book or the pop quiz bigger
    than the screen
  - the minimap button's tooltip showing a language's baked words (the game's tooltip font has none)
"""
import os, sys, argparse
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import render
from render import s

SCREENS = {"small": (1280, 720, "720p"), "default": (1920, 1080, "1080p"), "4k": (3840, 2160, "4K")}
WINDOW = [(0.6, "min"), (1.0, "default"), (1.6, "max")]
TOL = 1.0
LONG_M = "Hello there, and good morning to you and to everyone in the whole guild hall tonight"
LONG_S = "hola hola buenos dias a todos y a todas en la sala del gremio esta noche"
LONG_T = "Water, please, and a much longer title that has to fit on one row of the list"
# a reply exercise with phrases of a real long sentence's length: each too long for half a row but
# not shrunk (four full rows of choices), and a three-line answer after a wrong pick (Sirr: Spanish's
# "No soy de México, pero estoy aprendiendo español." spilled out of the card this way)
REPLY = {"s": "No soy de aqui, pero estoy aprendiendo a hablar bien.",
         "t": "noh SOY deh ah-KEE, PEH-roh ehs-TOY ah-prehn-DYEHN-doh ah ah-BLAHR BYEHN",
         "m": "I'm not from here, but I'm learning to speak it well.",
         "ps": "Soy Ana. De donde eres tu?", "pt": "SOY AH-nah. deh DOHN-deh EH-rehs TOO",
         "pm": "I'm Ana. Where are you from?"}
# a picture on a card (Practice.PIC_KINDS: say, rev, buildW) with the most under it: a say card whose
# task takes three lines, and a rev card whose choices are each too long for half a row
TASK = ("You're at the counter of a busy cafe by the harbour, the waiter is looking your way and the "
        "people behind you are getting restless. Ask for a coffee with milk, politely, and say that "
        "you'd like to sit outside.")
# and its meaning, shown under the answer once the task card is checked
TASK_M = ("Could I have a coffee with milk, please? And if it's no trouble, I'd like to sit outside "
          "on the terrace where it's sunny.")
LONG_OPT = "hola hola buenos dias a todos y a todas en la sala del gremio"

LUA_HELPERS = r"""
local H = {}
-- every shown button under a frame whose label holds a text
function H.Buttons(f, text, out)
    out = out or {}
    for _, k in ipairs(f.__kids or {}) do
        if k.__shown then
            if k.__kind == "Button" and k.text and k.text.__text and k.text.__text:find(text, 1, true) then out[#out + 1] = k end
            H.Buttons(k, text, out)
        end
    end
    return out
end
function H.Click(f, text)
    local b = MOCK.Button(f, text)
    if b then b:Click() return true end
    return false
end
-- answers the practice run's current question (right or wrong)
function H.Answer(right)
    local P = Sirr.Practice
    local ex = P.Current()
    if not ex then return false end
    if ex.self then
        if ex.reveal then P.Reveal() end
        P.Grade(right)
    elseif ex.build then
        local n = #ex.build.answer
        for want = 1, n do
            local w = right and want or (n - want + 1)
            for idx, slot in ipairs(ex.build.tiles) do if slot == w then P.Tile(idx) end end
        end
        P.Check()
    else
        for i, o in ipairs(ex.opts) do
            if (o.right and true or false) == right then P.Choose(i) return true end
        end
        P.Choose(1)
    end
    return true
end
-- answers every question of the run, then its end card shows
function H.Finish()
    for _ = 1, 200 do
        if not Sirr.Practice.Current() then return true end
        H.Answer(true)
        Sirr.Practice.Next()
    end
end
return H
"""


def short(text, n=34):
    t = render.PUA.sub("\u25c6", text).replace("\n", " / ")
    return t if len(t) <= n else t[:n - 1] + "\u2026"


class Checker:
    def __init__(self, game, sizes):
        self.game = game
        self.sizes = sizes
        self.problems = {}          # (page, what) -> {size label: px}
        self.order = []
        self.pages = 0

    def add(self, page, size, what, px=0):
        key = (page, what)
        if key not in self.problems:
            self.problems[key] = {}
            self.order.append(key)
        self.problems[key][size] = max(px, self.problems[key].get(size, 0))

    # --- the frames -------------------------------------------------------------------------
    def framed(self, lay, f):
        """Whether a frame draws a background or a border of its own."""
        if f["edges"]: return True
        r = lay.rect(f)
        for reg in render.regions(f):
            if reg["__kind"] == "Texture" and reg["__shown"] and s(reg["__layer"]) == "BACKGROUND":
                rr = lay.rect(reg)
                if abs(rr[0] - r[0]) < 1 and abs(rr[1] - r[1]) < 1 and abs(rr[2] - r[2]) < 1 and abs(rr[3] - r[3]) < 1:
                    return True
        return False

    def bounds(self, lay, o):
        """The box something must stay in: its nearest framed ancestor; inside a scrolling list,
        the list's width and its content's height."""
        f, child = o["__parent"], o
        while f is not None:
            if f["__kind"] == "ScrollFrame":
                sr, cr = lay.rect(f), lay.rect(child)
                return (sr[0], sr[1], sr[0] + sr[2], cr[1] + cr[3]), "the scrolling list"
            if f["__kind"] != "FontString" and self.framed(lay, f):
                r = lay.rect(f)
                return (r[0], r[1], r[0] + r[2], r[1] + r[3]), "its frame"
            child, f = f, f["__parent"]
        return None, None

    def walk(self, o, out):
        if not o["__shown"]: return
        out.append(o)
        for r in render.regions(o):
            if r["__shown"]: out.append(r)
        for k in render.kids(o): self.walk(k, out)

    # --- one page at one size -----------------------------------------------------------------
    def check(self, page, root, scale, size, screen):
        lay = render.Layout(self.game, root, scale)
        objs = []
        self.walk(root, objs)
        rr = lay.rect(root)
        if rr[2] > screen[0] + TOL or rr[3] > screen[1] + TOL:
            self.add(page, size, "%s is bigger than the screen" % ("the book" if root["__id"] == self.game.G.SirrBook["__id"] else "the card"),
                     round(max(rr[2] - screen[0], rr[3] - screen[1])))
        texts = []
        for o in objs:
            kind = o["__kind"]
            if kind == "FontString":
                if s(o["__text"]) == "": continue
                texts.append(o)
                self.check_text(lay, page, size, o)
            elif o["__id"] != root["__id"] and kind in ("Frame", "Button") and self.framed(lay, o):
                b, what = self.bounds(lay, o)
                if b is None: continue
                r = lay.rect(o)
                worst = self.over((r[0], r[1], r[0] + r[2], r[1] + r[3]), b)
                if worst:
                    label = o["text"] and s(o["text"]["__text"])
                    name = ('the button "%s"' % short(label)) if label else "a card"
                    self.add(page, size, "%s reaches out of %s %s" % (name, what, worst[0]), worst[1])
        self.overlaps(lay, page, size, objs, texts)

    def container(self, lay, o):
        """The scrolling list something is in: (its id, the part in view), or (None, None)."""
        f = o["__parent"]
        while f is not None:
            if f["__kind"] == "ScrollFrame" or f["__clips"]:
                r = lay.rect(f)
                return f["__id"], (r[0], r[1], r[0] + r[2], r[1] + r[3])
            f = f["__parent"]
        return None, None

    def drawn(self, lay, o):
        """A texture's box, or None when it's a background or border (of its own frame), a
        highlight, invisible or too thin to matter."""
        if s(o["__layer"]) == "HIGHLIGHT": return None
        owner = o["__parent"]
        c = o["__color"]
        alpha = (c[4] if c and c[4] is not None else 1) * (owner["__alpha"] if owner else 1)
        if o["picture"]: return self.box(lay, o)        # a card's picture or its frame: always counts
        if alpha < 0.05: return None
        if o["__kind"] == "Line":
            if not o["__start"]: return None
            pr = lay.rect(owner); sc = pr[4]
            xs = [pr[0] + o["__start"][1] * sc, pr[0] + o["__finish"][1] * sc]
            ys = [pr[1] + pr[3] - o["__start"][2] * sc, pr[1] + pr[3] - o["__finish"][2] * sc]
            return (min(xs) - 4 * sc, min(ys) - 4 * sc, max(xs) + 4 * sc, max(ys) + 4 * sc)
        r = lay.rect(o)
        if r[2] < 0.5 or r[3] < 0.5: return None
        if owner is not None:
            edges = owner["edges"]
            if edges and o["__id"] in [e["__id"] for e in edges.values()]: return None
            orr = lay.rect(owner)
            if s(o["__layer"]) == "BACKGROUND" and abs(r[0] - orr[0]) < 1 and abs(r[1] - orr[1]) < 1 \
                    and abs(r[2] - orr[2]) < 1 and abs(r[3] - orr[3]) < 1:
                return None
        return (r[0], r[1], r[0] + r[2], r[1] + r[3])

    @staticmethod
    def box(lay, o):
        r = lay.rect(o)
        return (r[0], r[1], r[0] + r[2], r[1] + r[3])

    def overlaps(self, lay, page, size, objs, texts):
        """Texts over each other, over a picture, line, bar or meter, or over a button or card
        they don't belong to. Inside a scrolling list the whole list counts (what's scrolled out
        of view is checked too); between a list and the rest of the page, only what's in view."""
        def item(o, e):
            cid, view = self.container(lay, o)
            return (o, e, cid, view)
        ext = []
        for o in texts:
            if o["underlay"]: continue      # a faint guide drawn under the ink on purpose (Trace)
            t, box, e, xs = lay.text_of(o)
            ext.append(item(o, e))
        pics, frames = [], []
        root_id = lay.root_id
        for o in objs:
            if o["__kind"] in ("Texture", "Line"):
                e = self.drawn(lay, o)
                if e: pics.append(item(o, e))
            elif o["__kind"] in ("Frame", "Button") and o["__id"] != root_id and self.framed(lay, o):
                r = lay.rect(o)
                frames.append(item(o, (r[0], r[1], r[0] + r[2], r[1] + r[3])))

        def meet(a, b):
            ea, eb = a[1], b[1]
            if a[2] != b[2]:          # different lists (or one outside any): only what's in view
                for it in (a, b):
                    if it[3]:
                        v = it[3]
                        e = (max(it[1][0], v[0]), max(it[1][1], v[1]), min(it[1][2], v[2]), min(it[1][3], v[3]))
                        if it is a: ea = e
                        else: eb = e
            dx = min(ea[2], eb[2]) - max(ea[0], eb[0])
            dy = min(ea[3], eb[3]) - max(ea[1], eb[1])
            return round(min(dx, dy)) if dx > TOL and dy > TOL else 0

        def ancestors(o):
            out, f = set(), o["__parent"]
            while f is not None:
                out.add(f["__id"]); f = f["__parent"]
            return out
        anc = {}
        for a in ext: anc[a[0]["__id"]] = ancestors(a[0])
        for i in range(len(ext)):
            a = ext[i]
            for j in range(i + 1, len(ext)):
                px = meet(a, ext[j])
                if px:
                    first, second = sorted([s(a[0]["__text"]), s(ext[j][0]["__text"])])
                    self.add(page, size, '"%s" overlaps "%s"' % (short(first), short(second)), px)
            mine = anc[a[0]["__id"]]
            for p in pics:
                px = meet(a, p)
                if px:
                    what = "picture" if p[0]["picture"] else "line" if p[0]["__kind"] == "Line" else "bar, line or picture"
                    self.add(page, size, '"%s" runs over a %s drawn on the page' % (short(s(a[0]["__text"])), what), px)
            for f in frames:
                if f[0]["__id"] in mine: continue
                # (a frame inside the text's own frame, like a chip on a row, still counts)
                px = meet(a, f)
                if px:
                    label = f[0]["text"] and s(f[0]["text"]["__text"])
                    self.add(page, size, '"%s" runs over %s' % (short(s(a[0]["__text"])),
                             ('the button "%s"' % short(label)) if label else "a card it isn't on"), px)
        # a picture: under a button or card (drawn over it: regions draw under child frames), or
        # out of the card it's on
        for p in pics:
            if not p[0]["picture"]: continue
            own = ancestors(p[0])
            for f in frames:
                if f[0]["__id"] in own: continue
                px = meet(p, f)
                if px:
                    label = f[0]["text"] and s(f[0]["text"]["__text"])
                    self.add(page, size, "a picture lies under %s" % (('the button "%s"' % short(label)) if label else "a card"), px)
            b, where = self.bounds(lay, p[0])
            worst = b and self.over(p[1], b)
            if worst:
                self.add(page, size, "a picture reaches out of %s %s" % (where, worst[0]), worst[1])

    @staticmethod
    def over(e, b):
        """How far a box reaches out of another: (which way, px), or None."""
        sides = [("left", b[0] - e[0]), ("right", e[2] - b[2]), ("up", b[1] - e[1]), ("down", e[3] - b[3])]
        way, px = max(sides, key=lambda x: x[1])
        return (way, round(px)) if px > TOL else None

    def check_text(self, lay, page, size, o):
        t, box, e, xs = lay.text_of(o)
        text = s(o["__text"])
        name = '"%s"' % short(text)
        if t.file is None:
            self.add(page, size, "%s isn't set in a Sirr font" % name)
        else:
            have = render.cmap(t.file)
            missing = sorted({c for c in text if c != "\n" and ord(c) not in have})
            if missing:
                self.add(page, size, "%s has characters its font lacks (they show as boxes): %s"
                         % (name, " ".join("U+%04X" % ord(c) for c in missing)))
        if t.cut:
            self.add(page, size, "%s is %s" % (name, t.cut))
        heightset = o["__hset"] or self.both_v(o)
        if heightset:
            room = max(1, int((box[3] + TOL) // t.lh))
            if len(t.lines) > room:
                self.add(page, size, "%s is cut short with \"...\" (%d lines, its box holds %d)" % (name, len(t.lines), room))
        # its own box (sideways: a word wider than the width; up and down: a box set smaller)
        own = (box[0], box[1] if heightset else e[1], box[0] + box[2], box[1] + box[3] if heightset else e[3])
        if o["__wsetreal"] or lay._both(o) or heightset:
            worst = self.over(e, own)
            if worst:
                self.add(page, size, "%s spills %s out of its own box by %dpx" % (name, worst[0], worst[1]), worst[1])
        b, what = self.bounds(lay, o)
        if b:
            worst = self.over(e, b)
            if worst:
                self.add(page, size, "%s spills %s out of %s by %dpx" % (name, worst[0], what, worst[1]), worst[1])
        # right-to-left words wrapped between two of them
        if render.PUA.search(text) and len(t.lines) > text.count("\n") + 1:
            for a, b2 in zip(t.lines, t.lines[1:]):
                wa, wb = a.split(" ")[-1:], b2.split(" ")[:1]
                if wa and wb and render.PUA.search(wa[0]) and render.PUA.search(wb[0]):
                    self.add(page, size, "%s wraps between two right-to-left words (its lines would read in the wrong order)" % name)
                    break

    @staticmethod
    def both_v(o):
        pts = [s(p[1]) for p in (o["__points"].values() if o["__points"] else [])]
        return any(render.POS[p][1] == 0 for p in pts) and any(render.POS[p][1] == 1 for p in pts)

    # --- a page at every size ------------------------------------------------------------------
    def snap(self, page, root=None):
        G, ns = self.game.G, self.game.ns
        root = root or G.SirrBook
        quiz = root["__id"] != G.SirrBook["__id"]
        self.pages += 1
        keep_scale = ns.S().scale
        keep_screen = (G.UIParent["__w"], G.UIParent["__h"])
        for name in self.sizes:
            w, h, label = SCREENS[name]
            for ws, wl in WINDOW:
                G.UIParent["__w"], G.UIParent["__h"] = w, h
                ns.S().scale = ws
                if quiz: ns.Quiz.Place()
                else: ns.Book.Fit()
                self.check(page, root, root["__scale"], "%s %s" % (label, wl), (w, h))
        G.UIParent["__w"], G.UIParent["__h"] = keep_screen
        ns.S().scale = keep_scale
        if quiz: ns.Quiz.Place()
        else: ns.Book.Fit()

    def report(self):
        lines = []
        for page, what in self.order:
            sizes = self.problems[(page, what)]
            all9 = len(sizes) == 3 * len(self.sizes)
            lines.append("%s %s: %s" % (page, "all sizes" if all9 else ",".join(sizes), what))
        return lines


# === THE PAGES ===================================================================================
def voices(game, on):
    """A voice for the current language (on) or none."""
    G, lua = game.G, game.lua
    if not on:
        G.MOCK.voices = lua.table(); return
    def_ = game.ns.Lang()
    hint = s(def_.voice[1]) if def_ and def_.voice else s(def_.name)
    G.MOCK.voices = lua.table_from([lua.table_from({"voiceID": 7, "name": "Microsoft Test - " + hint})])
    if not def_.voice:   # a language without voice hints: pick the voice by hand
        game.ns.Speech.SetPicked("Microsoft Test - " + hint)


def longest(items, key):
    best, n = None, -1
    for it in items:
        v = key(it)
        if v is not None and len(s(v)) > n: best, n = it, len(s(v))
    return best


def lang_pages(ck, game, H, lang, extra=None):
    """Every page of a language, each checked at every size."""
    G, ns, lua = game.G, game.ns, game.lua
    B, P, Q = ns.Book, ns.Practice, ns.Quiz
    ns.SetLang(lang)
    def_ = ns.Lang()
    tag = s(def_.id)
    snap = lambda name, root=None: ck.snap("%s %s" % (tag, name), root)
    words = list(def_.words.values())
    lessons = list(def_.lessons.values())

    for voice in (False, True):
        voices(game, voice)
        v = " (voice)" if voice else " (no voice)"
        B.Show("home"); snap("home" + v)
        B.Show("contracts"); snap("contracts" + v)
        for L in lessons:
            B.Show("lesson", L.id); snap("lesson %s%s" % (s(L.id), v))
            shown = H.Buttons(G.SirrBook, "Letter by letter")
            if len(shown):
                for b in shown.values(): b.Click(b)
                snap("lesson %s, letter by letter%s" % (s(L.id), v))
    voices(game, True)
    B.Show("review"); snap("review (empty deck)")
    B.Show("dictionary"); snap("dictionary")
    B.Show("settings"); snap("settings")
    for t in (def_.tabs.values() if def_.tabs else []):
        B.Show(t.key); snap("tab " + s(t.key))
    if extra: extra(ck, game, H, snap)

    # one of each exercise kind, with the longest texts that fit it: asked, checked, answered wrong
    B.Show("review")
    page = B.PageFrame("review")
    kinds = sorted(set([s(k) for k in P.KINDS.keys()] + ([s(k) for k in def_.kinds.keys()] if def_.kinds else [])))
    picks = [("long meaning", lambda it: it.m), ("long phrase", lambda it: it.s), ("long reading", lambda it: it.t),
             ("long reply", lambda it: it.ps), ("long written", lambda it: it.f), ("long note", lambda it: it.note), ("long tiles", lambda it: it.wt and len(it.wt))]
    for kind in kinds:
        done = set()
        for label, key in picks:
            pool = [it for it in def_["items"].values() if key(it)]
            pool.sort(key=lambda it: -len(s(key(it))) if not isinstance(key(it), int) else -key(it))
            for it in pool[:12]:
                if kind not in [s(k) for k in P.Kinds(it).values()]: continue
                ex = P.Make(it, kind)
                if ex is None or s(ex.kind) != kind: continue
                if s(it.id) in done: break
                done.add(s(it.id))
                name = "exercise %s (%s)" % (kind, label)
                if page.holder: page.holder.Hide(page.holder)
                P.Start(page, lua.table_from([ex]), lua.eval("{ onDone = function() end, noRetry = true }"))
                snap(name)
                if ex.reveal:
                    P.Reveal(); snap(name + ", checked")
                H.Answer(False); snap(name + ", answered wrong")
                P.Hide()
                break

    # the end cards: a contract (next: the longest title; a course of one contract has no next,
    # so that card is skipped), a role-play, a quick round, a review
    titled = longest(lessons[1:], lambda L: L.t)
    p = ns.P()
    if titled is not None:
        before = lessons[[s(L.id) for L in lessons].index(s(titled.id)) - 1]
        for L in lessons:
            if L == titled: break
            p.done[L.id] = True
        B.Show("lesson", before.id)
        H.Click(G.SirrBook, "Start the test"); snap("contract test, first question")
        H.Answer(True); B.Show("lesson", before.id); snap("lesson %s (test half done)" % s(before.id))
        H.Click(G.SirrBook, "Continue the test"); H.Finish(); snap("end card: contract fulfilled")
    talk = [L for L in lessons if any(it.ps for it in L["items"].values())]
    if talk:
        B.Show("lesson", talk[0].id)
        H.Click(G.SirrBook, "Role-play"); snap("role-play"); H.Finish(); snap("end card: role-play")
    for it in words: ns.AddItem(it.id)
    lua.execute("for _, c in pairs(Sirr.P().srs) do c.d = c.d - 40 end")
    B.Show("home"); snap("home (reviews due)")
    H.Click(G.SirrBook, "Go"); snap("quick round"); H.Finish(); snap("end card: quick round")
    B.Show("review"); snap("review (deck)")
    H.Click(G.SirrBook, "Review "); H.Finish(); snap("end card: review")
    # Home with the longest titles in its list, and ready for the next set
    byTitle = sorted(lessons, key=lambda L: -len(s(L.t)))
    for L in byTitle[:3]:
        p.done[L.id] = None
        p.resume[L.id] = lua.eval("{ ids = {}, kinds = {}, at = 1 }")
    B.Show("home"); snap("home (long titles)")
    lua.execute("for _, c in pairs(Sirr.P().srs) do c.b = 5; c.d = c.d + 999 end")
    B.Show("home"); snap("home (ready)")
    B.Show("contracts"); snap("contracts (most fulfilled)")
    for L in lessons: p.done[L.id] = True
    for L in byTitle[:3]: p.resume[L.id] = None
    B.Show("contracts"); snap("contracts (every contract fulfilled)")
    B.Show("settings"); snap("settings (progress)")

    # the pop quiz: each kind with the longest phrase and meaning, a letter (when the language has
    # cards without a meaning); asked, checked, answered wrong; the end
    G.SirrBook.Hide(G.SirrBook)
    quizzed = [("long meaning", longest(words, lambda it: it.m)), ("long phrase", longest(words, lambda it: it.s))]
    if longest(words, lambda it: it.note): quizzed.append(("long note", longest(words, lambda it: it.note)))
    other = [it for it in def_["items"].values() if not it.m]
    if other: quizzed.append(("no meaning", other[0]))
    for label, it in quizzed:
        lua.eval("function(id) local p = Sirr.P(); p.srs = { [id] = { b = 1, d = 1 } } end")(it.id)
        seen = set()
        for _ in range(60):
            Q.Show(def_.id)
            ex = Q.Current()
            kind = s(ex.kind)
            if kind in seen: continue
            seen.add(kind)
            name = "pop quiz %s (%s)" % (kind, label)
            snap(name, G.SirrPopQuiz)
            if ex.reveal:
                b = G.MOCK.Button(G.SirrPopQuiz, "Check"); b.Click(b); snap(name + ", checked", G.SirrPopQuiz)
            if ex.self:
                b = Q.Frame()["no"]; b.Click(b)
            else:
                for idx, o in ex.opts.items():
                    if not o.right:
                        b = Q.Frame().opts[idx]; b.Click(b); break
            snap(name + ", answered wrong", G.SirrPopQuiz)
        while Q.Current() is not None:
            if not Q.Current().answered:
                b = Q.Frame()["no"] if Q.Current().self else Q.Frame().opts[1]
                if Q.Current().reveal and not Q.Frame().yes.IsShown(Q.Frame().yes):
                    c = G.MOCK.Button(G.SirrPopQuiz, "Check"); c.Click(c)
                b.Click(b)
            Q.Frame().next.Click(Q.Frame().next)
        snap("pop quiz end (%s)" % label, G.SirrPopQuiz)
        Q.Frame().Hide(Q.Frame())


def tooltip(ck, game, lang):
    """The minimap button's tooltip, with every lesson as the next contract."""
    G, ns, lua = game.G, game.ns, game.lua
    ns.SetLang(lang)
    def_ = ns.Lang()
    seen = []
    tip = G.GameTooltip
    tip.SetText = lambda self, t, *a: seen.append(s(t))
    tip.AddLine = lambda self, t, *a: seen.append(s(t))
    p = ns.P()
    keep = dict((k, v) for k, v in p.done.items())
    for k in list(keep): p.done[k] = None
    btn = G.SirrMinimapButton
    for L in def_.lessons.values():
        del seen[:]
        btn["__scripts"].OnEnter(btn)
        for t in seen:
            bad = sorted({c for c in t if render.PUA.match(c) or 0x600 <= ord(c) <= 0x6FF or 0xFB50 <= ord(c) <= 0xFEFF})
            if bad:
                ck.add("%s minimap tooltip" % s(def_.id), "-", '"%s" shows a language\'s own letters the tooltip\'s font lacks' % short(t))
        p.done[L.id] = True
    for k in list(p.done): p.done[k] = None
    for k, v in keep.items(): p.done[k] = v


def stress(game):
    """Fake A with long texts: a long meaning, phrase and title everywhere."""
    lua = game.lua
    lua.eval("""function(m, s, t)
        local def = Sirr.Lang()
        for _, it in ipairs(def.words) do it.m = m; it.s = s; it.t = s end
        def.lessons[2].t = t
        def.lessons[2].sub = t
    end""")(LONG_M, LONG_S, LONG_T)


def reply_stress(ck, game, H):
    """Fake A's reply exercise with sentence-long phrases (REPLY): asked, then answered wrong."""
    lua, ns = game.lua, game.ns
    ns.SetLang("xx")
    lua.eval("""function(r)
        local def = Sirr.Lang()
        for _, it in ipairs(def.words) do
            it.s, it.t, it.m = r.s .. " " .. it.id:sub(3, 4), r.t, r.m
            if it.ps then it.ps, it.pt, it.pm = r.ps, r.pt, r.pm end
        end
    end""")(lua.table_from(REPLY))
    voices(game, True)
    B, P = ns.Book, ns.Practice
    B.Show("review")
    page = B.PageFrame("review")
    for it in ns.Lang()["items"].values():
        if not it.ps: continue
        ex = P.Make(it, "reply")
        if page.holder: page.holder.Hide(page.holder)
        P.Start(page, lua.table_from([ex]), lua.eval("{ onDone = function() end, noRetry = true }"))
        ck.snap("xx exercise reply (sentence-long phrases)")
        H.Answer(False); ck.snap("xx exercise reply (sentence-long phrases), answered wrong")
        P.Hide()


def picture_stress(ck, game, H):
    """Fake A's cards with a picture and the most under it (TASK, LONG_OPT): asked, checked,
    answered wrong; in the book and in the pop quiz."""
    lua, ns, G = game.lua, game.ns, game.G
    ns.SetLang("xx")
    voices(game, True)
    lua.eval("""function(task, long, meaning)
        local def = Sirr.Lang()
        def.items["W:gracias"].task = task
        def.items["W:gracias"].m = meaning
        for i, it in ipairs(def.words) do
            if it.id ~= "W:gracias" then it.s = long .. " " .. i; it.a = it.s end
        end
    end""")(TASK, LONG_OPT, TASK_M)
    B, P, Q = ns.Book, ns.Practice, ns.Quiz
    XX = ns.LANG["xx"]
    B.Show("review")
    page = B.PageFrame("review")
    for iid, kind, label in [("W:gracias", "say", "a three-line task, a long meaning"), ("W:hola", "rev", "long one-per-row choices")]:
        ex = P.Make(XX["items"][iid], kind)
        if not ex.pic: sys.exit("picture stress: %s has no picture on its %s card" % (iid, kind))
        name = "xx exercise %s with a picture (%s)" % (kind, label)
        if page.holder: page.holder.Hide(page.holder)
        P.Start(page, lua.table_from([ex]), lua.eval("{ onDone = function() end, noRetry = true }"))
        ck.snap(name)
        if ex.reveal:
            P.Reveal(); ck.snap(name + ", checked")
        H.Answer(False); ck.snap(name + ", answered wrong")
        P.Hide()
    G.SirrBook.Hide(G.SirrBook)
    for iid, kind, label in [("W:gracias", "say", "a three-line task, a long meaning"), ("W:hola", "rev", "long choices")]:
        lua.eval("function(id) local p = Sirr.P(); p.srs = { [id] = { b = 1, d = 1 } } end")(iid)
        for _ in range(200):
            Q.Show("xx")
            ex = Q.Current()
            if s(ex.kind) == kind and s(ex.it.id) == iid: break
        else:
            sys.exit("picture stress: no %s pop quiz for %s" % (kind, iid))
        name = "xx pop quiz %s with a picture (%s)" % (kind, label)
        ck.snap(name, G.SirrPopQuiz)
        if ex.reveal:
            b = G.MOCK.Button(G.SirrPopQuiz, "Check"); b.Click(b); ck.snap(name + ", checked", G.SirrPopQuiz)
        if ex.self:
            b = Q.Frame()["no"]; b.Click(b)
        else:
            for idx, o in ex.opts.items():
                if not o.right:
                    b = Q.Frame().opts[idx]; b.Click(b); break
        ck.snap(name + ", answered wrong", G.SirrPopQuiz)
        Q.Frame().Hide(Q.Frame())


def main(argv=None, module=None, extra=None, default_langs="xx,yy"):
    ap = argparse.ArgumentParser(description="Sirr's text-fit check")
    ap.add_argument("--langs", default=default_langs)
    ap.add_argument("--sizes", default="small,default,4k")
    a = ap.parse_args(argv)
    sizes = [x for x in a.sizes.split(",") if x]
    for x in sizes:
        if x not in SCREENS: sys.exit("unknown size %s (small, default, 4k)" % x)
    langs = [x for x in a.langs.split(",") if x]
    total, pages = [], 0
    for lang in langs:
        for long in ([False, True] if module is None and lang == "xx" else [False]):
            game = render.Game(module=module, fake=module is None)
            if lang not in [s(d.id) for d in game.ns.Langs.values()]:
                sys.exit("no language %s here" % lang)
            H = game.lua.execute(LUA_HELPERS)
            ck = Checker(game, sizes)
            if long:
                game.ns.SetLang(lang); stress(game)
                lang_pages(ck, game, H, lang)
                total += ["long texts: " + l for l in ck.report()]
            else:
                tooltip(ck, game, lang)
                lang_pages(ck, game, H, lang, extra)
                total += ck.report()
            pages += ck.pages
    if module is None and "xx" in langs:
        game = render.Game(fake=True)
        H = game.lua.execute(LUA_HELPERS)
        ck = Checker(game, sizes)
        reply_stress(ck, game, H)
        total += ck.report(); pages += ck.pages
        game = render.Game(fake=True)
        H = game.lua.execute(LUA_HELPERS)
        ck = Checker(game, sizes)
        picture_stress(ck, game, H)
        total += ck.report(); pages += ck.pages
    if module is None:
        # the core alone: "Install a language"
        game = render.Game(fake=False)
        ck = Checker(game, sizes)
        game.ns.Book.Show("nolang"); ck.snap("no language")
        total += ck.report(); pages += ck.pages
    for line in total: print(line)
    n = len(sizes) * 3
    print("%d pages x %d sizes: %s" % (pages, n, "%d problems" % len(total) if total else "every text fits"))
    return 1 if total else 0


if __name__ == "__main__":
    sys.exit(main())
