-- Sirr — contracts: the course. Each lesson is a contract from Zahra, a fence who trades in
-- secrets and wants you able to read them. A contract teaches first (letters with their sounds,
-- shapes and a tip; words with how they're read; or a short conversation), then tests you.
-- Fulfil it and its words go into your review deck.
-- Speaking contracts (Egyptian) and reading contracts (the script, standard Arabic) alternate.

local _, ns = ...
local U = ns.UI
local B = ns.Book
local C = {}
ns.Contracts = C

local FENCE = "Zahra"

-- === THE COURSE MAP ==================================================================

local function MapPage(page)
    if page.holder then page.holder:Hide() end
    ns.Practice.Hide()
    local h = CreateFrame("Frame", nil, page)
    h:SetAllPoints()
    page.holder = h
    local db = ns.DB()
    local nextL = ns.NextLesson()
    local due = #ns.Due()

    -- the next contract, big, on the left
    local hero = U.Card(h, 330, 540)
    hero:SetPoint("TOPLEFT", 18, -18)
    local who = U.Text(hero, 15, U.FADED)
    who:SetPoint("TOPLEFT", 18, -16); who:SetWidth(296)
    local title = U.Text(hero, 26, U.INK)
    title:SetPoint("TOPLEFT", who, "BOTTOMLEFT", 0, -8); title:SetWidth(296)
    local sub = U.Text(hero, 18, U.FADED)
    sub:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -6); sub:SetWidth(296)
    local glyph = U.Text(hero, 60, U.WINE, "CENTER")
    glyph:SetPoint("TOP", 0, -200); glyph:SetWidth(310)
    local go = U.Button(hero, "", 240, 40, nil, "main", 18)
    go:SetPoint("BOTTOM", 0, 110)
    local rev = U.Button(hero, "", 240, 34, function() B.Show("review", "today") end)
    rev:SetPoint("TOP", go, "BOTTOM", 0, -10)
    if nextL then
        who:SetText(("Contract %d of %d  ·  from %s, the fence"):format(nextL.i, #ns.LESSONS, FENCE))
        title:SetText(nextL.t)
        sub:SetText(nextL.sub)
        local big = {}
        for _, c in ipairs(nextL.letters) do big[#big + 1] = ns.ALONE[c] end
        if #big > 0 then
            local rtl = {}
            for i = #big, 1, -1 do rtl[#rtl + 1] = big[i] end
            glyph:SetText(table.concat(rtl, "  "))
        else
            glyph:SetText(nextL.items[1].s)
            glyph:SetFont(ns.FONT, 54, "")
        end
        go:SetLabel(not next(db.done) and "Start the course" or due > 0 and "Today's session" or "Take the contract")
        go:SetScript("OnClick", function()
            if due > 0 then B.Show("review", "today") else B.Show("lesson", nextL.id) end
        end)
    else
        who:SetText("Every contract fulfilled")
        title:SetText("You can read the secret script.")
        sub:SetText("Keep your review deck going so it sticks, and replay any contract.")
        glyph:SetText(ns.UI_AR["مَبْرُوك"] or "")
        go:SetLabel("Review the deck")
        go:SetScript("OnClick", function() B.Show("review") end)
    end
    rev:SetLabel(due > 0 and ("Today's reviews: " .. math.min(due, ns.TODAY_REVIEWS)) or "Review deck")
    local plan = U.Text(hero, 14, U.FADED, "CENTER")
    plan:SetPoint("BOTTOM", 0, 14); plan:SetWidth(300)
    plan:SetText("About 20 minutes a day: your reviews first, then one new contract.")

    -- every contract, by unit, on the right (scrolls)
    local sc = U.Scroll(h)
    sc:SetPoint("TOPLEFT", hero, "TOPRIGHT", 18, 0)
    sc:SetPoint("BOTTOMRIGHT", -18, 18)
    sc.child:SetWidth(620)
    local y = 0
    for ui, unit in ipairs(ns.UNITS) do
        local done, total = 0, 0
        for _, L in ipairs(ns.LESSONS) do
            if L.u == ui then total = total + 1; if db.done[L.id] then done = done + 1 end end
        end
        local head = U.Text(sc.child, 22, U.WINE)
        head:SetPoint("TOPLEFT", 0, -y)
        head:SetText(("Unit %d  ·  %s"):format(ui, unit))
        local count = U.Text(sc.child, 15, U.FADED, "RIGHT")
        count:SetPoint("TOPRIGHT", sc.child, "TOPRIGHT", -8, -y - 6)
        count:SetText(done .. " of " .. total .. " fulfilled")
        local line = U.Tex(sc.child, "ARTWORK", U.WINE[1], U.WINE[2], U.WINE[3], 0.6)
        line:SetPoint("TOPLEFT", 0, -y - 32); line:SetSize(600, 2)
        y = y + 42
        local col = 0
        for _, L in ipairs(ns.LESSONS) do
            if L.u == ui then
                local state = db.done[L.id] and "done" or (L == nextL and "next" or "later")
                local b = U.Button(sc.child, "", 292, 64, function() B.Show("lesson", L.id) end)
                b:SetPoint("TOPLEFT", col * 302, -y)
                b.text:ClearAllPoints()
                b.text:SetPoint("TOPLEFT", 10, -8); b.text:SetPoint("RIGHT", -10, 0)
                b.text:SetJustifyH("LEFT")
                b.text:SetText(("Contract %d:  %s"):format(L.i, L.t))
                local s = U.Text(b, 14, state == "done" and U.OK or state == "next" and U.WINE or U.FADED)
                s:SetPoint("BOTTOMLEFT", 10, 8)
                s:SetText(state == "done" and "Fulfilled  ·  replay" or state == "next" and "Up next" or "Not started")
                if state == "next" then U.SetBorderColor(b, U.WINE, 1) end
                col = col + 1
                if col == 2 then col = 0; y = y + 72 end
            end
        end
        if col == 1 then y = y + 72 end
        y = y + 16
    end
    sc:SetContentHeight(y)
end

-- === A LESSON ==========================================================================

-- How a word sounds, letter by letter: "خ kh · ن n · ج j · ر r".
function C.Sounds(it)
    local parts = {}
    for _, ch in ipairs(ns.Chars(ns.Bare(it.a))) do
        local L = ns.LETTER[ch]
        local E = ns.EXTRA[ch]
        local shown = ns.ALONE[ch]
        if L then parts[#parts + 1] = shown .. " " .. L.t
        elseif E then parts[#parts + 1] = shown .. " " .. E.t
        end
    end
    return table.concat(parts, "  ·  ")
end

local LETTER_CARD_H = 420
local function LetterCard(parent, L, w)
    local card = U.Card(parent, w, LETTER_CARD_H)
    local big = U.Text(card, 64, U.WINE, "CENTER")
    big:SetPoint("TOP", 0, 0); big:SetWidth(w - 20)
    big:SetText(L.cs)
    local name = U.Text(card, 17, U.INK, "CENTER")
    name:SetPoint("TOP", 0, -112); name:SetWidth(w - 20)
    name:SetText(("%s  ·  %s  ·  sounds like  %s"):format(L.name, L.ns, L.t))
    -- its four shapes, right to left like the script
    local labels = { "alone", "start", "middle", "end" }
    local cell = (w - 24) / 4
    for i = 1, 4 do
        local f = U.Text(card, 32, U.INK, "CENTER")
        f:SetPoint("TOPRIGHT", -12 - (i - 1) * cell, -146); f:SetWidth(cell)
        f:SetText(L.forms[i])
        local l = U.Text(card, 12, U.FADED, "CENTER")
        l:SetPoint("TOPRIGHT", -12 - (i - 1) * cell, -206); l:SetWidth(cell)
        l:SetText(labels[i])
    end
    local tip = U.Text(card, 15, U.INK)
    tip:SetPoint("TOPLEFT", 12, -236); tip:SetWidth(w - 24)
    tip:SetText(L.tip)
    local hear = U.Button(card, "Hear it", 100, 28, function() ns.Speech.Say(L.n) end)
    hear:SetPoint("BOTTOMLEFT", 12, 10)
    local trace = U.Button(card, "Trace it", 100, 28, function() B.Show("trace", L.c, 1) end)
    trace:SetPoint("LEFT", hear, "RIGHT", 8, 0)
    return card
end

-- Plays a phrase three times with pauses, for saying it along with the voice.
function C.Shadow(it)
    local v = ns.Voice(it)
    ns.Speech.SayAll({ v, v, v })
end

local PHRASE_CARD_H = 230
local function PhraseCard(parent, it, w)
    local card = U.Card(parent, w, PHRASE_CARD_H)
    local ar = U.Text(card, 34, U.INK, "CENTER")
    ar:SetPoint("TOP", 0, 0); ar:SetWidth(w - 20)
    ar:SetText(it.s)
    local tr = U.Text(card, 18, U.WINE, "CENTER")
    tr:SetPoint("TOP", 0, -64); tr:SetWidth(w - 20)
    tr:SetText(it.t)
    local m = U.Text(card, 16, U.INK, "CENTER")
    m:SetPoint("TOP", 0, -92); m:SetWidth(w - 20)
    m:SetText(it.m)
    if it.f then
        local f = U.Text(card, 24, U.FADED, "CENTER")
        f:SetPoint("TOP", 0, -118); f:SetWidth(w - 20)
        f:SetText("Written:  " .. it.f)
    end
    local hear = U.Button(card, "Hear", 80, 26, function() ns.Speech.Say(ns.Voice(it)) end)
    hear:SetPoint("BOTTOMLEFT", 10, 8)
    local shadow = U.Button(card, "Say it with me (3x)", 170, 26, function() C.Shadow(it) end)
    shadow:SetPoint("LEFT", hear, "RIGHT", 6, 0)
    return card
end

local WORD_CARD_H = 230
local function WordCard(parent, it, w)
    local card = U.Card(parent, w, WORD_CARD_H)
    local ar = U.Text(card, 38, U.INK, "CENTER")
    ar:SetPoint("TOP", 0, 0); ar:SetWidth(w - 20)
    ar:SetText(it.s)
    local tr = U.Text(card, 18, U.WINE, "CENTER")
    tr:SetPoint("TOP", 0, -70); tr:SetWidth(w - 20)
    tr:SetText(it.t)
    local m = U.Text(card, 16, U.INK, "CENTER")
    m:SetPoint("TOP", 0, -100); m:SetWidth(w - 20)
    m:SetText(it.m)
    local sounds = U.Text(card, 17, U.FADED, "CENTER")
    sounds:SetPoint("TOP", 0, -130); sounds:SetWidth(w - 20)
    sounds:SetText(C.Sounds(it))
    sounds:Hide()
    local hear = U.Button(card, "Hear", 80, 26, function() ns.Speech.Say(ns.Voice(it)) end)
    hear:SetPoint("BOTTOMLEFT", 10, 8)
    local how = U.Button(card, "Letter by letter", 150, 26, function(self)
        sounds:SetShown(not sounds:IsShown())
        self:SetLabel(sounds:IsShown() and "Hide letters" or "Letter by letter")
    end)
    how:SetPoint("LEFT", hear, "RIGHT", 6, 0)
    return card
end

local function DialogueLine(parent, it, w, who)
    local card = U.Card(parent, w, 140)
    local ar = U.Text(card, 30, U.INK, "RIGHT")
    ar:SetPoint("TOPLEFT", 12, 0); ar:SetWidth(w - 24)
    ar:SetText(it.s)
    local tr = U.Text(card, 16, U.WINE)
    tr:SetPoint("TOPLEFT", 12, -62); tr:SetWidth(w - 120)
    tr:SetText(it.t)
    local m = U.Text(card, 15, U.INK)
    m:SetPoint("TOPLEFT", 12, -92); m:SetWidth(w - 120)
    m:SetText((it.sp == "a" and "You: " or (who or "They") .. ": ") .. it.m)
    local hear = U.Button(card, "Hear", 80, 26, function() ns.Speech.Say(ns.Voice(it)) end)
    hear:SetPoint("BOTTOMRIGHT", -10, 10)
    return card
end

-- Earlier speaking phrases mixed into a new test, so old ones keep coming back (interleaving).
function C.Earlier(lesson, n)
    local pool = {}
    for _, L in ipairs(ns.LESSONS) do
        if L.speak and L.i < lesson.i and ns.DB().done[L.id] then
            for _, it in ipairs(L.items) do
                if it.k == "P" and ns.ITEMS[it.id] == it then pool[#pool + 1] = it end
            end
        end
    end
    local out = {}
    for i, it in ipairs(ns.Shuffle(pool)) do
        if i > n then break end
        out[#out + 1] = ns.Practice.Make(it)
    end
    return out
end

C.MAX_SPEAK, C.MAX_READ = 14, 12

-- Exercises for a lesson: each item once or twice (about twelve), plus, in speaking contracts,
-- three earlier phrases.
function C.Queue(lesson)
    local q = {}
    local n = #lesson.items
    if lesson.speak then
        for _, it in ipairs(lesson.items) do
            if it.k == "P" or (it.k == "D" and it.sp == "a") then
                local kinds = ns.Shuffle(ns.Practice.Kinds(it))
                q[#q + 1] = ns.Practice.Make(it, kinds[1])
                if kinds[2] and kinds[2] ~= kinds[1] then q[#q + 1] = ns.Practice.Make(it, kinds[2]) end
            end
        end
        q = ns.Shuffle(q)
        local old = C.Earlier(lesson, 3)
        while #q > C.MAX_SPEAK - #old do table.remove(q) end
        for _, ex in ipairs(old) do table.insert(q, math.random(#q + 1), ex) end
        return q
    end
    for _, it in ipairs(lesson.items) do
        local kinds = ns.Shuffle(ns.Practice.Kinds(it))
        q[#q + 1] = ns.Practice.Make(it, kinds[1])
        if (n <= 6 or it.k ~= "L") and kinds[2] then q[#q + 1] = ns.Practice.Make(it, kinds[2]) end
    end
    q = ns.Shuffle(q)
    while #q > C.MAX_READ do table.remove(q) end
    return q
end

local function LessonPage(page, id)
    if page.holder then page.holder:Hide() end
    ns.Practice.Hide()
    local lesson = ns.LESSON[id]
    if not lesson then return B.Show("contracts") end
    local h = CreateFrame("Frame", nil, page)
    h:SetAllPoints()
    page.holder = h
    local back = U.Button(h, "< All contracts", 160, 30, function() B.Show("contracts") end)
    back:SetPoint("TOPLEFT", 18, -14)
    local where = U.Text(h, 15, U.FADED)
    where:SetPoint("LEFT", back, "RIGHT", 14, 0)
    where:SetText(("Unit %d  ·  Contract %d of %d"):format(lesson.u, lesson.i, #ns.LESSONS))

    local sc = U.Scroll(h)
    sc:SetPoint("TOPLEFT", 18, -54)
    sc:SetPoint("BOTTOMRIGHT", -18, 70)
    local c = sc.child
    c:SetWidth(970)
    local title = U.Text(c, 30, U.INK)
    title:SetPoint("TOPLEFT", 0, 0); title:SetWidth(960)
    title:SetText(lesson.t)
    local note = U.Text(c, 15, U.FADED)
    note:SetPoint("TOPLEFT", 0, -56)
    note:SetText(FENCE .. " slides a note across the table:")
    local y = 88
    for _, para in ipairs(lesson.intro) do
        local p = U.Text(c, 19, U.INK)
        p:SetPoint("TOPLEFT", 10, -y); p:SetWidth(940)
        p:SetText(para)
        y = y + (p:GetStringHeight() or 40) + 14
    end
    y = y + 10
    local letters, words, lines = {}, {}, {}
    for _, it in ipairs(lesson.items) do
        if it.k == "L" then letters[#letters + 1] = it
        elseif it.k == "W" or it.k == "P" then words[#words + 1] = it
        else lines[#lines + 1] = it end
    end
    local function Heading(text)
        local t = U.Text(c, 22, U.WINE)
        t:SetPoint("TOPLEFT", 0, -y)
        t:SetText(text)
        y = y + 36
    end
    if #letters > 0 then
        Heading("The letters")
        for i, it in ipairs(letters) do
            local card = LetterCard(c, ns.LETTER[it.c], 310)
            card:SetPoint("TOPLEFT", ((i - 1) % 3) * 322, -y - math.floor((i - 1) / 3) * (LETTER_CARD_H + 12))
        end
        y = y + math.ceil(#letters / 3) * (LETTER_CARD_H + 12) + 10
    end
    if #words > 0 then
        if lesson.speak then
            Heading("The phrases: hear each one, then say it with the voice")
            for i, it in ipairs(words) do
                local card = PhraseCard(c, it, 470)
                card:SetPoint("TOPLEFT", ((i - 1) % 2) * 482, -y - math.floor((i - 1) / 2) * (PHRASE_CARD_H + 12))
            end
            y = y + math.ceil(#words / 2) * (PHRASE_CARD_H + 12) + 10
        else
            Heading(#letters > 0 and "Words you can read now" or "Words and phrases")
            for i, it in ipairs(words) do
                local card = WordCard(c, it, 310)
                card:SetPoint("TOPLEFT", ((i - 1) % 3) * 322, -y - math.floor((i - 1) / 3) * (WORD_CARD_H + 12))
            end
            y = y + math.ceil(#words / 3) * (WORD_CARD_H + 12) + 10
        end
    end
    if #lines > 0 then
        Heading("The conversation")
        local all = U.Button(c, "Hear the whole conversation", 280, 30, function()
            local texts = {}
            for _, it in ipairs(lines) do texts[#texts + 1] = ns.Voice(it) end
            ns.Speech.SayAll(texts)
        end)
        all:SetPoint("TOPLEFT", 0, -y)
        local role = U.Button(c, "Role-play: you answer " .. (lesson.who or "them"), 300, 30, function() C.RolePlay(page, lesson) end)
        role:SetPoint("LEFT", all, "RIGHT", 10, 0)
        y = y + 40
        for _, it in ipairs(lines) do
            local card = DialogueLine(c, it, 780, lesson.who)
            card:SetPoint("TOPLEFT", it.sp == "a" and 180 or 0, -y)
            y = y + 150
        end
    end
    sc:SetContentHeight(y + 10)

    local start = U.Button(h, "Start the test", 220, 40, function() C.Test(page, lesson) end, "main", 18)
    start:SetPoint("BOTTOMRIGHT", -24, 16)
    local about = U.Text(h, 15, U.FADED, "RIGHT")
    about:SetPoint("RIGHT", start, "LEFT", -14, 0)
    about:SetText(("About %d questions  ·  fulfil it for %s XP"):format(
        math.min(lesson.speak and C.MAX_SPEAK or C.MAX_READ, #lesson.items * 2), ns.DB().done[lesson.id] and "8" or "25"))
    if lesson.speak and ns.Speech.CanSpeak() then
        local v = U.Text(h, 14, U.FADED)
        v:SetPoint("BOTTOMLEFT", 24, 14); v:SetWidth(460)
        v:SetText("The game's voice reads Arabic the formal way. Where it differs from Egyptian (jīm is said g, as in go), trust the transliteration.")
    end
    if not ns.Speech.CanSpeak() then
        local v = U.Text(h, 14, U.FADED)
        v:SetPoint("BOTTOMLEFT", 24, 22); v:SetWidth(520)
        v:SetText("No Arabic voice yet, so the Hear buttons stay quiet. Settings shows how to add one.")
    end
end

-- The test after a lesson, then the payout.
function C.Test(page, lesson)
    if page.holder then page.holder:Hide() end
    ns.Practice.Start(page, C.Queue(lesson), {
        onDone = function(right, total)
            local db = ns.DB()
            local first = not db.done[lesson.id]
            db.done[lesson.id] = true
            ns.AddToDeck(lesson)
            ns.AddXP(first and 25 or 8)
            local nextL = ns.NextLesson()
            ns.Practice.End(page, ("%d / %d"):format(right, total),
                ("Contract fulfilled.  +%d XP\n%d cards added to your review deck."):format(first and 25 or 8, #lesson.items),
                nextL and { "Next: " .. nextL.t, function() B.Show("lesson", nextL.id) end } or { "Review the deck", function() B.Show("review") end },
                { "All contracts", function() B.Show("contracts") end })
        end,
    })
end

-- Role-play: the conversation in order; at each of your lines you pick what you say back.
function C.RolePlay(page, lesson)
    local list = {}
    for _, it in ipairs(lesson.items) do
        if it.k == "D" and it.ps then list[#list + 1] = ns.Practice.Make(it, "reply") end
    end
    if #list == 0 then return end
    if page.holder then page.holder:Hide() end
    ns.Practice.Start(page, list, {
        noRetry = true,
        onDone = function(right, total)
            ns.Practice.End(page, ("%d / %d"):format(right, total), "Now try it out loud: play the conversation and say your lines before the voice does.",
                { "Back to the contract", function() B.Show("lesson", lesson.id) end },
                { "All contracts", function() B.Show("contracts") end })
        end,
    })
end

B.AddPage("contracts", "Contracts", MapPage, 10)
B.AddPage("lesson", nil, LessonPage)
