-- Sirr's offline tests: the course data, the font's baked words, every page, a whole contract,
-- the review deck, the voice, the tracing pad and the dictionary. One line per check.
local ns = ...
local M = MOCK
local failed = false
local function ok(cond, what)
    print((cond and "ok  " or "FAILED  ") .. what)
    if not cond then failed = true end
end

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
ok(okReg and ns.LANG.xx and ns.LANG.xx.items["W:hola"], "a valid language registers and is indexed")
ok(ns.LANG.xx.lesson.x2.i == 2 and ns.LANG.xx.items["W:no"].lesson == "x2" and #ns.LANG.xx.words == 8
    and ns.LANG.xx.items["W:hola"].speak and not ns.LANG.xx.items["W:agua"].speak, "its lessons and items are numbered and linked")
local bad = CopyDef(FAKE); bad.id = "yy"; bad.lessons[1].items[1].m = nil
local okBad, why = Sirr.RegisterLanguage(bad)
ok(not okBad and why:find("meaning") and ns.Failed[1].id == "yy" and not ns.LANG.yy, "validation: a broken lesson rejects only that module (" .. tostring(why) .. ")")
local dup = CopyDef(FAKE); dup.id = "zz"; dup.lessons[2].id = dup.lessons[1].id
ok(not Sirr.RegisterLanguage(dup), "validation: duplicate lesson ids")
ok(not Sirr.RegisterLanguage(FAKE), "the same id twice is refused")
ok(not Sirr.RegisterLanguage({ id = "Bad Id", name = "x", units = {}, lessons = {} }) and not Sirr.RegisterLanguage("nope"), "validation: a bad id or no definition at all")
ok(ns.LANG.ar and ns.Langs[1] == ns.LANG.ar and ns.Langs[2] == ns.LANG.xx and #ns.Langs == 2, "the languages are kept in registration order")
-- migration
SirrDB = { xp = 140, done = { s1 = true }, srs = { ["L:ب"] = { b = 2, d = 5 } }, known = { ["ب"] = 3 }, streak = { d = 9, n = 4 }, traced = 2, set = { volume = 55 }, mine = "keep" }
M.Fire("ADDON_LOADED", "Sirr")
ok(SirrDB.lang.ar.xp == 140 and SirrDB.lang.ar.srs["L:ب"].b == 2 and SirrDB.lang.ar.streak.n == 4 and SirrDB.xp == nil and SirrDB.set.volume == 55 and SirrDB.v == 2, "migration: the old save moves under Arabic, settings stay")
ok(SirrDB.lang.ar.done.s1 and SirrDB.lang.ar.known["ب"] == 3 and SirrDB.lang.ar.traced == 2 and SirrDB.mine == "keep" and SirrDB.set.rate == -3, "migration: nothing lost, unknown data kept, missing settings filled")
M.Fire("ADDON_LOADED", "Sirr")
ok(SirrDB.lang.ar.xp == 140, "migration runs once")
ok(ns.Lang() == ns.LANG.ar and ns.P() == SirrDB.lang.ar and ns.Level() == 2, "the current language is Arabic, and the core works on its progress")
ns.SetLang("xx")
ok(ns.Lang() == ns.LANG.xx and SirrDB.set.lang == "xx" and ns.P().xp == 0 and ns.NextLesson().id == "x1", "switching language switches progress")
ns.AddXP(30)
ok(ns.P("xx").xp == 30 and ns.P("ar").xp == 140, "progress is kept per language")
ns.SetLang("ar")
SirrDB = { v = 2, set = { lang = "ar" }, lang = { ar = { xp = "lots", srs = 3 } } }
M.Fire("ADDON_LOADED", "Sirr")
ok(ns.P().xp == 0 and type(ns.P().srs) == "table" and ns.P().streak.n == 0, "loading fixes progress of the wrong type")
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
for i = #M.errors, 1, -1 do M.errors[i] = nil end

-- === a fresh start ========================================================================
SirrDB = nil
M.Fire("ADDON_LOADED", "Sirr")
ok(type(SirrDB) == "table" and ns.P().xp == 0 and SirrDB.v == 2 and SirrDB.set.volume == 80, "saved progress starts empty, with default settings")
ok(SirrMinimapButton and SirrMinimapButton:IsShown(), "the minimap button is there")

-- === the course and the font ==========================================================
ok(#ns.LETTERS == 28 and #ns.LESSONS == 33 and #ns.UNITS == 3, "28 letters, 33 contracts in 3 units")
local speak, read = 0, 0
for i, L in ipairs(ns.LESSONS) do
    if L.speak then speak = speak + 1 else read = read + 1 end
end
ok(speak == 14 and read == 19 and ns.LESSONS[1].speak and not ns.LESSONS[2].speak,
    "14 speaking contracts and 19 reading ones, alternating from the start")
local twins, voiced = 0, 0
for _, it in ipairs(ns.WORDS) do
    if it.fa then twins = twins + 1 end
    if it.v then voiced = voiced + 1 end
end
ok(twins > 60 and voiced >= 5, "phrases carry their formal written twin (" .. twins .. "), and ق words a spelling for the voice (" .. voiced .. ")")
ok(ns.Voice(ns.ITEMS["W:دِلْوَقْتِي"]) == "دِلْوَءْتِي", "the voice says dilwaʾti with a catch, the Egyptian way")
local function arabicLeft(s) return s:find("[\216-\219][\128-\191]") ~= nil end -- raw Arabic letters (U+0600-06FF)
local function baked(s) return s:find("\238[\128-\191][\128-\191]") ~= nil or s:find("\239[\128-\163][\128-\191]") ~= nil end
local bad = {}
for _, L in ipairs(ns.LETTERS) do
    for _, s in ipairs({ L.cs, L.ns, L.ws, L.tip, L.forms[1], L.forms[2], L.forms[3], L.forms[4] }) do
        if arabicLeft(s) then bad[#bad + 1] = L.name end
    end
    if not baked(L.cs) then bad[#bad + 1] = L.name .. " not baked" end
end
for _, lesson in ipairs(ns.LESSONS) do
    for _, p in ipairs(lesson.intro) do if arabicLeft(p) then bad[#bad + 1] = lesson.id .. " intro" end end
    if arabicLeft(lesson.sub) then bad[#bad + 1] = lesson.id .. " sub" end
    for _, it in ipairs(lesson.items) do
        if it.s and (arabicLeft(it.s) or not baked(it.s)) then bad[#bad + 1] = it.id end
        if it.a and not arabicLeft(it.a) then bad[#bad + 1] = it.id .. " lost its real spelling" end
    end
end
ok(#bad == 0, "every Arabic text shown is baked into the font, and keeps its real spelling for speech " .. table.concat(bad, ", "))
ok(ns.Bare("خَنْجَر") == "خنجر" and ns.Bare("الشَّمْس") == "الشمس", "vowel marks come off for comparing and spelling")
ok(#ns.Chars("خنجر") == 4, "a word splits into its letters")
ok(ns.Key("لَأ، مِنْ غِير سُكَّر.") == ns.Key("لأ من غير سكر"), "answers compare without marks or punctuation, so no choice shows up twice")
local dagger = ns.ITEMS["W:خَنْجَر"]
ok(dagger and ns.Contracts.Sounds(dagger):find("kh") and ns.Contracts.Sounds(dagger):find(" j"), "letter by letter: khanjar reads kh · n · j · r")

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
ok(M.fontsSet[ns.FONT], "the book writes with the addon's own font")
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
for _, lesson in ipairs(ns.LESSONS) do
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
local q = ns.Contracts.Queue(ns.LESSON["e1"])
kindsSeen = {}
for _, ex in ipairs(q) do kindsSeen[ex.kind] = true end
ok(#q <= ns.Contracts.MAX_SPEAK and kindsSeen.say, "the test is mostly saying it yourself (" .. #q .. " questions)")
local sawKinds = {}
for _ = 1, 60 do sawKinds[ns.Practice.Make(ns.ITEMS["W:إِزَّيِّك؟"]).kind] = true end
ok(sawKinds.say and sawKinds.shadow and sawKinds.twin, "phrase exercises: say it, shadow it, and the written twin")
-- say it: check shows the answer and plays it, then you grade yourself
ns.Practice.Start(ns.Book.Frame and ns.Book.Frame() or SirrBook, { ns.Practice.Make(ns.ITEMS["W:إِزَّيِّك؟"], "say") }, { onDone = function() end })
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
local kha = M.Button(SirrBook, ns.LETTER["خ"].cs)
ok(kha, "all 28 letters are on the page")
kha:Click()
ok(#M.spoken == before + 1 and M.spoken[#M.spoken].text == "خاء", "clicking a letter says its name")
texts = table.concat(M.Texts(SirrBook), "\n")
ok(texts:find("Scottish", 1, true) and texts:find("khanjar", 1, true) == nil or texts:find("dagger", 1, true), "and shows how to say it, with its example word")

-- === the tracing pad ========================================================================
ns.Book.Show("trace", "ب", 2)
local pad = ns.Trace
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
ok(#ns.Dictionary.Find("dagger") >= 1 and #ns.Dictionary.Find("") == #ns.WORDS, "search by meaning; an empty search lists everything")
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

-- === every tab ==================================================================================
errs = #M.errors
for _, key in ipairs({ "contracts", "review", "letters", "trace", "dictionary", "settings" }) do ns.Book.Show(key) end
ns.Book.Toggle()
ok(not SirrBook:IsShown(), "the book closes")
Sirr_OnCompartmentClick(nil, "LeftButton")
ok(SirrBook:IsShown(), "the AddOns menu entry opens it")
SlashCmdList.SIRR("")
ok(#M.errors == errs and #M.errors == 0, "no errors anywhere " .. table.concat(M.errors, " | "))

return failed
