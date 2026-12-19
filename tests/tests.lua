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
ok(XX.lesson.x2.i == 2 and XX.items["W:no"].lesson == "x2" and #XX.words == 8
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
ok(not M.Button(SirrBook, "Go"):IsEnabled() and Texts():find("Nothing to do", 1, true), "with nothing due and nothing new, Go waits")
M.Button(SirrBook, "Speaking drill"):Click()
local drill = ns.Practice.Current()
ok(drill and (drill.kind == "say" or drill.kind == "shadow") and ns.Book.Current() == "review", "Speaking drill opens the drill")
ns.Practice.Hide()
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
local rx = ns.Ready("xx")
ok(rx.left == 2 and rx.deck == 3 and not rx.ready, "readiness by language id (Fake A: " .. rx.left .. " left, " .. rx.deck .. " cards)")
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
