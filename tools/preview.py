#!/usr/bin/env python3
"""Draws Sirr's book pages as pictures, without the game: runs the core with its made-up test
language (tests/fake_lang.lua) against the fake game in tests/mocks.lua, works out where every
frame, texture and text sits from their anchors, and draws them with Sirr's text font (Pillow,
tools/render.py). For checking the core's layouts by eye; tools/check_layout.py checks them
all. Language modules have their own preview (Sirr: Arabic's tools/preview.py draws the pages
with Arabic).

    python3 tools/preview.py [out folder]      (writes contracts.png, lesson.png, practice_*.png, ...)
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import render

OUT = sys.argv[1] if len(sys.argv) > 1 else "/tmp/sirr_preview"
game = render.Game(fake=True)
lua, G, ns = game.lua, game.G, game.ns
G.MOCK.voices = lua.table_from([lua.table_from({"voiceID": 7, "name": "Microsoft Zira - English (United States)"})])
s = render.s


def shot(name, frame=None):
    """A page (or the pop quiz) at scale 1."""
    os.makedirs(OUT, exist_ok=True)
    render.picture(game, frame or G.SirrBook).save(os.path.join(OUT, name + ".png"))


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
# pictures on the cards: a phrase's scene with its task (say), a word picture (rev)
for name, kind, iid in [("picture_say_task", "say", "W:gracias"), ("picture_rev", "rev", "W:hola")]:
    P.Start(G.SirrBook, lua.table_from([P.Make(XX["items"][iid], kind)]), lua.eval("{ onDone = function() end }"))
    shot(name)
    if kind == "say":
        P.Reveal(); shot(name + "_checked")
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
# pop quizzes with a picture: the phrase's scene with its task (say), a word picture (rev)
for name, kind, iid in [("quiz_picture_say_task", "say", "W:gracias"), ("quiz_picture_rev", "rev", "W:hola")]:
    lua.eval("function(id) Sirr.P('xx').srs = { [id] = { b = 1, d = 1 } } end")(iid)
    for i in range(200):
        Q.Show("xx")
        ex = Q.Current()
        if s(ex.kind) == kind and s(ex.it.id) == iid: break
    quiz_shot(name)
    if ex.reveal:
        G.MOCK.Button(G.SirrPopQuiz, "Check").Click(G.MOCK.Button(G.SirrPopQuiz, "Check"))
        quiz_shot(name + "_checked")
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
