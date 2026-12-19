-- Sirr — contracts: the course. Each lesson is a contract (from whoever the language says: its
-- text.from, like Arabic's "from Zahra, the fence"). A contract teaches first (words with how they're read,
-- phrases to say, or a short conversation; a language can add its own sections before them, like
-- Arabic's letter cards), then tests you. Fulfil it and its words go into your review deck.

local _, ns = ...
local U = ns.UI
local B = ns.Book
local C = {}
ns.Contracts = C

-- === THE COURSE MAP ==================================================================

local function MapPage(page)
    if page.holder then page.holder:Hide() end
    ns.Practice.Hide()
    local h = CreateFrame("Frame", nil, page)
    h:SetAllPoints()
    page.holder = h
    local def = ns.Lang()
    local db = ns.P()
    local nextL = ns.NextLesson()
    local due = #ns.Due()

    -- the next contract, big, on the left
    local hero = U.Card(h, 330, 540)
    hero:SetPoint("TOPLEFT", 18, -18)
    local who = U.Text(hero, 15, U.FADED)
    who:SetPoint("TOPLEFT", 18, -16); who:SetWidth(296)
    -- (a lesson's title, subtitle and note may hold words of the language: its font)
    local title = U.TText(hero, 26, U.INK)
    title:SetPoint("TOPLEFT", who, "BOTTOMLEFT", 0, -8); title:SetWidth(296)
    local sub = U.TText(hero, 18, U.FADED)
    sub:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -6); sub:SetWidth(296)
    local glyph = U.TText(hero, 60, U.WINE, "CENTER")
    glyph:SetWidth(310)
    local go = U.Button(hero, "", 240, 40, nil, "main", 18)
    go:SetPoint("BOTTOM", 0, 110)
    local rev = U.Button(hero, "", 240, 34, function() B.Show("review") end)
    rev:SetPoint("TOP", go, "BOTTOM", 0, -10)
    if nextL then
        local from = def.text.from
        who:SetText(("Contract %d of %d"):format(nextL.i, #def.lessons) .. (from and "  ·  " .. from or ""))
        title:SetText(nextL.t)
        sub:SetText(nextL.sub)
        local own = def.glyph and def.glyph(nextL)
        if type(own) == "string" then
            glyph:SetText(own)
        else
            U.Target(glyph, 54)
            glyph:SetText(nextL.items[1].s or "")
        end
        go:SetLabel(db.resume[nextL.id] and "Continue the contract" or not next(db.done) and "Start the course" or "Take the contract")
        go:SetScript("OnClick", function() B.Show("lesson", nextL.id) end)
    else
        who:SetText("Every contract fulfilled")
        title:SetText(def.text.done or "You've finished the course.")
        sub:SetText("Keep your review deck going so it sticks, and replay any contract.")
        local own = def.glyph and def.glyph(nil)
        glyph:SetText(type(own) == "string" and own or "")
        go:SetLabel("Review the deck")
        go:SetScript("OnClick", function() B.Show("review") end)
    end
    rev:SetLabel(due > 0 and ("Review: " .. due .. " due") or "Review deck")
    -- the big picture under the title and subtitle (each shrinks a little, then wraps, when long)
    local top = 16 + U.Fit(who, 296) + 8 + U.Fit(title, 296) + 6 + U.Fit(sub, 296)
    local gh = glyph:GetText() ~= "" and U.Fit(glyph, 310, true) or 0
    local room = 540 - 160 - top                          -- down to the Take the contract button
    glyph:SetPoint("TOP", 0, -(top + math.max(12, (room - gh) / 2)))
    local plan = U.Text(hero, 14, U.FADED, "CENTER")
    plan:SetPoint("BOTTOM", 0, 14); plan:SetWidth(300)
    plan:SetText("A quick round or your reviews first, then one new contract.")

    -- every contract, by unit, on the right (scrolls)
    local sc = U.Scroll(h)
    sc:SetPoint("TOPLEFT", hero, "TOPRIGHT", 18, 0)
    sc:SetPoint("BOTTOMRIGHT", -18, 18)
    sc.child:SetWidth(620)
    local y = 0
    -- modules that couldn't load, by name and why
    local failed = ns.FailedLines()
    if #failed > 0 then
        local why = U.Text(sc.child, 15, U.BAD)
        why:SetPoint("TOPLEFT", 0, 0); why:SetWidth(600)
        why:SetText(table.concat(failed, "\n"))
        y = y + U.Height(why, 600) + 12
    end
    for ui, unit in ipairs(def.units) do
        local done, total = 0, 0
        for _, L in ipairs(def.lessons) do
            if L.u == ui then total = total + 1; if db.done[L.id] then done = done + 1 end end
        end
        local count = U.Text(sc.child, 15, U.FADED, "RIGHT")
        count:SetPoint("TOPRIGHT", sc.child, "TOPRIGHT", -8, -y - 8)
        count:SetText(done .. " of " .. total .. " fulfilled")
        local head = U.Text(sc.child, 22, U.WINE)
        head:SetPoint("TOPLEFT", 0, -y)
        head:SetText(("Unit %d  ·  %s"):format(ui, unit))
        local hh = U.Fit(head, 600 - 16 - U.Longest(count))
        head:SetWidth(600 - 16 - U.Longest(count))
        local line = U.Tex(sc.child, "ARTWORK", U.WINE[1], U.WINE[2], U.WINE[3], 0.6)
        line:SetPoint("TOPLEFT", 0, -y - hh - 2); line:SetSize(600, 2)
        y = y + hh + 12
        -- two a row; a row is as tall as its taller button (a long title wraps)
        local col, row = 0, {}
        local function EndRow()
            local h = 64
            for _, b in ipairs(row) do h = math.max(h, b.need) end
            for _, b in ipairs(row) do b:SetHeight(h) end
            if #row > 0 then y = y + h + 8 end
            row, col = {}, 0
        end
        for _, L in ipairs(def.lessons) do
            if L.u == ui then
                local state = db.done[L.id] and "done" or (L == nextL and "next" or "later")
                local b = U.Button(sc.child, "", 292, 64, function() B.Show("lesson", L.id) end)
                b:SetPoint("TOPLEFT", col * 302, -y)
                U.Target(b.text)
                b.text:ClearAllPoints()
                b.text:SetPoint("TOPLEFT", 10, -6); b.text:SetWidth(272)
                b.text:SetJustifyH("LEFT"); b.text:SetJustifyV("TOP")
                b.text:SetText(("Contract %d:  %s"):format(L.i, L.t))
                local s = U.Text(b, 14, state == "done" and U.OK or state == "next" and U.WINE or U.FADED)
                s:SetPoint("BOTTOMLEFT", 10, 4)
                local half = db.resume[L.id] and "Half done  ·  continue"
                s:SetText(half or state == "done" and "Fulfilled  ·  replay" or state == "next" and "Up next" or "Not started")
                b.need = math.ceil(6 + U.Fit(b.text, 272) + U.Height(s) + 6)
                if state == "next" then U.SetBorderColor(b, U.WINE, 1) end
                row[#row + 1] = b
                col = col + 1
                if col == 2 then EndRow() end
            end
        end
        EndRow()
        y = y + 16
    end
    sc:SetContentHeight(y)
end

-- === A LESSON ==========================================================================

-- Plays a phrase three times with pauses, for saying it along with the voice.
function C.Shadow(it)
    local v = ns.Voice(it)
    ns.Speech.SayAll({ v, v, v })
end

-- The cards on a lesson page are as tall as their texts (a long phrase or meaning shrinks a little,
-- then wraps): Stack puts texts top to bottom on a card and says how far down it got.
local function Stack(card, y, fs, width, gap)
    fs:ClearAllPoints()
    fs:SetPoint("TOP", card, "TOP", 0, -y)
    return y + U.Fit(fs, width) + (gap or 4)
end

-- The item's small print (its note), faded, under the meaning. -> y below it
local function NoteLine(card, it, y, w)
    if not it.note then return y end
    local n = U.Text(card, 14, U.FADED, "CENTER"); n:SetWidth(w - 20)
    n:SetText(it.note)
    return Stack(card, y, n, w - 20, 6)
end

-- A phrase to say: big, how it's read, what it means, and its formal written twin. -> card, height
local function PhraseCard(parent, it, w)
    local card = U.Card(parent, w, 200)
    local ar = U.TText(card, 34, U.INK, "CENTER"); ar:SetWidth(w - 20)
    ar:SetText(it.s)
    local tr = U.Text(card, 18, U.WINE, "CENTER"); tr:SetWidth(w - 20)
    tr:SetText(it.t)
    local m = U.Text(card, 16, U.INK, "CENTER"); m:SetWidth(w - 20)
    m:SetText(it.m)
    local y = Stack(card, 6, ar, w - 20, 2)
    y = Stack(card, y, tr, w - 20)
    y = Stack(card, y, m, w - 20, 6)
    if it.f then
        local f = U.TText(card, 24, U.FADED, "CENTER"); f:SetWidth(w - 20)
        f:SetText(ns.Lang().text.twin .. "  " .. it.f)
        y = Stack(card, y, f, w - 20, 6)
    end
    y = NoteLine(card, it, y, w)
    local hear = U.Button(card, "Hear", 80, 26, function() ns.Speech.Say(ns.Voice(it)) end)
    hear:SetPoint("BOTTOMLEFT", 10, 8)
    local shadow = U.Button(card, "Say it with me (3x)", 170, 26, function() C.Shadow(it) end)
    shadow:SetPoint("LEFT", hear, "RIGHT", 6, 0)
    return card, math.ceil(y + 8 + math.max(hear:GetHeight(), shadow:GetHeight()) + 8)
end

-- A word to read: big, how it's read, what it means, and (when the language can say) how it's
-- spelt letter by letter, room kept for it while it's hidden. -> card, height
local function WordCard(parent, it, w)
    local card = U.Card(parent, w, 200)
    local ar = U.TText(card, 38, U.INK, "CENTER"); ar:SetWidth(w - 20)
    ar:SetText(it.s)
    local tr = U.Text(card, 18, U.WINE, "CENTER"); tr:SetWidth(w - 20)
    tr:SetText(it.t)
    local m = U.Text(card, 16, U.INK, "CENTER"); m:SetWidth(w - 20)
    m:SetText(it.m)
    local y = Stack(card, 6, ar, w - 20, 2)
    y = Stack(card, y, tr, w - 20)
    y = Stack(card, y, m, w - 20, 6)
    y = NoteLine(card, it, y, w)
    local hear = U.Button(card, "Hear", 80, 26, function() ns.Speech.Say(ns.Voice(it)) end)
    hear:SetPoint("BOTTOMLEFT", 10, 8)
    -- how it's spelt, letter by letter, when the language can say (Arabic: "خ kh · ن n · ج j · ر r")
    local def = ns.Lang()
    local spelt = def.spell and def.spell(it)
    if type(spelt) == "string" and spelt ~= "" then
        local sounds = U.TText(card, 17, U.FADED, "CENTER"); sounds:SetWidth(w - 20)
        sounds:SetText(spelt)
        y = Stack(card, y, sounds, w - 20, 6)
        sounds:Hide()
        local how = U.Button(card, "Letter by letter", 150, 26, function(self)
            sounds:SetShown(not sounds:IsShown())
            self:SetLabel(sounds:IsShown() and "Hide letters" or "Letter by letter")
        end)
        how:SetPoint("LEFT", hear, "RIGHT", 6, 0)
    end
    return card, math.ceil(y + 8 + hear:GetHeight() + 8)
end

-- A line of the conversation: yours on the right. -> card, height
local function DialogueLine(parent, it, w, who)
    local card = U.Card(parent, w, 140)
    local ar = U.TText(card, 30, U.INK, "RIGHT")
    ar:SetPoint("TOPLEFT", 12, -4); ar:SetWidth(w - 24)
    ar:SetText(it.s)
    local tr = U.Text(card, 16, U.WINE)
    tr:SetWidth(w - 120)
    tr:SetText(it.t)
    local m = U.Text(card, 15, U.INK)
    m:SetWidth(w - 120)
    m:SetText((it.sp == "a" and "You: " or (who or "They") .. ": ") .. it.m)
    local y = 4 + U.Fit(ar, w - 24) + 2
    tr:SetPoint("TOPLEFT", 12, -y)
    y = y + U.Fit(tr, w - 120) + 2
    m:SetPoint("TOPLEFT", 12, -y)
    y = y + U.Fit(m, w - 120)
    local hear = U.Button(card, "Hear", 80, 26, function() ns.Speech.Say(ns.Voice(it)) end)
    hear:SetPoint("BOTTOMRIGHT", -10, 10)
    return card, math.ceil(math.max(y + 10, 4 + U.Height(ar, w - 24) + 6 + hear:GetHeight() + 10))
end

-- Cards in a grid of n a row, from y; each row as tall as its tallest card. -> y under them
local function Grid(list, make, parent, w, per, y)
    local row = {}
    local function EndRow()
        local h = 0
        for _, c in ipairs(row) do h = math.max(h, c[2]) end
        for _, c in ipairs(row) do c[1]:SetHeight(h) end
        if #row > 0 then y = y + h + 12 end
        row = {}
    end
    for i, it in ipairs(list) do
        local card, h = make(parent, it, w)
        card:SetPoint("TOPLEFT", ((i - 1) % per) * (w + 12), -y)
        row[#row + 1] = { card, h }
        if #row == per then EndRow() end
    end
    EndRow()
    return y
end

-- Earlier speaking phrases mixed into a new test, so old ones keep coming back (interleaving).
function C.Earlier(lesson, n)
    local def = ns.Lang()
    local pool = {}
    for _, L in ipairs(def.lessons) do
        if L.speak and L.i < lesson.i and ns.P().done[L.id] then
            for _, it in ipairs(L.items) do
                if it.k == "P" and def.items[it.id] == it then pool[#pool + 1] = it end
            end
        end
    end
    local out = {}
    for i, it in ipairs(ns.Shuffle(pool)) do
        if i > n then break end
        local ex = ns.Practice.Make(it)
        if ex then out[#out + 1] = ex end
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
                if kinds[1] then q[#q + 1] = ns.Practice.Make(it, kinds[1]) end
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
        if kinds[1] then q[#q + 1] = ns.Practice.Make(it, kinds[1]) end
        if (n <= 6 or it.m) and kinds[2] then q[#q + 1] = ns.Practice.Make(it, kinds[2]) end
    end
    q = ns.Shuffle(q)
    while #q > C.MAX_READ do table.remove(q) end
    return q
end

local function LessonPage(page, id)
    if page.holder then page.holder:Hide() end
    ns.Practice.Hide()
    local def = ns.Lang()
    local lesson = def.lesson[id or ""]
    if not lesson then return B.Show("contracts") end
    local h = CreateFrame("Frame", nil, page)
    h:SetAllPoints()
    page.holder = h
    local back = U.Button(h, "< All contracts", 160, 30, function() B.Show("contracts") end)
    back:SetPoint("TOPLEFT", 18, -14)
    local where = U.Text(h, 15, U.FADED)
    where:SetPoint("LEFT", back, "RIGHT", 14, 0)
    where:SetText(("Unit %d  ·  Contract %d of %d"):format(lesson.u, lesson.i, #def.lessons))

    local sc = U.Scroll(h)
    sc:SetPoint("TOPLEFT", 18, -54)
    local c = sc.child
    c:SetWidth(970)
    local title = U.TText(c, 30, U.INK)
    title:SetPoint("TOPLEFT", 0, 0); title:SetWidth(960)
    title:SetText(lesson.t)
    local y = U.Fit(title, 960) + 2
    local note = U.Text(c, 15, U.FADED)
    note:SetPoint("TOPLEFT", 0, -y)
    note:SetText(def.text.introBy)
    y = y + U.Height(note) + 6
    for _, para in ipairs(lesson.intro) do
        local p = U.TText(c, 19, U.INK)
        p:SetPoint("TOPLEFT", 10, -y); p:SetWidth(940)
        p:SetText(para)
        y = y + U.Height(p, 940) + 8
    end
    y = y + 10
    local words, lines = {}, {}
    for _, it in ipairs(lesson.items) do
        if it.k == "W" or it.k == "P" then words[#words + 1] = it
        elseif it.k == "D" then lines[#lines + 1] = it end
    end
    local function Heading(text)
        local t = U.Text(c, 22, U.WINE)
        t:SetPoint("TOPLEFT", 0, -y)
        t:SetText(text)
        y = y + U.Fit(t, 960) + 6
    end
    -- the language's own sections first (Arabic: the letters)
    local before = y
    if def.sections then
        local after = def.sections(lesson, c, y, 960)
        if type(after) == "number" and after >= y then y = after end
    end
    local hadOwn = y > before
    if #words > 0 then
        if lesson.speak then
            Heading("The phrases: hear each one, then say it with the voice")
            y = Grid(words, PhraseCard, c, 470, 2, y) + 10
        else
            Heading(hadOwn and "Words you can read now" or "Words and phrases")
            y = Grid(words, WordCard, c, 310, 3, y) + 10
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
        role:SetPoint("TOPLEFT", all, "TOPRIGHT", 10, 0)
        y = y + math.max(all:GetHeight(), role:GetHeight()) + 10
        for _, it in ipairs(lines) do
            local card, ch = DialogueLine(c, it, 780, lesson.who)
            card:SetHeight(ch)
            card:SetPoint("TOPLEFT", it.sp == "a" and 180 or 0, -y)
            y = y + ch + 10
        end
    end
    sc:SetContentHeight(y + 10)

    local saved = C.Saved(lesson)
    local start = U.Button(h, saved and "Start again" or "Start the test", saved and 160 or 220, 40, function()
        ns.P().resume[lesson.id] = nil
        C.Test(page, lesson)
    end, saved and "plain" or "main", 18)
    start:SetPoint("BOTTOMRIGHT", -24, 16)
    -- the footer: the test's buttons on the right; on the left, a note about the voice in the room
    -- that's left (it wraps), and the list above stops short of whichever is taller
    local W = 1012                                  -- the page's width
    local left = W - 24 - start:GetWidth()          -- where the right-hand part starts
    if saved then
        local cont = U.Button(h, ("Continue the test: %d of %d"):format(math.min(saved.at, #saved.ids), #saved.ids), 270, 40,
            function() C.Test(page, lesson, saved) end, "main", 18)
        cont:SetPoint("RIGHT", start, "LEFT", -10, 0)
        left = left - 10 - cont:GetWidth()
    else
        local about = U.Text(h, 15, U.FADED, "RIGHT")
        about:SetPoint("RIGHT", start, "LEFT", -14, 0)
        about:SetText(("About %d questions  ·  fulfil it for %s XP"):format(
            math.min(lesson.speak and C.MAX_SPEAK or C.MAX_READ, #lesson.items * 2), ns.P().done[lesson.id] and "8" or "25"))
        left = left - 14 - U.Longest(about)
    end
    local voice
    if lesson.speak and ns.Speech.CanSpeak() and def.text.speakNote then
        voice = def.text.speakNote
    elseif not ns.Speech.CanSpeak() then
        voice = ("No %s voice yet, so the Hear buttons stay quiet. Settings shows how to add one."):format(def.name)
    end
    local foot = 16 + start:GetHeight() + 14
    if voice then
        local v = U.Text(h, 14, U.FADED)
        v:SetJustifyV("BOTTOM")
        v:SetPoint("BOTTOMLEFT", 24, 14); v:SetWidth(left - 24 - 20)
        v:SetText(voice)
        foot = math.max(foot, 14 + U.Height(v, left - 44) + 10)
    end
    sc:SetPoint("BOTTOMRIGHT", -18, foot)
end

-- A contract test left half done (ns.P().resume[id] = { ids, kinds, at, right, extra }), if its
-- questions are all still in the course; nil otherwise.
function C.Saved(lesson)
    local r = ns.P().resume[lesson.id]
    if not r then return nil end
    local items = ns.Lang().items
    if #r.ids == 0 or #r.ids ~= #r.kinds then return nil end
    for _, id in ipairs(r.ids) do if not items[id] then return nil end end
    return r
end

-- The questions of a saved test, made again (same items and kinds, answers shuffled anew). A kind
-- that no longer fits its item (a listening question, and the voice is gone) becomes one that does.
local function Remake(saved)
    local items, list = ns.Lang().items, {}
    for i, id in ipairs(saved.ids) do
        local fits = {}
        for _, k in ipairs(ns.Practice.Kinds(items[id])) do fits[k] = true end
        local ex = ns.Practice.Make(items[id], fits[saved.kinds[i]] and saved.kinds[i] or nil)
        if not ex then return nil end
        list[#list + 1] = ex
    end
    return list
end

-- The test after a lesson, then the payout. Every answer moves the contract's bookmark on, so a
-- test closed partway (the book shut, combat) carries on where it stopped; saved: that bookmark.
function C.Test(page, lesson, saved)
    if page.holder then page.holder:Hide() end
    local list = saved and Remake(saved)
    local opts = {}
    if list then
        opts.at, opts.right, opts.extra = saved.at, tonumber(saved.right) or 0, tonumber(saved.extra) or 0
    else
        list = C.Queue(lesson)
    end
    local function Mark()
        local ids, kinds = {}, {}
        for i, ex in ipairs(ns.Practice.List() or {}) do ids[i], kinds[i] = ex.it.id, ex.kind end
        local right, extra = ns.Practice.Score()
        ns.P().resume[lesson.id] = { ids = ids, kinds = kinds, at = (ns.Practice.Progress() or 0) + 1, right = right, extra = extra }
    end
    opts.onAnswer = Mark
    opts.onDone = function(right, total)
        local db = ns.P()
        db.resume[lesson.id] = nil
        local first = not db.done[lesson.id]
        db.done[lesson.id] = true
        ns.AddToDeck(lesson)
        ns.AddXP(first and 25 or 8)
        local nextL = ns.NextLesson()
        ns.Practice.End(page, ("%d / %d"):format(right, total),
            ("Contract fulfilled.  +%d XP\n%d cards added to your review deck."):format(first and 25 or 8, #lesson.items),
            nextL and { "Next: " .. nextL.t, function() B.Show("lesson", nextL.id) end } or { "Review the deck", function() B.Show("review") end },
            { "All contracts", function() B.Show("contracts") end })
    end
    -- every question already answered (closed on the last one): straight to the payout
    if opts.at and opts.at > #list then return opts.onDone(opts.right, #list) end
    ns.Practice.Start(page, list, opts)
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
