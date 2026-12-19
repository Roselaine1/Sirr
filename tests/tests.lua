-- Sirr's offline tests. First the core on its own, with the fake language (tests/fake_lang.lua);
-- then, when the run loads Arabic (--langs xx,ar), the Arabic course: the font's baked words,
-- every page, a whole contract, the review deck, the voice, the tracing pad and the dictionary.
-- One line per check.
local ns = ...
local M = MOCK
local LANGS = LANGS or { xx = true, ar = true }
local failed = false
local function ok(cond, what)
    print((cond and "ok  " or "FAILED  ") .. what)
    if not cond then failed = true end
end
local function Texts() return table.concat(M.Texts(SirrBook), "\n") end
local function ClearErrors() for i = #M.errors, 1, -1 do M.errors[i] = nil end end

-- Modules registered when the addon loaded (Arabic, in a run with it) wait aside: the core's
-- checks run with the fake language only.
local loadedLangs, loadedMap = ns.Langs, ns.LANG
ns.Langs, ns.LANG = {}, {}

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
local bad = CopyDef(FAKE); bad.id = "yy"; bad.lessons[1].items[1].m = nil
local okBad, why = Sirr.RegisterLanguage(bad)
ok(not okBad and why:find("meaning") and ns.Failed[1].id == "yy" and ns.Failed[1].name == "Fakish" and not ns.LANG.yy,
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
SirrMinimapButton:Click("LeftButton")
ok(SirrBook and SirrBook:IsShown() and ns.Book.Current() == "contracts", "the minimap button opens the book at the contracts")
ok(Texts():find("Contract 1 of 3", 1, true) and Texts():find("Hello and goodbye", 1, true), "the next contract is the fake one's first")
ok(Texts():find("the Fakish module couldn't load (lesson x1, item 1: no meaning)", 1, true), "a refused module is named on the contracts page, with its reason")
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
second.id, second.name = "xy", "Fakish B"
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

-- === Arabic (when this run loads it) ==========================================================
local function ArabicTests()
    table.insert(ns.Langs, 1, loadedMap.ar)
    ns.LANG.ar = loadedMap.ar
    local AR, A = ns.LANG.ar, ns.Arabic
    ok(AR and AR.name == "Arabic" and #AR.lessons == 33 and ns.Langs[1] == AR, "the Arabic module registers its 33 contracts")
    SirrBook:Hide()
    -- === a fresh start ========================================================================
    SirrDB = nil
    M.Fire("ADDON_LOADED", "Sirr")
    ok(type(SirrDB) == "table" and ns.P().xp == 0 and SirrDB.v == 2 and SirrDB.set.volume == 80, "saved progress starts empty, with default settings")
    ok(SirrMinimapButton and SirrMinimapButton:IsShown(), "the minimap button is there")

    -- === the course and the font ==========================================================
    ok(#ns.LETTERS == 28 and #AR.lessons == 33 and #AR.units == 3, "28 letters, 33 contracts in 3 units")
    local speak, read = 0, 0
    for i, L in ipairs(AR.lessons) do
        if L.speak then speak = speak + 1 else read = read + 1 end
    end
    ok(speak == 14 and read == 19 and AR.lessons[1].speak and not AR.lessons[2].speak,
        "14 speaking contracts and 19 reading ones, alternating from the start")
    local twins, voiced = 0, 0
    for _, it in ipairs(AR.words) do
        if it.fa then twins = twins + 1 end
        if it.v then voiced = voiced + 1 end
    end
    ok(twins > 60 and voiced >= 5, "phrases carry their formal written twin (" .. twins .. "), and ق words a spelling for the voice (" .. voiced .. ")")
    ok(ns.Voice(AR.items["W:دِلْوَقْتِي"]) == "دِلْوَءْتِي", "the voice says dilwaʾti with a catch, the Egyptian way")
    local function arabicLeft(s) return s:find("[\216-\219][\128-\191]") ~= nil end -- raw Arabic letters (U+0600-06FF)
    local function baked(s) return s:find("\238[\128-\191][\128-\191]") ~= nil or s:find("\239[\128-\163][\128-\191]") ~= nil end
    local bad = {}
    for _, L in ipairs(ns.LETTERS) do
        for _, s in ipairs({ L.cs, L.ns, L.ws, L.tip, L.forms[1], L.forms[2], L.forms[3], L.forms[4] }) do
            if arabicLeft(s) then bad[#bad + 1] = L.name end
        end
        if not baked(L.cs) then bad[#bad + 1] = L.name .. " not baked" end
    end
    for _, lesson in ipairs(AR.lessons) do
        for _, p in ipairs(lesson.intro) do if arabicLeft(p) then bad[#bad + 1] = lesson.id .. " intro" end end
        if arabicLeft(lesson.sub) then bad[#bad + 1] = lesson.id .. " sub" end
        for _, it in ipairs(lesson.items) do
            if it.s and (arabicLeft(it.s) or not baked(it.s)) then bad[#bad + 1] = it.id end
            if it.a and not arabicLeft(it.a) then bad[#bad + 1] = it.id .. " lost its real spelling" end
        end
    end
    ok(#bad == 0, "every Arabic text shown is baked into the font, and keeps its real spelling for speech " .. table.concat(bad, ", "))
    ok(A.Bare("خَنْجَر") == "خنجر" and A.Bare("الشَّمْس") == "الشمس", "vowel marks come off for comparing and spelling")
    ok(#A.Chars("خنجر") == 4, "a word splits into its letters")
    ok(ns.Key("لَأ، مِنْ غِير سُكَّر.") == ns.Key("لأ من غير سكر"), "answers compare without marks or punctuation, so no choice shows up twice")
    local dagger = AR.items["W:خَنْجَر"]
    ok(dagger and A.Sounds(dagger):find("kh") and A.Sounds(dagger):find(" j"), "letter by letter: khanjar reads kh · n · j · r")

    -- === the voice ===========================================================================
    ok(not ns.Speech.CanSpeak() and ns.Speech.Say("بَاب") == false and #M.spoken == 0, "no voice: nothing is spoken, nothing breaks")
    local kinds = table.concat(ns.Practice.Kinds(dagger), ",")
    ok(not kinds:find("listen"), "no voice: no listening questions (" .. kinds .. ")")
    M.voices = { { voiceID = 1, name = "Microsoft Zira Desktop - English (United States)" }, { voiceID = 7, name = "Microsoft Naayf - Arabic (Saudi)" } }
    ok(ns.Speech.Voice() and ns.Speech.Voice().voiceID == 7, "the Arabic voice is picked by itself")
    ns.Speech.Say("بَاب")
    local last = M.spoken[#M.spoken]
    ok(last and last.id == 7 and last.text == "بَاب" and last.volume == 80 and last.rate == -3, "it speaks the real spelling, at the set volume and speed")
    ok(table.concat(ns.Practice.Kinds(dagger), ","):find("listen"), "with a voice: listening questions come up")
    SirrDB.set.mute = true
    ok(ns.Speech.Say("بَاب") == false, "muted: silent")
    SirrDB.set.mute = false

    -- === the book ============================================================================
    SirrMinimapButton:Click("LeftButton")
    ok(SirrBook and SirrBook:IsShown() and ns.Book.Current() == "contracts", "the minimap button opens the book at the contracts")
    ok(M.fontsSet[ns.TextFont()] and M.fontsSet[AR.font], "the book writes with the addon's own font")
    local texts = table.concat(M.Texts(SirrBook), "\n")
    ok(texts:find("Contract 1 of 33", 1, true) and texts:find("Hello, how are you?", 1, true), "the next contract is the first one: speaking")
    ok(SirrBook:GetScale() > 0 and SirrBook:GetScale() <= 1080 * 0.96 / 720 + 0.001, "the book fits the screen")

    -- === a whole contract ===================================================================
    local function answerRight()
        local ex = ns.Practice.Current()
        if ex.self then
            if ex.reveal then ns.Practice.Reveal() end
            ns.Practice.Grade(true)
        elseif ex.build then
            local ui = ns.Practice.Frame()
            local _ = ui
            for want = 1, #ex.build.answer do
                for i, slot in ipairs(ex.build.tiles) do
                    if slot == want then ns.Practice.Tile(i) end
                end
            end
            ns.Practice.Check()
        else
            for i, o in ipairs(ex.opts) do if o.right then ns.Practice.Choose(i) end end
        end
    end
    local function answerWrong()
        local ex = ns.Practice.Current()
        if ex.self then
            if ex.reveal then ns.Practice.Reveal() end
            ns.Practice.Grade(false)
        elseif ex.build then
            for i = #ex.build.tiles, 1, -1 do ns.Practice.Tile(i) end
            if #ex.build.tiles == 1 then ns.Practice.Tile(1) end
            ns.Practice.Check()
        else
            for i, o in ipairs(ex.opts) do if not o.right then ns.Practice.Choose(i) break end end
        end
    end

    ns.Book.Show("lesson", "s1")
    texts = table.concat(M.Texts(SirrBook), "\n")
    ok(texts:find("slides a note", 1, true) and texts:find("boat-shaped body", 1, true), "the contract opens with Zahra's note")
    local startTest = M.Button(SirrBook, "Start the test")
    ok(startTest, "a button starts the test")
    startTest:Click()
    local asked, wrongOnce, kindsSeen = 0, false, {}
    while ns.Practice.Current() and asked < 40 do
        local ex = ns.Practice.Current()
        kindsSeen[ex.kind] = true
        if not wrongOnce then answerWrong(); wrongOnce = true else answerRight() end
        ns.Practice.Next()
        asked = asked + 1
    end
    ok(asked > 8 and asked < 40, "the test runs through its questions (" .. asked .. ", one missed and asked again)")
    ok(ns.P().done.s1 and ns.P().xp == 25, "the contract is fulfilled: +25 XP")
    local deck = 0
    for _ in pairs(ns.P().srs) do deck = deck + 1 end
    ok(deck == 7, "its 4 letters and 3 words go into the review deck (" .. deck .. ")")
    texts = table.concat(M.Texts(SirrBook), "\n")
    ok(texts:find("Contract fulfilled", 1, true) and M.Button(SirrBook, "Next: Hello, how are you?"), "the end card offers the next contract")
    ok(ns.P().streak.n == 1, "a day's streak starts")

    -- every contract's lesson page and test open, with and without a voice
    local errs = #M.errors
    for _, lesson in ipairs(AR.lessons) do
        ns.Book.Show("lesson", lesson.id)
        local q = ns.Contracts.Queue(lesson)
        for _, ex in ipairs(q) do
            if ex.self then
                if not (ex.english or ex.big) then M.errors[#M.errors + 1] = lesson.id .. " " .. ex.kind .. " shows nothing" end
            elseif not ex.build then
                local rights = 0
                for _, o in ipairs(ex.opts) do if o.right then rights = rights + 1 end end
                if rights ~= 1 or #ex.opts < 2 then M.errors[#M.errors + 1] = lesson.id .. " " .. ex.kind .. " has " .. rights .. " right answers" end
            elseif #ex.build.tiles ~= #ex.build.answer then
                M.errors[#M.errors + 1] = lesson.id .. " tiles"
            end
        end
    end
    ok(#M.errors == errs, "all 33 contracts open, and every question has exactly one right answer " .. table.concat(M.errors, "; ", errs + 1))

    -- === the review deck =======================================================================
    ns.Book.Show("review")
    texts = table.concat(M.Texts(SirrBook), "\n")
    ok(texts:find("cards in the deck", 1, true) and not M.Button(SirrBook, "Review 7"), "nothing due on the day you learn it")
    M.now = M.now + 86400 + 60
    ns.Book.Show("review")
    local go = M.Button(SirrBook, "Review 7 cards")
    ok(go, "the next day, all 7 are due")
    go:Click()
    local reviewed = 0
    while ns.Practice.Current() and reviewed < 20 do answerRight(); ns.Practice.Next(); reviewed = reviewed + 1 end
    ok(reviewed == 7 and #ns.Due() == 0 and ns.P().xp == 25 + 28, "reviewed all 7: none due now, +4 XP each")
    local card = ns.P().srs["L:ب"]
    ok(card and card.b == 1 and card.d == ns.Today() + 1, "a right card comes back later")
    ns.Reviewed("L:ب", false)
    ok(ns.P().srs["L:ب"].b == 0, "a missed card starts over")

    -- === a speaking contract ===================================================================
    ns.Book.Show("lesson", "e1")
    texts = table.concat(M.Texts(SirrBook), "\n")
    ok(texts:find("izzayyik", 1, true) and texts:find("Written:", 1, true), "the phrases show how they're said and their written twin")
    local before = #M.spoken
    M.Button(SirrBook, "Say it with me (3x)"):Click()
    ok(#M.spoken == before + 3, "Say it with me plays a phrase three times")
    ok(M.Button(SirrBook, "Role-play: you answer Mona"), "a conversation can be role-played")
    local q = ns.Contracts.Queue(AR.lesson["e1"])
    kindsSeen = {}
    for _, ex in ipairs(q) do kindsSeen[ex.kind] = true end
    ok(#q <= ns.Contracts.MAX_SPEAK and kindsSeen.say, "the test is mostly saying it yourself (" .. #q .. " questions)")
    local sawKinds = {}
    for _ = 1, 60 do sawKinds[ns.Practice.Make(AR.items["W:إِزَّيِّك؟"]).kind] = true end
    ok(sawKinds.say and sawKinds.shadow and sawKinds.twin, "phrase exercises: say it, shadow it, and the written twin")
    -- say it: check shows the answer and plays it, then you grade yourself
    ns.Practice.Start(ns.Book.Frame and ns.Book.Frame() or SirrBook, { ns.Practice.Make(AR.items["W:إِزَّيِّك؟"], "say") }, { onDone = function() end })
    local ex = ns.Practice.Current()
    before = #M.spoken
    ns.Practice.Grade(true)
    ok(not ex.answered, "you can't grade yourself before checking the answer")
    ns.Practice.Reveal()
    ok(#M.spoken == before + 1 and M.spoken[#M.spoken].text == "إِزَّيِّك؟", "Check plays the answer")
    ns.Practice.Grade(true)
    ok(ex.answered, "then you grade yourself")
    ns.Practice.Hide()
    -- role-play: Mona's line, then your reply
    ns.Book.Show("lesson", "e1")
    M.Button(SirrBook, "Role-play: you answer Mona"):Click()
    ex = ns.Practice.Current()
    ok(ex and ex.kind == "reply" and ex.say == "أَهْلًا! إِزَّيِّك؟", "role-play: Mona speaks first, you pick your reply")
    while ns.Practice.Current() do answerRight(); ns.Practice.Next() end
    texts = table.concat(M.Texts(SirrBook), "\n")
    ok(texts:find("2 / 2", 1, true), "both of your lines answered")
    -- take the contract
    ns.Book.Show("lesson", "e1")
    M.Button(SirrBook, "Start the test"):Click()
    local n = 0
    while ns.Practice.Current() and n < 40 do answerRight(); ns.Practice.Next(); n = n + 1 end
    ok(ns.P().done.e1, "the speaking contract is fulfilled")

    -- === today's session ===========================================================================
    M.now = M.now + 86400 + 60
    ns.Book.Show("contracts")
    local today = M.Button(SirrBook, "Today's session")
    ok(today, "with cards due, the contracts page offers today's session")
    today:Click()
    n = 0
    while ns.Practice.Current() and n < 40 do answerRight(); ns.Practice.Next(); n = n + 1 end
    ok(n > 0 and n <= ns.TODAY_REVIEWS and M.Button(SirrBook, "Next: " .. ns.NextLesson().t), "reviews first (" .. n .. "), then on to the new contract")
    ns.Book.Show("review")
    local drill = M.Button(SirrBook, "Speaking drill (10)")
    ok(drill, "the review deck has a speaking drill")
    drill:Click()
    ex = ns.Practice.Current()
    ok(ex and (ex.kind == "say" or ex.kind == "shadow"), "the drill is all speaking: " .. (ex and ex.kind or "nothing"))
    ns.Practice.Hide()

    -- === the alphabet ===========================================================================
    ns.Book.Show("letters")
    local before = #M.spoken
    local kha = M.Button(SirrBook, A.LETTER["خ"].cs)
    ok(kha, "all 28 letters are on the page")
    kha:Click()
    ok(#M.spoken == before + 1 and M.spoken[#M.spoken].text == "خاء", "clicking a letter says its name")
    texts = table.concat(M.Texts(SirrBook), "\n")
    ok(texts:find("Scottish", 1, true) and texts:find("khanjar", 1, true) == nil or texts:find("dagger", 1, true), "and shows how to say it, with its example word")

    -- === the tracing pad ========================================================================
    ns.Book.Show("trace", "ب", 2)
    local pad = A.Trace
    M.cursor = { 300, 300 }
    pad.Begin()
    for i = 1, 10 do M.cursor = { 300 + i * 12, 300 + i * 3 }; pad.Move() end
    pad.End()
    ok(pad.Strokes() == 1, "a stroke is drawn")
    pad.Begin(); M.cursor = { 500, 500 }; pad.Move(); pad.End()
    ok(pad.Strokes() == 2, "and another")
    pad.Undo()
    ok(pad.Strokes() == 1, "Undo takes back the last one")
    local xp = ns.P().xp
    M.Button(SirrBook, "Next shape"):Click()
    ok(ns.P().xp == xp + 3 and ns.P().traced == 1, "a traced shape is worth 3 XP")

    -- === the dictionary ===========================================================================
    local found = ns.Dictionary.Find("kitab")
    local hasBook = false
    for _, it in ipairs(found) do if it.m == "book" then hasBook = true end end
    ok(hasBook, "searching kitab finds kitāb, book")
    ok(#ns.Dictionary.Find("dagger") >= 1 and #ns.Dictionary.Find("") == #AR.words, "search by meaning; an empty search lists everything")
    ns.Book.Show("dictionary")
    SirrSearch:SetText("ab")
    SirrSearch.__scripts.OnTextChanged(SirrSearch)
    texts = table.concat(M.Texts(SirrBook), "\n")
    ok(texts:find("father", 1, true), "typing in the box shows the matches")

    -- === settings ================================================================================
    ns.Book.Show("settings")
    texts = table.concat(M.Texts(SirrBook), "\n")
    ok(texts:find("Naayf", 1, true), "settings show the voice in use")
    M.Button(SirrBook, "Next voice") -- not shown until you've picked one
    M.Button(SirrBook, "Pick a voice"):Click()
    ok(SirrDB.set.voice == M.voices[1].name, "Pick a voice goes through the game's voices")
    M.Button(SirrBook, "Pick for me"):Click()
    ok(SirrDB.set.voice == nil and ns.Speech.Voice().voiceID == 7, "Pick for me goes back to the Arabic voice")
    M.Button(SirrBook, "Mute"):Click()
    ok(SirrDB.set.mute, "Mute")
    M.Button(SirrBook, "Unmute"):Click()
    M.Button(SirrBook, "Hide the minimap button"):Click()
    ok(SirrDB.set.minimap.hidden and not SirrMinimapButton:IsShown(), "the minimap button can be hidden")
    M.Button(SirrBook, "Show the minimap button"):Click()
    M.Button(SirrBook, "Start the course over"):Click()
    ok(M.popup == "SIRR_RESET", "starting over asks first")
    M.voices = {}
    ns.Book.Show("settings")
    texts = table.concat(M.Texts(SirrBook), "\n")
    ok(texts:find("Add voices", 1, true), "with no Arabic voice, settings say how to add one")

    -- === baked words always in Arabic's font ======================================================
    -- Every shown text holding a baked glyph (Private Use Area) must be drawn in the Arabic font,
    -- or it shows as boxes: on every lesson page, every tab, and the end of a test.
    local function WrongFont(f, out)
        out = out or {}
        for _, r in ipairs(f.__regions or {}) do
            if r.__kind == "FontString" and r.__shown and baked(r.__text or "") and r.__font ~= AR.font then out[#out + 1] = r.__text end
        end
        for _, k in ipairs(f.__kids or {}) do if k.__shown then WrongFont(k, out) end end
        return out
    end
    local wrongFont = {}
    for _, lesson in ipairs(AR.lessons) do
        ns.Book.Show("lesson", lesson.id)
        for _, t in ipairs(WrongFont(SirrBook)) do wrongFont[#wrongFont + 1] = lesson.id .. ": " .. t end
    end
    for _, key in ipairs({ "contracts", "review", "letters", "trace", "dictionary", "settings" }) do
        ns.Book.Show(key)
        for _, t in ipairs(WrongFont(SirrBook)) do wrongFont[#wrongFont + 1] = key .. ": " .. t end
    end
    ns.Practice.End(SirrBook, "1 / 1", "Done", { "Next: " .. AR.lessons[6].t, function() end }, { "All contracts", function() end })
    for _, t in ipairs(WrongFont(SirrBook)) do wrongFont[#wrongFont + 1] = "end card: " .. t end
    ns.Practice.Hide()
    ok(#wrongFont == 0, "every baked Arabic text is drawn in the Arabic font (" .. #wrongFont .. " not)")

    -- === Arabic's hooks ==========================================================================
    ok(ns.Book.HasPage("letters") and ns.Book.HasPage("trace"), "Arabic brings Letters and Trace")
    ns.Book.Show("lesson", "s1")
    ok(M.Button(SirrBook, "Trace it") and Texts():find("Words you can read now", 1, true), "Arabic's lesson page has its letter cards before the words")
    local lk = table.concat(ns.Practice.Kinds(AR.items["L:ب"]), ",")
    ok(lk:find("sound") and lk:find("shape") and not lk:find("mean"), "letters get Arabic's own kinds (" .. lk .. ")")
    local rk = table.concat(ns.Practice.Kinds(AR.items["W:خَنْجَر"]), ",")
    ok(rk:find("translit") and rk:find("mean"), "reading words get the core's kinds and Arabic's (" .. rk .. ")")
    local rev = ns.Practice.Make(AR.items["W:خَنْجَر"], "rev")
    ns.Practice.Start(SirrBook, { rev }, { onDone = function() end })
    local pui = ns.Practice.Frame()
    ok(pui.opts[1].text.__font == AR.font and pui.ask.__font == ns.TextFont(), "Arabic answers use the Arabic font, the question Sirr's text font")
    ok(rev.ask:find("in Arabic", 1, true), "questions name the language")
    ns.Practice.Hide()
    M.voices = { { voiceID = 7, name = "Microsoft Naayf - Arabic (Saudi)" } }
    local letter = ns.Practice.Make(AR.items["L:ب"], "sound")
    ns.Practice.Start(SirrBook, { letter }, { onDone = function() end })
    local known = ns.P().known["ب"] or 0
    for i, o in ipairs(letter.opts) do if not o.right then ns.Practice.Choose(i) break end end
    ok(Texts():find("bāʾ", 1, true) and Texts():find("It's", 1, true), "a missed letter says which letter it was (Arabic's feedback)")
    ok(ns.P().known["ب"] == math.max(0, known - 1) and M.spoken[#M.spoken].text == "باء", "and Arabic scores the letter and says its name")
    ns.Practice.Hide()
    M.voices = {}
    ok(ns.Book.Frame().mark and ns.Book.Frame().mark.__font == AR.font, "the header's mark is drawn in the Arabic font")

    -- === every tab ==================================================================================
    errs = #M.errors
    for _, key in ipairs({ "contracts", "review", "letters", "trace", "dictionary", "settings" }) do ns.Book.Show(key) end
    ns.Book.Toggle()
    ok(not SirrBook:IsShown(), "the book closes")
    Sirr_OnCompartmentClick(nil, "LeftButton")
    ok(SirrBook:IsShown(), "the AddOns menu entry opens it")
    SlashCmdList.SIRR("")
    ok(#M.errors == errs and #M.errors == 0, "no errors anywhere " .. table.concat(M.errors, " | "))

end

if LANGS.ar and loadedMap.ar then ArabicTests() elseif LANGS.ar then ok(false, "Arabic was asked for but didn't register") end

return failed
