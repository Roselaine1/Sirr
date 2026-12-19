-- Sirr's offline tests: the core with its fake language (tests/fake_lang.lua), and the core alone.
-- Language modules test themselves in their own repositories (Sirr: Arabic's tests/tests.lua).
-- One line per check.
local ns = ...
local M = MOCK
local failed = false
local function ok(cond, what)
    print((cond and "ok  " or "FAILED  ") .. what)
    if not cond then failed = true end
end
local function Texts() return table.concat(M.Texts(SirrBook), "\n") end
local function ClearErrors() for i = #M.errors, 1, -1 do M.errors[i] = nil end end

ok(#ns.Langs == 0, "the core registers no language of its own")
ok(TOC_VERSIONS[1] == Sirr.version and TOC_VERSIONS[2] == Sirr.version,
    ("both tocs say the core's version (%s, %s; Sirr.version %s)"):format(TOC_VERSIONS[1], TOC_VERSIONS[2], Sirr.version))

-- === the core: languages, migration, safe handlers ============================================
local function CopyDef(t, seen)
    if type(t) ~= "table" then return t end
    seen = seen or {}
    if seen[t] then return seen[t] end
    local c = {}
    seen[t] = c
    for k, v in pairs(t) do c[CopyDef(k, seen)] = CopyDef(v, seen) end
    return c
end
ok(Sirr and Sirr.RegisterLanguage, "the core offers RegisterLanguage")
local okReg = Sirr.RegisterLanguage(FAKE)               -- from fake_lang.lua
local XX = ns.LANG.xx
ok(okReg and XX and XX.items["W:hola"], "a valid language registers and is indexed")
ok(XX.lesson.x2.i == 2 and XX.items["W:no"].lesson == "x2" and #XX.words == 9
    and XX.items["W:hola"].speak and not XX.items["W:agua"].speak, "its lessons and items are numbered and linked")
local bad = CopyDef(FAKE); bad.id = "yb"; bad.lessons[1].items[1].m = nil
local okBad, why = Sirr.RegisterLanguage(bad)
ok(not okBad and why:find("meaning") and ns.Failed[1].id == "yb" and ns.Failed[1].name == "Fake A" and not ns.LANG.yb,
    "validation: a broken lesson rejects only that module (" .. tostring(why) .. ")")
local dup = CopyDef(FAKE); dup.id = "zz"; dup.lessons[2].id = dup.lessons[1].id
ok(not Sirr.RegisterLanguage(dup), "validation: duplicate lesson ids")
ok(not Sirr.RegisterLanguage(FAKE), "the same id twice is refused")
ok(not Sirr.RegisterLanguage({ id = "Bad Id", name = "x", units = {}, lessons = {} }) and not Sirr.RegisterLanguage("nope"), "validation: a bad id or no definition at all")
local badHook = CopyDef(FAKE); badHook.id = "hh"; badHook.kinds = { odd = { applies = true } }
local badTab = CopyDef(FAKE); badTab.id = "tt"; badTab.tabs = { { key = "settings", label = "Mine", fill = function() end } }
local okH, whyH = Sirr.RegisterLanguage(badHook)
local okT, whyT = Sirr.RegisterLanguage(badTab)
ok(not okH and not okT and whyT:find("settings", 1, true), "validation: hooks and tabs are checked (" .. tostring(whyH) .. "; " .. tostring(whyT) .. ")")
local clash = CopyDef(FAKE); clash.id = "kc"; clash.kinds = { mean = { applies = function() return true end, make = function() end } }
local okC, whyC = Sirr.RegisterLanguage(clash)
ok(not okC and whyC:find("mean", 1, true) and not ns.LANG.kc, "validation: a module kind can't take a core kind's name (" .. tostring(whyC) .. ")")
ok(ns.Langs[1] == XX and #ns.Langs == 1, "the languages are kept in registration order")
ok(Sirr.UI == ns.UI and Sirr.Book == ns.Book and Sirr.P == ns.P and Sirr.Speech == ns.Speech, "modules reach the core through Sirr (UI, Book, P, Speech)")
-- migration
SirrDB = { xp = 140, done = { s1 = true }, srs = { ["L:ب"] = { b = 2, d = 5 } }, known = { ["ب"] = 3 }, streak = { d = 9, n = 4 }, traced = 2, set = { volume = 55 }, mine = "keep" }
M.Fire("ADDON_LOADED", "Sirr")
ok(SirrDB.lang.ar.xp == 140 and SirrDB.lang.ar.srs["L:ب"].b == 2 and SirrDB.lang.ar.streak.n == 4 and SirrDB.xp == nil and SirrDB.set.volume == 55 and SirrDB.v == 2, "migration: the old save moves under Arabic, settings stay")
ok(SirrDB.lang.ar.done.s1 and SirrDB.lang.ar.known["ب"] == 3 and SirrDB.lang.ar.traced == 2 and SirrDB.mine == "keep" and SirrDB.set.rate == -3, "migration: nothing lost, unknown data kept, missing settings filled")
M.Fire("ADDON_LOADED", "Sirr")
ok(SirrDB.lang.ar.xp == 140, "migration runs once")
SirrDB = { xp = 5, lang = { ar = { xp = 99 } } }
M.Fire("ADDON_LOADED", "Sirr")
ok(SirrDB.lang.ar.xp == 99 and SirrDB.xp == 5 and SirrDB.v == 2, "migration: a save without a version that already has Arabic keeps both, nothing overwritten")
SirrDB = { xp = 140, srs = {} }
M.Fire("ADDON_LOADED", "Sirr")
ok(ns.Lang() == XX and ns.P() == SirrDB.lang.xx and ns.P().xp == 0 and ns.P("ar").xp == 140 and ns.NextLesson().id == "x1", "the current language's progress is its own")
ns.AddXP(30)
ok(ns.P("xx").xp == 30 and ns.P("ar").xp == 140, "progress is kept per language")
SirrDB = { v = 2, set = { lang = "xx" }, lang = { xx = { xp = "lots", srs = 3 } } }
M.Fire("ADDON_LOADED", "Sirr")
ok(ns.P().xp == 0 and type(ns.P().srs) == "table" and ns.P().streak.n == 0, "loading fixes progress of the wrong type")
SirrDB = { v = 2, lang = { xx = { srs = { junk = 3, ["W:hola"] = { b = "x" }, ["W:adios"] = { b = 2, d = 7 } } } } }
M.Fire("ADDON_LOADED", "Sirr")
local srs = SirrDB.lang.xx.srs
ok(srs.junk == nil and srs["W:hola"].b == 0 and type(srs["W:hola"].d) == "number" and srs["W:adios"].b == 2 and srs["W:adios"].d == 7,
    "loading drops cards that aren't cards and repairs broken ones")
srs["W:si"] = "junk"; srs["W:adios"].b = "x"
ns.AddToDeck(XX.lesson.x2)
ns.Reviewed("W:adios", true)
ok(type(srs["W:si"]) == "table" and srs["W:si"].b == 0 and srs["W:adios"].b == 1, "adding to the deck and reviewing mend broken cards")
-- a card keeps when it was last answered (t), for ordering the least known by age
M.now = M.now + 100
ns.Reviewed("W:adios", false)
local tA = srs["W:adios"].t
srs["W:hola"] = nil; ns.AddItem("W:hola")
srs["W:si"] = nil; ns.AddToDeck(XX.lesson.x2)
ok(tA == M.now and srs["W:hola"].t == M.now and srs["W:si"].t == M.now, "reviewing, adding a card and a contract's cards note when they were answered (t)")
SirrDB = { v = 2, lang = { xx = { srs = { ["W:hola"] = { b = 1, d = 7, t = 1765000123 }, ["W:si"] = { b = 1, d = 7, t = "x" }, ["W:no"] = { b = 1, d = 7 } } } } }
M.Fire("ADDON_LOADED", "Sirr")
srs = SirrDB.lang.xx.srs
ok(srs["W:hola"].t == 1765000123 and srs["W:si"].t == nil and srs["W:no"].t == nil and srs["W:no"].b == 1,
    "loading keeps a card's numeric t, drops a broken one, and leaves cards without it alone")
SirrDB = { v = 2, lang = { xx = { resume = { x2 = { ids = { "W:si" }, kinds = { "mean" }, at = 0 }, x3 = { ids = { "W:agua" }, kinds = { "mean" }, at = -4.5 } } } } }
M.Fire("ADDON_LOADED", "Sirr")
ok(SirrDB.lang.xx.resume.x2.at == 1 and SirrDB.lang.xx.resume.x3.at == 1, "a saved bookmark before the first question is clamped to question 1")
local p = ns.P()
p.streak = nil
ok(ns.P() == p and ns.P().streak == nil, "defaults are filled once per language, not on every call")
-- safe handlers
local calls = 0
local f = ns.Safe(function() calls = calls + 1; error("boom") end)
f(); f()
ok(calls == 2 and #M.errors == 1, "a failing handler reports once and keeps running")
ok(ns.Safe(function(a, b) return a + b, "x" end)(2, 3) == 5, "a safe handler passes its results through")
local bclicks = 0
local broken = ns.UI.Button(UIParent, "Broken", 100, 30, function() bclicks = bclicks + 1; error("button boom") end)
broken:Click(); broken:Click()
ns.On("SIRR_TEST_EVENT", function() error("event boom") end)
M.Fire("SIRR_TEST_EVENT"); M.Fire("SIRR_TEST_EVENT")
ok(bclicks == 2 and #M.errors == 3, "buttons and events are safe handlers too (" .. #M.errors .. " errors reported)")
broken:Hide()
ClearErrors()

-- === the core with one plain language ========================================================
SirrDB = nil
M.Fire("ADDON_LOADED", "Sirr")
ok(type(SirrDB) == "table" and ns.P().xp == 0 and SirrDB.v == 2 and SirrDB.set.volume == 80, "saved progress starts empty, with default settings")
ok(SirrMinimapButton and SirrMinimapButton:IsShown(), "the minimap button is there")
ok(ns.Lang().id == "xx", "the only language is current")
local kinds = table.concat(ns.Practice.Kinds(ns.LANG.xx.items["W:hola"]), ",")
ok(not kinds:find("sound") and kinds:find("say"), "core kinds only for a language without extra kinds (" .. kinds .. ")")
ok(ns.Key("Si, gracias.") == ns.Key("si gracias"), "answers compare without case, punctuation or spaces by default")
ok(ns.TargetFont() == ns.TextFont() and ns.TextFont():find("SirrText.ttf", 1, true), "a language without a font writes in Sirr Text")
-- a module whose font file is missing: its text falls back to Sirr's own font, never to no font
local lost = CopyDef(FAKE); lost.id = "xf"; lost.font = "Interface\\AddOns\\Sirr_Missing\\Fonts\\Nope.ttf"
ok(Sirr.RegisterLanguage(lost), "a language with a missing font file still registers")
SirrDB.set.lang = "xf"
local bare = UIParent:CreateFontString(nil, "OVERLAY")
ns.UI.Target(bare, 20)
local tt = ns.UI.TText(UIParent, 18)
ok(ns.TargetFont() == lost.font and bare.__font == ns.TextFont() and tt.__font == ns.TextFont() and bare.__fontSize == 20,
    "a module font that won't load falls back to Sirr's text font (" .. tostring(bare.__font) .. ")")
ok(not UIParent:CreateFontString(nil, "OVERLAY"):SetFont(lost.font, 12, "") and UIParent:CreateFontString(nil, "OVERLAY"):SetFont(ns.TextFont(), 12, ""),
    "the fake game refuses a font file that isn't on disk")
SirrDB.set.lang = nil
table.remove(ns.Langs); ns.LANG.xf = nil
SirrMinimapButton:Click("LeftButton")
ok(SirrBook and SirrBook:IsShown() and ns.Book.Current() == "home", "the minimap button opens the book at Home")
ns.Book.Show("contracts")
ok(Texts():find("Contract 1 of 3", 1, true) and Texts():find("Hello and goodbye", 1, true), "the next contract is the fake one's first")
ok(Texts():find("the Fake A module couldn't load (lesson x1, item 1: no meaning)", 1, true), "a refused module is named on the contracts page, with its reason")
ok(M.fontsSet[ns.TextFont()], "the book writes with Sirr's own text font")
ns.Book.Show("lesson", "x1")
ok(M.Button(SirrBook, "Start the test") and not M.Button(SirrBook, "Trace it"), "a plain language's lesson page has no letter cards")
ok(not ns.Book.HasPage("letters") and not ns.Book.HasPage("trace") and ns.Book.HasPage("review"), "no Letters/Trace tabs without Arabic")
ok(not M.Button(SirrBook, "Letters") and M.Button(SirrBook, "Dictionary"), "the tab row shows only the core's tabs")
M.Button(SirrBook, "Start the test"):Click()
local n = 0
while ns.Practice.Current() and n < 30 do
    local ex = ns.Practice.Current()
    if ex.self then
        if ex.reveal then ns.Practice.Reveal() end
        ns.Practice.Grade(true)
    elseif ex.build then
        for want = 1, #ex.build.answer do
            for i, slot in ipairs(ex.build.tiles) do if slot == want then ns.Practice.Tile(i) end end
        end
        ns.Practice.Check()
    else
        for i, o in ipairs(ex.opts) do if o.right then ns.Practice.Choose(i) end end
    end
    ns.Practice.Next()
    n = n + 1
end
ok(n > 0 and ns.P().done.x1 and ns.P().srs["W:hola"] and ns.P().xp == 25, "a fake contract's test runs through: fulfilled, +25 XP, into the deck (" .. n .. " questions)")
local wrong = ns.Practice.Make(XX.items["W:hola"], "mean")
ns.Practice.Start(SirrBook, { wrong }, { onDone = function() end })
for i, o in ipairs(wrong.opts) do if not o.right then ns.Practice.Choose(i) break end end
ok(Texts():find("Answer: hola", 1, true), "a wrong answer shows the core's answer line")
ns.Practice.Hide()
-- a long answer line: the card grows to hold it (never cut short) and stays on the page; the next
-- card is its own size again
local hola = XX.items["W:hola"]
local keptM = hola.m
hola.m = string.rep("a very long meaning ", 30)
local longEx = ns.Practice.Make(hola, "mean")
-- (the next card a say card: a meaning question would offer the long meaning as a wrong answer,
-- and the card would rightly grow for it too)
ns.Practice.Start(SirrBook, { longEx, ns.Practice.Make(XX.items["W:adios"], "say") }, { onDone = function() end, noRetry = true })
for i, o in ipairs(longEx.opts) do if not o.right then ns.Practice.Choose(i) break end end
local pcard = ns.Practice.Frame()
ok(pcard:GetHeight() > 540 and pcard:GetHeight() * pcard:GetScale() <= 552.5,
    ("a long answer line grows the card, which stays on the page (%d high at %.2f)"):format(pcard:GetHeight(), pcard:GetScale()))
ns.Practice.Next()
ok(pcard:GetHeight() == 540 and pcard:GetScale() == 1, "the next card is its own size again")
hola.m = keptM
ns.Practice.Hide()
-- === notes (small print) and the twin line's label ===========================================
local function StartOne(ex) ns.Practice.Start(SirrBook, { ex }, { onDone = function() end }) end
local function ShownSub() return Texts() end
ns.Book.Show("lesson", "x1")
ok(Texts():find("A man says: cansado", 1, true), "a phrase card shows its note in small print")
ok(not Texts():find("Written:", 1, true), "no 'Written:' line for an item without a twin")
local exT = ns.Practice.Make(XX.items["W:cansada"], "say"); StartOne(exT); ns.Practice.Reveal()
ok(ShownSub():find("A man says: cansado", 1, true), "the note shows after Check too")
ns.Practice.Hide()
local exW = ns.Practice.Make(XX.items["W:cansada"], "mean"); StartOne(exW)
for i, o in ipairs(exW.opts) do if not o.right then ns.Practice.Choose(i) break end end
ok(ShownSub():find("A man says: cansado", 1, true) and ShownSub():find("Answer: cansada", 1, true), "a wrong answer adds the note on its own line")
ns.Practice.Hide()
ok(XX.text.twin == "Written:" and XX.text.twinAsk:find("formal, written", 1, true), "the core defaults for the twin label and question")
local twinDef = CopyDef(FAKE); twinDef.id = "tw"; twinDef.text = { twin = "Escrito:", twinAsk = "Cual es la forma escrita?" }
twinDef.lessons[1].items[1].f = "FORMAL"; twinDef.lessons[1].items[1].fa = "FORMAL"
ok(Sirr.RegisterLanguage(twinDef) and ns.LANG.tw.text.twin == "Escrito:", "a language sets its own twin label")
ns.SetLang("tw")
ns.Book.Show("lesson", "x1")
ok(Texts():find("Escrito:  FORMAL", 1, true) and not Texts():find("Written:", 1, true), "the phrase card uses the language's twin label")
ok(Texts():find("A note about this contract:", 1, true) and not Texts():find("Zahra", 1, true), "the lesson page's intro line is the core's neutral one by default")
local exR = ns.Practice.Make(ns.LANG.tw.items["W:hola"], "say"); StartOne(exR); ns.Practice.Reveal()
ok(ShownSub():find("Escrito: FORMAL", 1, true), "the reveal line uses the language's twin label")
ns.Practice.Hide()
ns.SetLang("xx")
local byDef = CopyDef(FAKE); byDef.id = "ib"; byDef.text = { introBy = "Ana's tip:" }
ok(Sirr.RegisterLanguage(byDef) and ns.LANG.ib.text.introBy == "Ana's tip:", "a language sets its own intro line")
ns.SetLang("ib"); ns.Book.Show("lesson", "x1")
ok(Texts():find("Ana's tip:", 1, true) and not Texts():find("A note about this contract:", 1, true), "the lesson page uses the language's intro line")
ns.SetLang("xx")
-- who the contracts are from: nobody by default, the language's own line when it has one
ns.Book.Show("contracts")
ok(Texts():find("Contract %d of 3") and not Texts():find("Contract %d of 3  ·") and not Texts():find("Zahra", 1, true),
    "the contracts page names no one by default")
local fromDef = CopyDef(FAKE); fromDef.id = "fr"; fromDef.text = { from = "from Ana, your friend" }
ok(Sirr.RegisterLanguage(fromDef) and ns.LANG.fr.text.from == "from Ana, your friend", "a language says who its contracts are from")
ns.SetLang("fr"); ns.Book.Show("contracts")
ok(Texts():find("Contract %d of 3  ·  from Ana, your friend"), "the contracts page uses the language's line")
ns.SetLang("xx")
local badFrom = CopyDef(FAKE); badFrom.id = "fs"; badFrom.text = { from = 5 }
ok(not Sirr.RegisterLanguage(badFrom), "text.from must be text")
local badBy = CopyDef(FAKE); badBy.id = "ic"; badBy.text = { introBy = 5 }
ok(not Sirr.RegisterLanguage(badBy), "text.introBy must be text")
local badNote = CopyDef(FAKE); badNote.id = "nn"; badNote.lessons[1].items[1].note = 5
ok(not Sirr.RegisterLanguage(badNote), "a note must be text")
local badTwin = CopyDef(FAKE); badTwin.id = "nt"; badTwin.text = { twin = 5 }
ok(not Sirr.RegisterLanguage(badTwin), "text.twin must be text")
badTwin = CopyDef(FAKE); badTwin.id = "nu"; badTwin.text = { twinAsk = {} }
ok(not Sirr.RegisterLanguage(badTwin), "text.twinAsk must be text")
ns.Book.Show("lesson", "x2")
ok(M.Button(SirrBook, "Role-play: you answer Ana"), "a plain language's conversation can be role-played")
for _, key in ipairs({ "contracts", "review", "dictionary", "settings" }) do ns.Book.Show(key) end
ok(#M.errors == 0, "every core page opens with a plain language " .. table.concat(M.errors, " | "))

-- switching language re-shows the page, and module tabs follow the language
local second = CopyDef(FAKE)
second.id, second.name = "xy", "Fake C"
second.lessons[1].t = "Other hello"
second.tabs = { { key = "extra", label = "Extra", order = 35, fill = function(page)
    if page.holder then page.holder:Hide() end
    page.holder = CreateFrame("Frame", nil, page)
    ns.UI.Text(page.holder, 20):SetText("The extra tab")
end } }
ok(Sirr.RegisterLanguage(second), "a second language registers")
ns.Book.Show("contracts")
ns.SetLang("xy")
ok(ns.Book.Current() == "contracts" and SirrBook:IsShown() and Texts():find("Other hello", 1, true), "switching language re-shows the page for the new language")
ok(ns.Book.HasPage("extra") and M.Button(SirrBook, "Extra"), "a language's own tab shows while it's current")
ns.Book.Show("extra")
ok(Texts():find("The extra tab", 1, true), "and its page opens")
ns.Book.Show("lesson", "x1")
ns.SetLang("xx")
ok(not ns.Book.HasPage("extra") and not M.Button(SirrBook, "Extra") and ns.Book.Current() == "contracts" and Texts():find("Hello and goodbye", 1, true),
    "switching back hides it; a lesson page goes back to the other language's contracts")
ns.Book.Show("extra")
ok(ns.Book.Current() ~= "extra", "another language's tab can't be opened")
table.remove(ns.Langs); ns.LANG.xy = nil

-- === Home, the language switch, quick rounds, readiness, resume, combat =======================
-- helpers: the current language's progress, seeded and marked by hand
local function ResetCore() SirrDB.lang[ns.Lang().id] = nil end
local function AllIds()
    local out = {}
    for _, L in ipairs(ns.Lang().lessons) do for _, it in ipairs(L.items) do out[#out + 1] = it.id end end
    return out
end
-- A fresh deck: o.due cards due (the first items, the third one oldest), o.known cards well known
-- (box 4) and o.unsure ones (box 1), neither due. No contract done.
local function SeedDeck(o)
    local p, ids, today, at = ns.P(), AllIds(), ns.Today(), 0
    p.srs, p.done = {}, {}
    for i = 1, o.due or 0 do at = at + 1; p.srs[ids[at]] = { b = 1, d = today - (i == 3 and 9 or i) } end
    for _ = 1, o.known or 0 do at = at + 1; p.srs[ids[at]] = { b = 4, d = today + 5 } end
    for _ = 1, o.unsure or 0 do at = at + 1; p.srs[ids[at]] = { b = 1, d = today + 5 } end
    return ids
end
local function MarkDone(o)
    local p, lessons = ns.P(), ns.Lang().lessons
    p.done = {}
    for i = 1, #lessons - o.all_but do p.done[lessons[i].id] = true end
end
-- New items of the next contract not in the deck yet.
local function NewLeft()
    local n, nextL = 0, ns.NextLesson()
    for _, it in ipairs(nextL and nextL.items or {}) do if not ns.P().srs[it.id] then n = n + 1 end end
    return n
end
local function AnswerRight(n)
    for _ = 1, n or 1 do
        local ex = ns.Practice.Current()
        if not ex then return end
        if ex.self then
            if ex.reveal then ns.Practice.Reveal() end
            ns.Practice.Grade(true)
        elseif ex.build then
            for want = 1, #ex.build.answer do
                for i, slot in ipairs(ex.build.tiles) do if slot == want then ns.Practice.Tile(i) end end
            end
            ns.Practice.Check()
        else
            for i, o in ipairs(ex.opts) do if o.right then ns.Practice.Choose(i) end end
        end
        ns.Practice.Next()
    end
end
local function StartContractTest(id)
    ns.Book.Show("lesson", id)
    M.Button(SirrBook, "Start the test"):Click()
end

-- the practice kinds and the refusal list agree
local made = {}
for name in pairs(ns.Practice.KINDS) do made[#made + 1] = name end
local listed = {}
for name in pairs(ns.CORE_KINDS) do listed[#listed + 1] = name end
table.sort(made); table.sort(listed)
ok(table.concat(made, ",") == table.concat(listed, ","), "ns.CORE_KINDS is exactly the kinds Practice makes (" .. table.concat(made, ",") .. ")")

ok(Sirr.RegisterLanguage(FAKE_B), "a second fake language (Fake B) registers")
ns.SetLang("xx")
ns.Book.Show("home")
ok(ns.Book.Current() == "home" and Texts():find("Quick round", 1, true) and Texts():find("Ready for the next set?", 1, true), "the book opens on Home: quick round and readiness")
ok(M.Button(SirrBook, "Fake A") and M.Button(SirrBook, "Fake B"), "the header switch lists every language")
M.Button(SirrBook, "Fake B"):Click()
ok(ns.Lang().id == "yy" and SirrDB.set.lang == "yy", "switching language is remembered")
ok(ns.Book.Current() == "home" and Texts():find("Fake B lesson 1", 1, true), "switching re-shows Home for the new language")
local q = ns.QuickRound()
ok(#q == 8 or #q == ns.DeckSize() + NewLeft(), "a quick round is 8 cards when there are enough (" .. #q .. ")")
ok(Texts():find("8 cards · about 2 minutes", 1, true) and Texts():find('8 new phrases from "Fake B lesson 1"', 1, true), "Home says how big the round is and what's in it")
-- due first
local ids = SeedDeck({ due = 3 })
q = ns.QuickRound()
ok(ns.P().srs[q[1]] and ns.P().srs[q[3]] and not ns.P().srs[q[4]], "due cards come first, then new ones")
ok(q[1] == ids[3] and #q == 8 and q[4] == ids[4] and q[8] == ids[8], "the oldest due card first; new ones in lesson order")
ns.Book.Show("home")
ok(Texts():find('3 due reviews and 5 new phrases from "Fake B lesson 1"', 1, true), "Home names the reviews and the new phrases")
-- a whole quick round from Home: due cards are reviewed, new ones join the deck when answered
local xp = ns.P().xp
M.Button(SirrBook, "Go"):Click()
local first = ns.Practice.Current()
ok(first and first.it.id == ids[3], "Go starts the round with the oldest due card")
AnswerRight(4)
ok(ns.P().srs[ids[3]].b == 2 and ns.P().srs[ids[4]] and not ns.P().srs[ids[5]], "each answer counts as it's given (a new one joins the deck when answered)")
local newEx = ns.Practice.Current()
ok(newEx and newEx.kind == "say" and newEx.reveal and newEx.ask:find("New", 1, true), "a new item is taught as say-it-aloud: Check shows it")
AnswerRight(10)
ok(not ns.Practice.Current() and ns.DeckSize() == 8 and #ns.Due() == 0 and ns.P().xp == xp + 32, "the round ends: 8 in the deck, nothing due, +4 XP a right answer")
ok(Texts():find("Quick round done", 1, true) and M.Button(SirrBook, "Another round"), "an end card, with another round")
ns.Book.Show("home")
q = ns.QuickRound()
ok(M.Button(SirrBook, "Go"):IsEnabled() and #q == 8 and Texts():find("8 cards you know least", 1, true),
    "with nothing due and nothing new, Go practises the cards you know least")
ok(ns.P().srs[q[1]].b == 0 and ns.P().srs[q[8]].b == 2, "the least known come first (lowest box)")
M.Button(SirrBook, "Speaking drill"):Click()
local drill = ns.Practice.Current()
ok(drill and (drill.kind == "say" or drill.kind == "shadow") and ns.Book.Current() == "review", "Speaking drill opens the drill")
ns.Practice.Hide()
-- one rule for "spoken" (Home's button and the Review drill): a deck of reading words only has none
local kept = ns.P().srs
ns.P().srs = { ["B:9"] = { b = 0, d = ns.Today() + 1 }, ["B:10"] = { b = 0, d = ns.Today() + 1 } }
ns.Book.Show("home")
local homeDrill = M.Button(SirrBook, "Speaking drill"):IsEnabled()
ns.Book.Show("review")
ok(#ns.Spoken() == 0 and not homeDrill and not M.Button(SirrBook, "Speaking drill (10)"):IsEnabled(), "no spoken phrases: both drill buttons wait")
ns.P().srs["B:1"] = { b = 0, d = ns.Today() + 1 }
ns.Book.Show("home")
homeDrill = M.Button(SirrBook, "Speaking drill"):IsEnabled()
ns.Book.Show("review")
ok(#ns.Spoken() == 1 and ns.Spoken()[1] == "B:1" and homeDrill and M.Button(SirrBook, "Speaking drill (10)"):IsEnabled(), "one spoken phrase: both are ready")
ns.P().srs = kept
-- readiness
SeedDeck({ known = 30, unsure = 10 }); MarkDone({ all_but = 3 })
local r = ns.Ready()
ok(r.ready and math.abs(r.known - 0.75) < 0.001 and r.left == 3 and r.deck == 40, "ready at 75% known and 3 contracts left")
ns.Book.Show("home")
ok(Texts():find("Ready for the next set: ask Claude for the next lessons.", 1, true), "Home says so")
MarkDone({ all_but = 4 })
ok(not ns.Ready().ready, "not ready with 4 contracts left")
ns.Book.Show("home")
ok(Texts():find("Not yet: 75% of your deck is well known (goal 75%), 4 contracts left.", 1, true), "Home says why not yet")
SeedDeck({ known = 29, unsure = 11 }); MarkDone({ all_but = 3 })
ns.Book.Show("home")
ok(not ns.Ready().ready and Texts():find("Not yet: 72% of your deck", 1, true), "the percentage is rounded down (72.5% shows 72%), so it never says 75% when not ready")
local rx = ns.Ready("xx")
ok(rx.left == 2 and rx.deck == 4 and not rx.ready, "readiness by language id (Fake A: " .. rx.left .. " left, " .. rx.deck .. " cards)")
SeedDeck({}); ResetCore()
ok(not ns.Ready().ready and ns.Ready().deck == 0 and ns.Ready().left == 6, "an empty deck is never ready")
-- resume
StartContractTest("x2"); AnswerRight(2); ns.Book.Show("home")
local saved = ns.P().resume.x2
ok(saved and saved.at == 3 and #saved.ids >= 3 and #saved.ids == #saved.kinds, "a half-done contract is kept (question " .. tostring(saved and saved.at) .. ")")
ok(Texts():find("half done", 1, true), "Home marks it half done")
ns.Book.Show("lesson", "x2"); M.Button(SirrBook, "Continue the test"):Click()
ok(ns.Practice.Progress() == 3, "a half-done contract continues where it stopped")
ok(ns.Practice.Current().kind == saved.kinds[3] and ns.Practice.Current().it.id == saved.ids[3], "with the same question kinds")
AnswerRight(30)
ok(ns.P().done.x2 and ns.P().resume.x2 == nil and Texts():find("12 / 12", 1, true), "finishing it clears the bookmark, and the score counts both halves")
-- combat
ns.Book.Show("home"); M.Fire("PLAYER_REGEN_DISABLED")
ok(not SirrBook:IsShown(), "the book hides in combat")
M.Fire("PLAYER_REGEN_ENABLED")
ok(not SirrBook:IsShown(), "and doesn't reopen by itself after")
StartContractTest("x3"); AnswerRight(1)
M.Fire("PLAYER_REGEN_DISABLED")
SirrMinimapButton:Click("LeftButton")
ok(ns.Book.Current() == "lesson" and M.Button(SirrBook, "Continue the test"), "reopened after combat, the contract offers to continue")
-- the voice is picked per language
M.voices = { { voiceID = 1, name = "Microsoft Zira - English" }, { voiceID = 2, name = "Microsoft David - English" } }
SirrDB.set.voices.xx = "Microsoft David - English"
ok(ns.Speech.Voice().voiceID == 1, "a language without a pick uses its own voice hints (Fake B: Zira)")
M.voices = { { voiceID = 1, name = "Microsoft David - English" }, { voiceID = 2, name = "Microsoft Zira - English" } }
local hints = ns.LANG.yy.voice
ns.LANG.yy.voice = { "Zira", "English" }
ok(ns.Speech.Voice().voiceID == 2, "the language's voice hints are tried in order: the first hint that matches wins, wherever it is in the list")
ns.LANG.yy.voice = { "Nobody", "English" }
ok(ns.Speech.Voice().voiceID == 1, "a hint that matches nothing passes to the next")
ns.LANG.yy.voice = hints
M.voices = { { voiceID = 1, name = "Microsoft Zira - English" }, { voiceID = 2, name = "Microsoft David - English" } }
ns.Speech.NextVoice()
ok(SirrDB.set.voices.yy == "Microsoft Zira - English" and SirrDB.set.voices.xx == "Microsoft David - English", "picking a voice keeps it for this language only")
ns.SetLang("xx")
ok(ns.Speech.Voice().voiceID == 2, "each language speaks with its own pick")
M.voices = {}
SirrDB = { v = 2, set = { voice = "Microsoft Naayf - Arabic" }, lang = {} }
M.Fire("ADDON_LOADED", "Sirr")
ok(SirrDB.set.voices.ar == "Microsoft Naayf - Arabic" and SirrDB.set.voice == nil, "the old single voice pick moves to Arabic")
SirrDB = { v = 2, set = { voice = "Old", voices = { ar = "Kept" } }, lang = {} }
M.Fire("ADDON_LOADED", "Sirr")
ok(SirrDB.set.voices.ar == "Kept" and SirrDB.set.voice == nil, "an Arabic pick already there stays")
SirrBook:Hide()
table.remove(ns.Langs); ns.LANG.yy = nil
ok(#M.errors == 0, "Home, quick rounds and the switch: no errors " .. table.concat(M.errors, " | "))

-- === pop quizzes ===============================================================================
ok(Sirr.RegisterLanguage(FAKE_B), "Fake B registers again, for quizzes in two languages")
SirrDB = nil
M.Fire("ADDON_LOADED", "Sirr")
M.Fire("ADDON_LOADED", "Sirr")
local Q = ns.Quiz
local qs = SirrDB.set.quiz
ok(Q and qs.mode == "sometimes" and qs.lang == "both" and qs.volume == 0 and qs.pausedUntil == 0 and qs.point == nil,
    "pop-quiz settings: sometimes, both languages, silent, not paused")
ok(#M.tickers == 1 and M.tickers[1].secs == 5, "one ticker, every 5 seconds, however often the addon loads")
SirrDB = { v = 2, set = { quiz = { mode = "loud", lang = 3, volume = 9, pausedUntil = "x", point = { "a" }, spot = "b" } } }
M.Fire("ADDON_LOADED", "Sirr")
qs = SirrDB.set.quiz
ok(qs.mode == "sometimes" and qs.lang == "both" and qs.volume == 3 and qs.pausedUntil == 0 and qs.point == nil and qs.spot == nil, "broken quiz settings are mended")
qs.volume = 0
-- the shared card picker: due first, then the least known (lowest box, oldest answered first)
local T = ns.Today()
ns.P("yy").srs = { ["B:1"] = { b = 2, d = T + 5 }, ["B:2"] = { b = 0, d = T + 1 }, ["B:3"] = { b = 1, d = T + 3 },
    ["B:4"] = { b = 1, d = T + 1 }, ["B:5"] = { b = 1, d = T - 2 } }
local picked, how = ns.PickCards(3, false, "yy")
ok(picked[1] == "B:5" and picked[2] == "B:2" and picked[3] == "B:4" and how["B:5"] == "due" and how["B:2"] == "weak",
    "cards: due first, then the lowest box, then the one answered longest ago (" .. table.concat(picked, ",") .. ")")
ok(#ns.PickCards(20, true, "yy") == 8 and #ns.PickCards(20, false, "yy") == 5, "a quick round takes the next contract's new items too; a quiz doesn't")

-- helpers: the player's situation
local function HideAll()
    for _, f in ipairs({ SirrBook, LFGDungeonReadyPopup, ReadyCheckFrame, CinematicFrame, MovieFrame, TidesAloftFrame, StarsAloftFrame, SirrPopQuiz,
        LFGListInviteDialog, PVPReadyDialog, LFDRoleCheckPopup, AuctionHouseFrame, MailFrame, BankFrame, MerchantFrame, TradeFrame, ForeverArcadeFrame }) do
        if f then f:Hide() end
    end
end
local function SetIdleOnTaxi()
    M.cond = { taxi = true }
    HideAll()
    qs.mode, qs.pausedUntil = "sometimes", 0
    M.now = M.now + 21 * 60      -- past the last quiz's 20 minutes
end
local function SetCondition(case, v)
    if case == "book" then
        if v then ns.Book.Open() else SirrBook:Hide() end
    elseif case == "cinematic" then CinematicFrame:SetShown(v)
    elseif case == "movie" then MovieFrame:SetShown(v)
    elseif case == "ready check" then ReadyCheckFrame:SetShown(v)
    elseif case == "dungeon ready" then LFGDungeonReadyPopup:SetShown(v)
    elseif case == "flight game" or case == "stars game" then
        local name = case == "flight game" and "TidesAloftFrame" or "StarsAloftFrame"
        if not _G[name] then CreateFrame("Frame", name, UIParent) end
        _G[name]:SetShown(v)
    else
        M.cond[case] = v
    end
end
local function SetResting(v)
    M.cond.taxi, M.cond.resting = false, v
    M.pos = { M.pos[1] + 5, M.pos[2] }   -- walked into town
end
local function StandStill(secs)
    Q.Tick()
    M.now = M.now + secs
end
local function ShowQuiz(id)
    if SirrPopQuiz then SirrPopQuiz:Hide() end
    return Q.Show(id)
end
local function QuizTexts() return table.concat(M.Texts(SirrPopQuiz), "\n") end
-- answers the quiz's current card (right or wrong) with its buttons, then Next
local function QuizAnswer(right)
    local ex = Q.Current()
    if not ex then return end
    if ex.self then
        if ex.reveal then M.Button(SirrPopQuiz, "Check"):Click() end
        Q.Frame()[right and "yes" or "no"]:Click()
    else
        for i, o in ipairs(ex.opts) do
            if (o.right and right) or (not o.right and not right) then Q.Frame().opts[i]:Click() break end
        end
    end
    Q.Frame().next:Click()      -- "Next", or "Done" on the last card
end

-- decks in both languages
T = ns.Today()
ns.P("xx").srs = { ["W:hola"] = { b = 1, d = T - 5 }, ["W:adios"] = { b = 3, d = T + 9 }, ["W:gracias"] = { b = 2, d = T + 9 },
    ["W:si"] = { b = 2, d = T + 3 } }
ns.P("yy").srs = { ["B:1"] = { b = 1, d = T + 2 }, ["B:2"] = { b = 0, d = T + 1 }, ["B:9"] = { b = 1, d = T + 3 } }

-- never_cases: each condition alone blocks the quiz
for _, case in ipairs({ "combat", "instance", "casting", "invite", "book", "cinematic", "flight game" }) do
    SetIdleOnTaxi(); SetCondition(case, true)
    ok(ns.Quiz.Blocked() == case, "no pop quiz: " .. case)
    SetCondition(case, false)
end
local also = { channel = "casting", ["ready check"] = "invite", ["dungeon ready"] = "invite", movie = "cinematic", ["stars game"] = "flight game" }
for case, why in pairs(also) do
    SetIdleOnTaxi(); SetCondition(case, true)
    ok(ns.Quiz.Blocked() == why, "no pop quiz: " .. case .. " (" .. why .. ")")
    SetCondition(case, false)
end
SetIdleOnTaxi(); M.cond.taxi = false
ok(ns.Quiz.Blocked() == "not idle", "out in the world, not on a flight path or in town: no quiz")
SetIdleOnTaxi()
ok(ns.Quiz.Blocked() == nil, "on a flight path with nothing else going on, a quiz may show")
ns.Quiz.Tick()
ok(SirrPopQuiz:IsShown() and ns.Quiz.Count() == 3, "it shows three cards")
ok(SirrPopQuiz:GetWidth() == 340 and QuizTexts():find("1 of 3", 1, true) and M.Button(SirrPopQuiz, "Open the book"), "a small card: 340 wide, \"1 of 3\", Open the book")
ok(ns.Quiz.Blocked() == "too soon", "one quiz, then not again for a while")
ns.Quiz.Tick()
ok(SirrPopQuiz:IsShown() and ns.Quiz.Count() == 3, "the ticker leaves a quiz that's showing alone")
M.Button(SirrPopQuiz, "Not now"):Click()
ok(not SirrPopQuiz:IsShown() and ns.Quiz.Blocked() == "paused", "Not now pauses quizzes")
M.now = M.now + 30 * 60 + 1
ok(ns.Quiz.Blocked() == "too soon" or ns.Quiz.Blocked() == nil, "after 30 minutes the pause ends")
SetResting(true); StandStill(59)
ok(ns.Quiz.Blocked() == "not idle", "in town, not before a minute standing still")
StandStill(1)
ok(ns.Quiz.Blocked() == nil or ns.Quiz.Blocked() == "too soon", "in town after a minute: allowed")
M.pos = { M.pos[1] + 1, M.pos[2] }
ok(ns.Quiz.Blocked() == "not idle", "a step, and the minute starts again")
SirrDB.set.quiz.mode = "off"
ok(ns.Quiz.Blocked() == "off", "Off means off")
SirrDB.set.quiz.volume = 0; ShowQuiz()
ok(#M.sounds == 0, "silent by default")
SirrDB.set.quiz.volume = 2; ShowQuiz()
ok(M.sounds[#M.sounds]:find("pageturn_2"), "the slider picks the sound's loudness")
ok(M.soundChannels[#M.soundChannels] == "SFX" and M.FontExists(M.sounds[#M.sounds]), "on the sound effects channel, and the file is there (" .. M.sounds[#M.sounds] .. ")")
for v = 1, 3 do ok(M.FontExists(("Interface\\AddOns\\Sirr\\Sounds\\pageturn_%d.ogg"):format(v)), "pageturn_" .. v .. ".ogg is in Sounds") end
SirrDB.set.quiz.volume = 0

-- silent until pressed, and small: sized to what it shows
M.voices = { { voiceID = 3, name = "Microsoft Zira - English" } }
local function ShowKind(kind)
    for _ = 1, 200 do
        ShowQuiz("yy")
        if Q.Current() and Q.Current().kind == kind then return Q.Current() end
    end
end
-- a pop quiz card shows the note after Check, and under a wrong answer
do
    local found
    local keep = ns.P("xx").srs
    ns.P("xx").srs = {}
    ns.WithLang("xx", ns.AddItem, "W:cansada")
    for _ = 1, 400 do
        ShowQuiz("xx")
        local c = Q.Current()
        if c and c.it.id == "W:cansada" and c.reveal then found = c break end
    end
    if found then
        M.Button(SirrPopQuiz, "Check"):Click()
        ok(QuizTexts():find("A man says: cansado", 1, true), "a pop quiz shows the note after Check")
    else
        ok(false, "a pop quiz shows the note after Check (no card found)")
    end
    ns.P("xx").srs = keep
    ShowQuiz("yy")
end
local spoken = #M.spoken
local said = {}
for _, kind in ipairs({ "say", "mean", "rev" }) do
    local ex = ShowKind(kind)
    said[#said + 1] = kind .. "=" .. tostring(ex and #M.spoken - spoken)
    if not ex or #M.spoken ~= spoken then said.bad = true end
end
ok(not said.bad, "showing a quiz says nothing aloud, with a voice there (" .. table.concat(said, ", ") .. ")")
ShowKind("mean")
ok(M.Button(SirrPopQuiz, "Hear it") and #M.spoken == spoken, "the voice waits behind Hear it")
M.Button(SirrPopQuiz, "Hear it"):Click()
ok(#M.spoken == spoken + 1 and M.Button(SirrPopQuiz, "Play again"), "Hear it speaks, then reads Play again")
local function Fraction() return SirrPopQuiz:GetHeight() * SirrPopQuiz:GetScale() / UIParent:GetHeight() end
ShowKind("say")
local sayH, sayF = SirrPopQuiz:GetHeight(), Fraction()
ok(SirrPopQuiz:GetWidth() == 340 and sayH >= 150 and sayH <= 240 and sayF <= 1 / 3,
    ("a say-it-aloud card is small: 340 x %d, %.0f%% of a 1080p screen's height"):format(sayH, sayF * 100))
spoken = #M.spoken
M.Button(SirrPopQuiz, "Check"):Click()
ok(#M.spoken == spoken + 1 and SirrPopQuiz:GetHeight() > sayH and SirrPopQuiz:GetHeight() <= 320 and Fraction() <= 1 / 3,
    ("Check says it and the card grows to fit the answer (%d high)"):format(SirrPopQuiz:GetHeight()))
ShowKind("mean")
local choiceH = SirrPopQuiz:GetHeight()
ok(choiceH > sayH and choiceH <= 340 and Fraction() <= 1 / 3,
    ("a four-choice card adds its rows: 340 x %d, %.0f%% of the screen's height"):format(choiceH, Fraction() * 100))
SirrDB.set.scale = 0.6
ShowKind("mean")
ok(Fraction() < 0.25, "Window size makes the card smaller too")
SirrDB.set.scale = 1
SirrPopQuiz:Hide()
M.voices = {}

-- how often: Sometimes 20 minutes, Often 10
SetIdleOnTaxi(); ShowQuiz(); SirrPopQuiz:Hide()
M.now = M.now + 11 * 60
ok(ns.Quiz.Blocked() == "too soon", "Sometimes: not again within 20 minutes")
SirrDB.set.quiz.mode = "often"
ok(ns.Quiz.Blocked() == nil, "Often: again after 10")

-- which language: both take turns; one by name; a language with no cards is skipped
SetIdleOnTaxi()
ShowQuiz(); local first = Q.Lang()
ShowQuiz(); local second = Q.Lang()
ok(first ~= second and (first == "xx" or first == "yy") and (second == "xx" or second == "yy"), "Both: the languages take turns (" .. tostring(first) .. ", " .. tostring(second) .. ")")
SirrDB.set.quiz.lang = "yy"
ShowQuiz(); ok(Q.Lang() == "yy" and QuizTexts():find("Fake B", 1, true), "one language by name, named in the card's header")
local keptY = ns.P("yy").srs
ns.P("yy").srs = {}
SetIdleOnTaxi()
ok(ns.Quiz.Blocked() == "nothing to ask", "a language with an empty deck has nothing to ask")
SirrDB.set.quiz.lang = "both"
ShowQuiz(); ShowQuiz()
ok(Q.Lang() == "xx" and ns.Quiz.Blocked() ~= "nothing to ask", "Both skips a language with an empty deck")
ns.P("yy").srs = keptY

-- answering: the deck and XP of the quiz's own language, as in the book
SirrDB.set.lang = "yy"
SirrDB.set.quiz.lang = "xx"
local xpX, xpY = ns.P("xx").xp, ns.P("yy").xp
ShowQuiz()
local ids = {}
for _, ex in ipairs(Q.List()) do ids[#ids + 1] = ex.it.id end
ok(table.concat(ids, ",") == "W:hola,W:si,W:gracias", "the due card first, then the least known (" .. table.concat(ids, ",") .. ")")
local kinds = {}
for _, ex in ipairs(Q.List()) do kinds[#kinds + 1] = ex.kind; ok(not ex.build and (ex.self or (ex.opts and #ex.opts <= 4)), "a quiz card is say-it-aloud or a choice: " .. ex.kind) end
QuizAnswer(true)
ok(ns.P("xx").srs["W:hola"].b == 2 and ns.P("xx").xp == xpX + 4 and ns.P("yy").xp == xpY and ns.Lang().id == "yy",
    "a due card answered right moves up in its own language's deck, +4 XP there; the book's language stays")
ok(QuizTexts():find("2 of 3", 1, true), "on to the second card")
QuizAnswer(false)
ok(ns.P("xx").srs["W:si"].b == 0 and ns.P("xx").srs["W:si"].d == ns.Today() + 1, "a known card missed starts over")
QuizAnswer(true)
ok(ns.P("xx").srs["W:gracias"].b == 2 and ns.P("xx").srs["W:gracias"].d == T + 9, "a card that wasn't due, answered right, keeps its date")
ok(ns.P("xx").xp == xpX + 8 and QuizTexts():find("2 / 3", 1, true) and M.Button(SirrPopQuiz, "Close"), "the end: 2 / 3, +8 XP, Close")
M.Button(SirrPopQuiz, "Close"):Click()
ok(not SirrPopQuiz:IsShown(), "Close closes it")
SirrDB.set.lang = "xx"

-- its buttons, its place, combat, the book
ShowQuiz(); Q.Frame().close:Click()
ok(not SirrPopQuiz:IsShown() and SirrDB.set.quiz.pausedUntil == 0 and Q.Frame().close.text:GetText() == "✕", "✕ closes the card (no pause)")
ShowQuiz()
local f = Q.Frame()
f.__left, f.__top = 300, 700
local fs = f:GetScale()
f.head.__scripts.OnDragStart(f.head); f.head.__scripts.OnDragStop(f.head)
local spot = SirrDB.set.quiz.spot
ok(spot and spot[1] == math.floor(300 * fs + 0.5) and spot[2] == math.floor(700 * fs + 0.5) and SirrDB.set.quiz.point == nil,
    "dragged: its place is saved, in screen units")
ShowQuiz()
local pt, rel, rp, px, py = f:GetPoint(1)
ok(pt == "TOPLEFT" and rel == UIParent and rp == "BOTTOMLEFT" and math.abs(px * f:GetScale() - spot[1]) < 0.01
    and math.abs(py * f:GetScale() - spot[2]) < 0.01, "and it comes back there")
SirrDB.set.quiz.spot, SirrDB.set.quiz.point = nil, { 300, 700 }     -- an old save: in the card's own units
ShowQuiz()
spot = SirrDB.set.quiz.spot
ok(spot and math.abs(spot[1] - 300 * f:GetScale()) < 0.01 and math.abs(spot[2] - 700 * f:GetScale()) < 0.01 and SirrDB.set.quiz.point == nil,
    "an old save's place becomes screen units once")
-- a book run isn't disturbed by a quiz
SirrDB.set.quiz.lang = "both"
StartContractTest("x3")
local bookEx = ns.Practice.Current()
SirrBook:Hide()
ShowQuiz("xx"); QuizAnswer(true)
ok(ns.Practice.Current() == bookEx and ns.Practice.Progress() == 1, "a quiz doesn't touch a test left open in the book")
ns.Practice.Hide()
ShowQuiz("xx")
local hola = ns.P("xx").srs["W:hola"].b
ns.P("xx").srs["W:hola"].d = ns.Today() - 1
ShowQuiz("xx"); QuizAnswer(true)
M.Fire("PLAYER_REGEN_DISABLED")
ok(not SirrPopQuiz:IsShown() and ns.P("xx").srs["W:hola"].b == hola + 1, "combat hides the card; answers already given are kept")
ShowQuiz()
ns.Book.Open()
ok(not SirrPopQuiz:IsShown(), "opening the book closes the card")
SirrBook:Hide()
SirrDB.set.lang = "yy"
ShowQuiz("xx")
M.Button(SirrPopQuiz, "Open the book"):Click()
ok(not SirrPopQuiz:IsShown() and SirrBook:IsShown() and ns.Book.Current() == "home" and ns.Lang().id == "xx", "Open the book: the book at Home, in the quiz's language")
SirrBook:Hide()
SetIdleOnTaxi(); ShowQuiz()
M.cond.instance = true
Q.Tick()
ok(not SirrPopQuiz:IsShown(), "a card showing goes away when you enter a dungeon")
M.cond.instance = false
-- a premade-group invite, a battleground's entry and a role check: like an invite (and a card goes)
for _, name in ipairs({ "LFGListInviteDialog", "PVPReadyDialog", "LFDRoleCheckPopup" }) do
    SetIdleOnTaxi(); _G[name]:Show()
    ok(ns.Quiz.Blocked() == "invite", "no pop quiz: " .. name .. " (invite)")
    _G[name]:Hide()
    SetIdleOnTaxi(); ShowQuiz(); _G[name]:Show(); Q.Tick()
    ok(not SirrPopQuiz:IsShown(), name .. " sends a card that's showing away")
    _G[name]:Hide()
end
-- busy at a window in town (or playing Forever Arcade): no quiz starts, but a showing one stays
if not ForeverArcadeFrame then CreateFrame("Frame", "ForeverArcadeFrame", UIParent):Hide() end
for _, name in ipairs({ "AuctionHouseFrame", "MailFrame", "BankFrame", "MerchantFrame", "TradeFrame", "ForeverArcadeFrame" }) do
    SetIdleOnTaxi(); M.cond = { resting = true }; ns.Quiz.Blocked(); M.now = M.now + 61
    ok(ns.Quiz.Blocked() == nil, "in town, still for a minute: allowed (before " .. name .. ")")
    _G[name]:Show()
    ok(ns.Quiz.Blocked() == "busy", "no pop quiz: " .. name .. " is open (busy)")
    ShowQuiz(); Q.Tick()
    ok(SirrPopQuiz:IsShown(), name .. " doesn't send a card that's showing away")
    _G[name]:Hide(); SirrPopQuiz:Hide()
end
-- the deck has cards but none can be asked now: no new try every 5 seconds
do
    local make = ns.Practice.Make
    ns.Practice.Make = function() return nil end
    SetIdleOnTaxi()
    ok(ns.Quiz.Blocked() == nil, "nothing in the way of a quiz")
    Q.Tick()
    ok(not SirrPopQuiz:IsShown() and ns.Quiz.Blocked() == "too soon", "no card could be made: the next try waits as after a quiz")
    ns.Practice.Make = make
end
M.cond = {}

-- settings: buttons and a slider, no commands
ns.Book.Show("settings")
ok(Texts():find("Pop quizzes", 1, true) and Texts():find("Pop-quiz sound", 1, true), "the settings have a Pop quizzes section")
M.Button(SirrBook, "Often"):Click()
ok(SirrDB.set.quiz.mode == "often", "Often")
M.Button(SirrBook, "Off"):Click()
ok(SirrDB.set.quiz.mode == "off", "Off")
M.Button(SirrBook, "Sometimes"):Click()
ok(SirrDB.set.quiz.mode == "sometimes", "Sometimes")
local function LangButton(name)
    local box = ns.Book.Frame()
    local function Find(fr)
        for _, k in ipairs(fr.__kids or {}) do
            if k.__shown then
                if k.__kind == "Button" and k.quizLang and k.text.__text == name then return k end
                local found = Find(k)
                if found then return found end
            end
        end
    end
    return Find(box)
end
LangButton("Fake B"):Click()
ok(SirrDB.set.quiz.lang == "yy", "quiz language: Fake B")
LangButton("Both"):Click()
ok(SirrDB.set.quiz.lang == "both", "quiz language: Both")
local slider
for _, fr in ipairs(M.frames) do
    if fr.__kind == "Slider" and fr:IsVisible() and fr.__parent and table.concat(M.Texts(fr.__parent), "|"):find("Pop-quiz sound", 1, true) then slider = fr end
end
local sounds = #M.sounds
slider:SetValue(3)
ok(SirrDB.set.quiz.volume == 3 and table.concat(M.Texts(slider.__parent), "|"):find("Loud", 1, true) and #M.sounds == sounds + 1 and M.sounds[#M.sounds]:find("pageturn_3"),
    "the sound slider: Loud, and you hear it")
slider:SetValue(0)
ok(SirrDB.set.quiz.volume == 0 and table.concat(M.Texts(slider.__parent), "|"):find("Off", 1, true) and #M.sounds == sounds + 1, "Off: silent")
SirrBook:Hide()
HideAll()
M.cond = {}
table.remove(ns.Langs); ns.LANG.yy = nil
ok(#M.errors == 0, "pop quizzes: no errors " .. table.concat(M.errors, " | "))

-- === final review: widths measured once, safe handlers everywhere, resume, refused modules =====
do
    local U = ns.UI
    -- a text's width is measured once (by font, size and text), not on every layout
    local measured = 0
    M.measure = function(_, size, text) measured = measured + 1; return #text * size * 0.5 end
    U.ForgetWidths()
    ns.Book.Show("dictionary")
    local first = measured
    ns.Book.Show("dictionary")
    ok(first > 0 and measured == first, ("the Dictionary again: nothing measured again (%d, then %d more)"):format(first, measured - first))
    SirrSearch:SetText("hola"); SirrSearch:GetScript("OnTextChanged")(SirrSearch)
    local searched = measured
    SirrSearch:SetText("hola"); SirrSearch:GetScript("OnTextChanged")(SirrSearch)
    ok(measured == searched, "the same search again: nothing measured again")
    SirrSearch:SetText(""); SirrSearch:GetScript("OnTextChanged")(SirrSearch)
    for i = 1, U.WIDTHS_KEPT + 10 do U.Width(ns.TextFont(), 16, "w" .. i) end
    ok(U.WidthsKept() <= U.WIDTHS_KEPT, "the widths kept are cleared past " .. U.WIDTHS_KEPT .. " (" .. U.WidthsKept() .. ")")
    M.measure = nil
    U.ForgetWidths()
    SirrBook:Hide()

    -- a handler that fails reports once, and the next click still works
    local function Throws(t, name)
        local orig = t[name]
        local n = 0
        t[name] = function() n = n + 1; error(name .. " boom") end
        return function() t[name] = orig; return n end
    end
    local function TwiceSafe(what, click)
        ClearErrors()
        local fine = pcall(click) and pcall(click)
        return fine and #M.errors == 1, what
    end
    local B = ns.Book
    B.Show("contracts")
    local go = M.Button(SirrBook, "Take the contract") or M.Button(SirrBook, "Start the course") or M.Button(SirrBook, "Continue the contract")
    local undo = Throws(B, "Show")
    local okGo, whatGo = TwiceSafe("Contracts: the next contract's button", function() go:Click() end)
    local nokGo = undo(); ok(okGo and nokGo == 2, whatGo .. " is safe")
    -- (every contract done: the button reads Review the deck)
    local keptDone = ns.P().done
    ns.P().done = {}; for _, L in ipairs(ns.Lang().lessons) do ns.P().done[L.id] = true end
    B.Show("contracts")
    local rd = M.Button(SirrBook, "Review the deck")
    undo = Throws(B, "Show")
    local okRd, whatRd = TwiceSafe("Contracts: Review the deck", function() rd:Click() end)
    local nokRd = undo(); ok(okRd and nokRd == 2, whatRd .. " is safe")
    ns.P().done = keptDone
    B.Show("home")
    local n2 = 0
    ns.Practice.End(B.Frame(), "1 / 1", "A line.", { "Boom", function() n2 = n2 + 1; error("end boom") end })
    local okEnd, whatEnd = TwiceSafe("the end card's button", function() M.Button(SirrBook, "Boom"):Click() end)
    ok(okEnd and n2 == 2, whatEnd .. " is safe")
    SirrBook:Hide()
    undo = Throws(B, "Toggle")
    local okMm, whatMm = TwiceSafe("the minimap button", function() SirrMinimapButton:Click("LeftButton") end)
    local nokMm = undo(); ok(okMm and nokMm == 2, whatMm .. " is safe")
    undo = Throws(B, "UpdateHeader")
    local okShow, whatShow = TwiceSafe("the book's OnShow", function() SirrBook:Hide(); SirrBook:Show() end)
    local nokShow = undo(); ok(okShow and nokShow == 2, whatShow .. " is safe")
    SirrBook:Hide()
    local sb = U.Button(UIParent, "Set later", 100, 30)
    local n3 = 0
    sb:SetScript("OnClick", function() n3 = n3 + 1; error("later boom") end)
    local okSb = TwiceSafe("x", function() sb:Click() end)
    ok(okSb and n3 == 2, "a click handler set later on a Sirr button is safe too")
    sb:Hide()
    ClearErrors()

    -- a saved test whose question kind no longer fits (the voice is gone): a kind that fits instead
    M.voices = {}
    local p = ns.P()
    p.done.x1 = nil
    p.resume.x1 = { ids = { "W:hola", "W:adios" }, kinds = { "listen", "listen" }, at = 1, right = 0, extra = 0 }
    B.Show("lesson", "x1"); M.Button(SirrBook, "Continue the test"):Click()
    local cur = ns.Practice.Current()
    ok(cur and cur.it.id == "W:hola" and cur.kind ~= "listen" and not (cur.ask or ""):find("hear", 1, true),
        "a saved listening question with no voice comes back as a kind that fits (" .. tostring(cur and cur.kind) .. ")")
    p.resume.x1 = nil
    SirrBook:Hide()

    -- a refused module is named on Home too (the page the book opens on), next to a working one
    local keptF = ns.Failed
    ns.Failed = { { id = "es", name = "Spanish", reason = "lesson e2, item 3: no meaning" } }
    B.Show("home")
    ok(Texts():find("Sirr: the Spanish module couldn't load (lesson e2, item 3: no meaning)", 1, true) and Texts():find("Quick round", 1, true),
        "Home names a refused module, and the working language's Home is there")
    ns.Failed = keptF
    SirrBook:Hide()
    ok(#M.errors == 0, "final review checks: no errors " .. table.concat(M.errors, " | "))
end

-- === text that fits: shrinks to 14 (26 in a language's own font), then wraps; never cut short =====
-- (MOCK.measure isn't set here, so widths are the mock's rough guess: half the size per letter.
-- tools/check_layout.py measures every page with the real fonts.)
do
    local U = ns.UI
    local fs = U.Text(UIParent, 20)
    fs:SetText("short")
    ok(U.Fit(fs, 300) and fs.size == 20, "a text that fits keeps its size")
    fs:SetText(("x"):rep(36))                      -- 36 x 20 x 0.5 = 360 wide: fits at 14 in 300 (less 10%)
    U.Fit(fs, 300)
    ok(fs.size < 20 and fs.size >= 14 and U.Lines(fs, 300) == 1, "a little too long: it shrinks onto one line (" .. fs.size .. ")")
    fs:SetText(("word "):rep(30))
    local h = U.Fit(fs, 300)
    ok(fs.size == 20 and U.Lines(fs, 300) > 1 and h >= U.Lines(fs, 300) * 20 * 1.76, "far too long: it wraps at its own size, and says how tall it is")
    local tt = U.TText(UIParent, 40)
    ok(not tt.target, "a language without a font of its own: its text shrinks like Sirr's")
    local b = U.Button(UIParent, "", 120, 30, nil, "plain", 16)
    ok(b:GetHeight() >= 16 * 1.76, "a button is at least a line of its label tall")
    b:SetLabel("A label far too long to fit on this button on one line at all")
    ok(b:GetHeight() > 30 and b.text.size == 16 and U.Lines(b.text, 108) > 1, "a label too long even at 14 wraps at its size, and the button grows for it")
    local cut = false
    for _, f in ipairs(M.frames) do if f.__kind == "FontString" and (f.__maxLines or f.__nowrap) then cut = true end end
    ok(not cut, "no text anywhere is limited to some lines or one line (they'd end in \"...\")")
end


-- === pictures: data, lookup, which kinds carry one, the task on a say card =====================
do
    local function Bad(edit, id)
        local d = CopyDef(FAKE); d.id = id; edit(d)
        local good, why = Sirr.RegisterLanguage(d)
        return not good and tostring(why):find("picture", 1, true) ~= nil, why
    end
    local r1, w1 = Bad(function(d) d.pictures = "x" end, "pa")
    ok(r1, "pictures_validated: pictures must be a table " .. tostring(w1))
    r1, w1 = Bad(function(d) d.pictures.cafe = 5 end, "pb")
    ok(r1, "pictures_validated: a picture path must be text " .. tostring(w1))
    r1, w1 = Bad(function(d) d.lessons[1].scene = "nope" end, "pc")
    ok(r1, "pictures_validated: a lesson scene must name a picture " .. tostring(w1))
    r1, w1 = Bad(function(d) d.lessons[1].items[1].pic = "nope" end, "pd")
    ok(r1, "pictures_validated: an item pic must name a picture " .. tostring(w1))
    r1, w1 = Bad(function(d) d.lessons[1].items[3].task = 5 end, "pe")
    ok(r1, "pictures_validated: an item task must be text " .. tostring(w1))

    ns.SetLang("xx")
    local def = ns.Lang()
    local phrase, word = def.items["W:gracias"], def.items["W:hola"]
    local plain = def.items["W:adios"]
    ok(ns.Picture(phrase) == def.pictures.cafe, "picture_lookup: a phrase gets its lesson's scene")
    ok(ns.Picture(word) == def.pictures.cup, "picture_lookup: an item's own pic wins")
    ok(ns.Picture(plain) == nil, "picture_lookup: a word in a scene lesson without pic has none")
    ok(ns.Picture(def.items["W:si"]) == nil, "picture_lookup: no scene, no pic: none")

    ok(ns.Practice.PIC_KINDS.say and ns.Practice.PIC_KINDS.rev and ns.Practice.PIC_KINDS.buildW, "picture_kinds: PIC_KINDS lists say, rev, buildW")
    phrase.wt, phrase.wta = { "a", "b" }, { "a", "b" }
    word.wt, word.wta = { "a", "b" }, { "a", "b" }
    for _, it in ipairs({ phrase, word }) do
        -- (every field the answer-giving kinds need, so that they are really built)
        it.ps, it.pa, it.pt, it.pm = "Quieres?", "Quieres?", "Quieres?", "Do you want it?"
        it.fa, it.f = it.a .. " (formal)", it.a .. " (formal)"
        for _, kind in ipairs({ "say", "rev", "buildW" }) do
            local ex = ns.Practice.Make(it, kind)
            ok(ex and ex.pic == ns.Picture(it), "picture_kinds: " .. kind .. " carries the picture of " .. it.id)
        end
        for _, kind in ipairs({ "mean", "listen", "reply", "twin", "shadow" }) do
            local ex = ns.Practice.Make(it, kind)
            ok(type(ex) == "table" and ex.kind == kind and ex.pic == nil, "picture_kinds: " .. kind .. " is built and never carries one (" .. it.id .. ")")
        end
    end
    local sx = ns.Practice.Make(phrase, "say")
    ok(sx.ask:find(phrase.task, 1, true) and sx.english == nil, "task_on_say: a task replaces the plain meaning")
    ok(sx.ask:find("Say it out loud, then check.", 1, true) and sx.self and sx.reveal, "task_on_say: still self-graded, Check reveals")
    local nx = ns.Practice.Make(word, "say")
    ok(nx.english == word.m and nx.ask:find("out loud", 1, true) and not nx.ask:find(phrase.task, 1, true), "task_on_say: no task, the say card is as before")
    local solo = { k = "P", id = "W:solo", a = "solo", s = "solo", t = "solo", m = "alone", task = "You are alone. Say so.", lesson = "x2", speak = true }
    local sox = ns.Practice.Make(solo, "say")
    ok(ns.Picture(solo) == nil and sox.pic == nil and sox.ask:find(solo.task, 1, true) and sox.english == nil, "task_on_say: a task without any picture still changes the say card")
    local noPics = CopyDef(FAKE); noPics.id = "np"; noPics.pictures = nil
    for _, l in ipairs(noPics.lessons) do l.scene = nil; for _, i in ipairs(l.items) do i.pic = nil end end
    noPics.lessons[1].scene = "cafe"
    local gotNp, whyNp = Sirr.RegisterLanguage(noPics)
    ok(not gotNp and tostring(whyNp):find("picture", 1, true), "pictures_validated: a scene in a module with no pictures is refused " .. tostring(whyNp))

    ok(Sirr.RegisterLanguage(FAKE_B) or ns.LANG.yy, "no_pictures_module: Fake B registers without pictures")
    ns.SetLang("yy")
    local bad = false
    local b1 = ns.Lang().lessons[1].items[1]
    local kinds = ns.Practice.Kinds(b1)
    ok(#kinds > 0, "no_pictures_module: the item has kinds to play")
    for _, kind in ipairs(kinds) do
        local ex = ns.Practice.Make(b1, kind)
        if type(ex) ~= "table" or ex.kind ~= kind or ex.pic ~= nil then bad = true end
    end
    ok(not bad and ns.Picture(b1) == nil, "no_pictures_module: no picture anywhere, every kind that applies is built")
    ns.SetLang("xx")
end

-- === pictures on the cards: the book's card and the pop quiz's ================================
do
    ns.SetLang("xx")
    local def = ns.Lang()
    local P = ns.Practice
    local U = ns.UI
    local ROOM = 552
    local function Y(r) if not r then return 0, {} end local p = { r:GetPoint(1) }; return -(tonumber(p[#p]) or 0), p end
    local function Start(ex) P.Start(SirrBook, { ex }, { onDone = function() end, noRetry = true }) end
    local word, plain = def.items["W:hola"], def.items["W:adios"]
    ok(M.FileExists(def.pictures.cup .. ".tga") and M.FileExists(def.pictures.cafe .. ".tga"), "card_picture_shown: the test pictures are on disk (tests/pic_word.tga, tests/pic_scene.tga)")
    local ex = P.Make(word, "say")
    Start(ex)
    local ui = P.Frame()
    local pic = ui.pic or CreateFrame("Frame")   -- (a stand-in before there is one: the checks fail, not crash)
    ok(pic and pic:IsShown() and pic.__texture == def.pictures.cup and pic:GetWidth() == 180 and pic:GetHeight() == 180,
        "card_picture_shown: a say card with a picture shows it, 180 x 180 (" .. tostring(pic and pic.__texture) .. ")")
    local py, pp = Y(pic)
    ok(pp[1] == "TOP" and pp[3] == "TOP" and (pp[4] or 0) == 0, "card_picture_shown: the picture is centred")
    local edges, inked = pic and pic.edges or {}, true
    for _, e in ipairs(edges) do
        local c = e.__color
        if not (e:IsShown() and c and c[1] == U.INK[1] and c[2] == U.INK[2] and c[3] == U.INK[3] and c[4] == 0.4) then inked = false end
    end
    ok(#edges == 4 and inked, "card_picture_shown: the picture is framed with an ink border")
    ok(py > 38 and Y(ui.english) >= py + 180 and Y(ui.reveal) >= py + 180, "card_picture_shown: under the ask, above the rest")
    P.Reveal()
    ok(pic:IsShown() and Y(ui.shown) >= py + 180, "card_picture_shown: after Check the picture stays, the answer below it")
    P.Hide()
    Start(P.Make(plain, "say"))
    local hidden = not pic:IsShown()
    for _, e in ipairs(edges) do if e:IsShown() then hidden = false end end
    ok(hidden and ui:GetHeight() == 540 and ui:GetScale() == 1, "card_picture_shown: a card without a picture hides it and its frame, at its own size")
    P.Hide()

    -- a task say card: the meaning isn't shown while you think, and is shown after Check
    local phrase = def.items["W:gracias"]
    Start(P.Make(phrase, "say"))
    local before = not ui.english:IsShown() and not ui.shownSub:IsShown()
    P.Reveal()
    local after = ui.shownSub:IsShown() and (ui.shownSub:GetText() or ""):find(phrase.m, 1, true) ~= nil
        and (ui.shownSub:GetText() or ""):find(phrase.t, 1, true) ~= nil
    ok(before and after, "task_meaning_after_check: a task say card reveals the meaning after Check (book: " .. tostring(ui.shownSub:GetText()) .. ")")
    P.Hide()
    Start(P.Make(word, "say")); P.Reveal()
    ok(ui.english:GetText() == word.m and not (ui.shownSub:GetText() or ""):find(word.m, 1, true),
        "task_meaning_after_check: a card without a task shows its meaning once, as the question (book)")
    P.Hide()

    -- the longest task, a note, a wrong answer: the card grows, then scales to stay on the page
    local keptTask, keptNote = phrase.task, phrase.note
    phrase.task = string.rep("You're at the busy counter of the cafe by the harbour, and the waiter is looking at you. ", 3)
    phrase.note = "A note that runs on for a while, as some of the course's notes do."
    local tx = P.Make(phrase, "say")
    Start(tx)
    ok(tx.pic == def.pictures.cafe and pic:IsShown(), "card_fits_with_picture: a phrase's say card shows its scene")
    P.Reveal(); P.Grade(false)
    local h, sc = ui:GetHeight(), ui:GetScale()
    ok(h >= ui.flowEnd + 80 - 0.5 and h * sc <= ROOM + 0.5,
        ("card_fits_with_picture: a long task with its picture grows the card and it stays on the page (%d high at %.2f)"):format(h, sc))
    phrase.task, phrase.note = keptTask, keptNote
    Start(P.Make(plain, "mean"))
    ok(ui:GetHeight() == 540 and ui:GetScale() == 1, "card_fits_with_picture: the next card is its own size again")
    P.Hide()
    -- four one-per-row choices under a picture
    local kept = {}
    for i, it in ipairs(def.words) do
        kept[i] = { it.s, it.a }
        it.s = "hola hola buenos dias a todos y a todas en la sala del gremio " .. i
        it.a = it.s
    end
    local rx = P.Make(word, "rev")
    Start(rx)
    local wide = true
    for _, b in ipairs(ui.opts) do if b:IsShown() and b:GetWidth() ~= 700 then wide = false end end
    local last = 0
    for _, b in ipairs(ui.opts) do if b:IsShown() then last = math.max(last, Y(b) + b:GetHeight()) end end
    local firstOpt = math.huge
    for _, b in ipairs(ui.opts) do if b:IsShown() then firstOpt = math.min(firstOpt, (Y(b))) end end
    ok(rx.pic and pic:IsShown() and wide and firstOpt >= Y(pic) + 180, "card_fits_with_picture: a rev card with a picture and four one-per-row choices")
    for i, o in ipairs(rx.opts) do if not o.right then P.Choose(i) break end end
    h, sc = ui:GetHeight(), ui:GetScale()
    ok(last <= h and h * sc <= ROOM + 0.5,
        ("card_fits_with_picture: the choices stay on the card and the card on the page (%d high at %.2f)"):format(h, sc))
    P.Hide()
    for i, it in ipairs(def.words) do it.s, it.a = kept[i][1], kept[i][2] end

    -- the pop quiz: a 96 x 96 picture, and the card is as tall as what it shows
    local Q = ns.Quiz
    local keepSrs = ns.P("xx").srs
    local function QuizOf(id, kind)
        ns.P("xx").srs = { [id] = { b = 1, d = 1 } }
        for _ = 1, 400 do
            if SirrPopQuiz then SirrPopQuiz:Hide() end
            Q.Show("xx")
            local c = Q.Current()
            if c and c.it.id == id and c.kind == kind then return c end
        end
    end
    local qx = QuizOf("W:hola", "say")
    local card = Q.Frame()
    local qpic = card and card.pic or CreateFrame("Frame")
    ok(qx and qpic and qpic:IsShown() and qpic.__texture == def.pictures.cup and qpic:GetWidth() == 96 and qpic:GetHeight() == 96,
        "popquiz_picture: a say card with a picture shows it at 96 x 96")
    local qy, qp = Y(qpic)
    ok(qp[1] == "TOP" and (qp[4] or 0) == 0 and Y(card.english) >= qy + 96 and qpic.edges and #qpic.edges == 4,
        "popquiz_picture: centred and framed, the meaning under it")
    local withH = card:GetHeight()

    -- a task say card in the pop quiz: the task is the question, in the english row; the faded
    -- line only counts; after Check the meaning shows with the answer
    local thanks = def.items["W:gracias"]
    local tq = QuizOf("W:gracias", "say")
    local askT = card.ask:GetText() or ""
    ok(tq and card.english:IsShown() and card.english:GetText() == thanks.task
        and askT:match("^%d+ of %d+ · Say it out loud, then check%.$") ~= nil,
        ("popquiz_task_row: the task in the 17 pt row, the faded line \"n of 3 · Say it out loud, then check.\" (%q / %q)")
        :format(askT, tostring(card.english:GetText())))
    ok(card.english:IsShown() and Y(card.english) >= Y(card.pic) + 96, "popquiz_task_row: the task sits under the picture")
    M.Button(SirrPopQuiz, "Check"):Click()
    ok(card.shownSub:IsShown() and (card.shownSub:GetText() or ""):find(thanks.m, 1, true) ~= nil,
        "task_meaning_after_check: a task say card reveals the meaning after Check (pop quiz: " .. tostring(card.shownSub:GetText()) .. ")")
    QuizOf("W:hola", "say")
    ok(card.english:GetText() == word.m and (card.ask:GetText() or ""):find("out loud", 1, true),
        "popquiz_task_row: a say card without a task is as before")
    QuizOf("W:adios", "say")
    local withoutH = card:GetHeight()
    ok(not qpic:IsShown() and withH - withoutH >= 96 and withH - withoutH <= 110,
        ("popquiz_picture: without a picture it's hidden and the card is shorter by its row (%d vs %d)"):format(withH, withoutH))

    -- quiz_stays_put: a dragged card keeps its top-left on the screen when a tall card (a picture
    -- over long choices) makes it smaller, and when a short one makes it its size again
    local keptH, keptScale = UIParent.__h, SirrDB.set.scale
    UIParent.__h, SirrDB.set.scale = 720, 2
    local keptWords = {}
    for i, it in ipairs(def.words) do keptWords[i] = { it.s, it.a } end
    local function OnScreen()
        local p = { card:GetPoint(1) }
        local s = card:GetScale()
        return p[1] == "TOPLEFT" and p[3] == "BOTTOMLEFT" and p[4] * s or -1, p[5] and p[5] * s or -1
    end
    QuizOf("W:adios", "say")
    local s0 = card:GetScale()
    card.__left, card.__top = 200, 700                      -- (where the drag left it, in its own units)
    card.head:GetScript("OnDragStop")(card.head)
    local x0, y0 = OnScreen()
    local okDrag = math.abs(x0 - 200 * s0) <= 1 and math.abs(y0 - 700 * s0) <= 1
    for i, it in ipairs(def.words) do
        if it.id ~= "W:hola" then it.s = "hola hola buenos dias a todos y a todas en la sala del gremio esta noche " .. i; it.a = it.s end
    end
    local tall = QuizOf("W:hola", "rev")
    local sTall = card:GetScale()
    local x1, y1 = OnScreen()
    for i, o in ipairs(tall and tall.opts or {}) do if not o.right then card.opts[i]:Click() break end end
    local x2, y2 = OnScreen()
    for i, it in ipairs(def.words) do it.s, it.a = keptWords[i][1], keptWords[i][2] end
    QuizOf("W:adios", "say")
    local x3, y3 = OnScreen()
    local still = true
    for _, xy in ipairs({ { x1, y1 }, { x2, y2 }, { x3, y3 } }) do
        if math.abs(xy[1] - x0) > 1 or math.abs(xy[2] - y0) > 1 then still = false end
    end
    ok(okDrag and sTall < s0 and still,
        ("quiz_stays_put: the card's top-left stays where it was dragged as it rescales (%.0f,%.0f; %.0f,%.0f; %.0f,%.0f; %.0f,%.0f at %.2f / %.2f)")
        :format(x0, y0, x1, y1, x2, y2, x3, y3, s0, sTall))
    SirrDB.set.quiz.point, SirrDB.set.quiz.spot = nil, nil
    UIParent.__h, SirrDB.set.scale = keptH, keptScale
    SirrPopQuiz:Hide()
    ns.P("xx").srs = keepSrs
end

-- === no_language: the core alone ==============================================================
SirrBook:Hide()
local keptLangs, keptMap, keptFailed, keptDB = ns.Langs, ns.LANG, ns.Failed, SirrDB
ns.Langs, ns.LANG, ns.Failed = {}, {}, {}
SirrDB = nil
M.Fire("ADDON_LOADED", "Sirr")
ns.Fire("LANG")
SirrMinimapButton:Click("LeftButton")
ok(SirrBook:IsShown() and Texts():find("Install a language", 1, true) and #M.errors == 0, "core alone: a plain message, no errors " .. table.concat(M.errors, " | "))
ok(not M.Button(SirrBook, "Review") and not M.Button(SirrBook, "Contracts"), "core alone: no tabs to wander into")
SirrBook:Hide()
ns.Failed[1] = { id = "es", name = "Spanish", reason = "lesson e2, item 3: no meaning" }
SirrMinimapButton:Click("LeftButton")
ok(Texts():find("Sirr: the Spanish module couldn't load (lesson e2, item 3: no meaning)", 1, true), "core alone: a refused module is named, with its reason")
SirrBook:Hide()
ns.Langs, ns.LANG, ns.Failed, SirrDB = keptLangs, keptMap, keptFailed, keptDB
ns.Fire("LANG")
ok(#M.errors == 0, "the core with a plain language: no errors anywhere " .. table.concat(M.errors, " | "))

return failed
