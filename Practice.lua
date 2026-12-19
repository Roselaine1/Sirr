-- Sirr — practice: the exercises after each lesson, and in the review deck.
-- The core's kinds work for any language (as in the web course):
--   words:   what does it mean (mean), how do you say it (rev), which one did you hear (listen),
--            put the words in order (buildW)
--   speaking, mostly recall rather than recognition:
--            say:    see the English, say it out loud, then check and grade yourself
--            shadow: say it along with the voice, then alone, and grade yourself
--            reply:  someone says a line from the conversation; pick what you say back
--            twin:   pick the formal, written way of saying a spoken phrase (when the course has them)
-- A language adds its own kinds (def.kinds: Arabic's letters, reading and spelling).
-- "Heard" exercises (and shadowing) only come up when the game has a voice for the language.

local _, ns = ...
local U = ns.UI
local P = {}
ns.Practice = P

-- === MAKING EXERCISES ================================================================

-- The kinds that fit an item: the core's (for anything with a meaning), then the language's.
function P.Kinds(it)
    local def = ns.Lang()
    local listen = ns.Speech.CanSpeak()
    local k = {}
    if it.m then
        if it.speak then
            k = { "say", "say", "mean", "rev" }
            if listen then k[#k + 1] = "shadow"; k[#k + 1] = "listen" end
            if it.ps then k[#k + 1] = "reply"; k[#k + 1] = "reply" end
            if it.fa and #P.Formal() >= 4 then k[#k + 1] = "twin" end
            if it.wt then k[#k + 1] = "buildW" end
        else
            k = { "mean", "rev" }
            if listen then k[#k + 1] = "listen" end
            if it.wt then k[#k + 1] = "buildW"; k[#k + 1] = "buildW" end
        end
    end
    if def and def.kinds then
        local names = {}
        for name in pairs(def.kinds) do names[#names + 1] = name end
        table.sort(names)
        for _, name in ipairs(names) do
            local kind = def.kinds[name]
            if kind.applies(it) then
                for _ = 1, math.floor(kind.weight + 0.5) do k[#k + 1] = name end
            end
        end
    end
    return k
end

-- Up to three wrong answers: other words from the same lesson first, then anything.
-- key(x) says when two would look the same. Languages' own kinds use it too.
function P.Others(it, key)
    local def = ns.Lang()
    local out, seen = {}, { [key(it)] = true }
    local lesson = def and def.lesson[it.lesson]
    local pool = {}
    for _, x in ipairs(ns.Shuffle(lesson and lesson.items or {})) do if x.m then pool[#pool + 1] = x end end
    for _, x in ipairs(ns.Shuffle(def and def.words or {})) do pool[#pool + 1] = x end
    for _, x in ipairs(pool) do
        if #out >= 3 then break end
        local k = key(x)
        if not seen[k] then seen[k] = true; out[#out + 1] = x end
    end
    return out
end
local Others = P.Others

-- Every phrase of the current language that has a formal written twin (wrong answers for "twin").
local formal = setmetatable({}, { __mode = "k" })
function P.Formal()
    local def = ns.Lang()
    if not def then return {} end
    if not formal[def] then
        local list = {}
        for _, x in ipairs(def.words) do if x.fa then list[#list + 1] = x end end
        formal[def] = list
    end
    return formal[def]
end

local function TwinOthers(it)
    local out, seen = {}, { [it.fa] = true }
    for _, x in ipairs(ns.Shuffle(P.Formal())) do
        if #out >= 3 then break end
        if not seen[x.fa] then seen[x.fa] = true; out[#out + 1] = x end
    end
    return out
end

-- Wrong replies: your other lines and phrases, from this lesson first.
local function ReplyOthers(it)
    local def = ns.Lang()
    local out, seen = {}, { [ns.Key(it.a)] = true }
    local lesson = def.lesson[it.lesson]
    local pool = {}
    for _, x in ipairs(ns.Shuffle(lesson and lesson.items or {})) do
        if x.k == "D" and x.sp == "a" then pool[#pool + 1] = x end
    end
    for _, x in ipairs(ns.Shuffle(lesson and lesson.items or {})) do if x.k == "P" then pool[#pool + 1] = x end end
    for _, x in ipairs(ns.Shuffle(def.words)) do if x.speak then pool[#pool + 1] = x end end
    for _, x in ipairs(pool) do
        if #out >= 3 then break end
        local k = ns.Key(x.a)
        if not seen[k] then seen[k] = true; out[#out + 1] = x end
    end
    return out
end

-- The core's kinds: kind name = function(it, ex, def) that fills the exercise. ns.CORE_KINDS
-- (Registry.lua, the names a module can't take) lists exactly these; the tests check it.
local KINDS = {}
P.KINDS = KINDS

-- The kinds whose card may show a picture: the English meaning is already the question there.
P.PIC_KINDS = { say = true, rev = true, buildW = true }

P.SAY_CHECK = "Say it out loud, then check."

-- The line under a checked "say it" answer: how it's said (and its written twin); on a task card
-- also the meaning, which the card kept back until now. (The pop quiz leaves the twin out: noTwin.)
function P.ShownSub(ex, noTwin)
    local it = ex.it
    local line = it.f and not noTwin and (it.t .. "     " .. ns.Lang().text.twin .. " " .. it.f) or (it.t or "")
    if ex.task and it.m then line = line .. "  ·  " .. it.m end
    return line
end

KINDS.say = function(it, ex, def)
    if it.task then
        -- the task is the question (the pop quiz shows it in its own row: ex.task); the meaning
        -- would give the answer away, so it shows only after Check, with the answer
        ex.task = it.task
        ex.ask = it.task .. " " .. P.SAY_CHECK
    else
        ex.ask = ("Say it in %s, out loud. Then check."):format(it.speak and def.text.spoken or def.name)
        ex.english = it.m
    end
    ex.self, ex.reveal = true, true
end
KINDS.shadow = function(it, ex)
    ex.ask = "Say it along with the voice, then once more on your own."
    ex.big, ex.size = it.s, 44
    ex.sub = it.t .. "  ·  " .. it.m
    ex.say = ns.Voice(it)
    ex.self = true
end
KINDS.reply = function(it, ex, def)
    local lesson = def.lesson[it.lesson]
    ex.ask = ("%s says this. What do you say back?"):format(lesson and lesson.who or "They")
    ex.big, ex.size = it.ps, 40
    ex.sub = it.pt .. "  ·  " .. it.pm
    ex.say = it.pa
    ex.opts = {}
    for _, o in ipairs(ns.Shuffle({ it, unpack(ReplyOthers(it)) })) do
        ex.opts[#ex.opts + 1] = { text = o.s, ar = true, size = 26, right = o == it }
    end
end
KINDS.twin = function(it, ex)
    ex.ask = ns.Lang().text.twinAsk
    ex.big, ex.size = it.s, 44
    ex.sub = it.t .. "  ·  " .. it.m
    ex.hear = ns.Voice(it)
    ex.opts = {}
    for _, o in ipairs(ns.Shuffle({ it, unpack(TwinOthers(it)) })) do
        ex.opts[#ex.opts + 1] = { text = o.f, ar = true, size = 26, right = o == it }
    end
end
KINDS.mean = function(it, ex)
    ex.ask = "What does this mean?"
    ex.big, ex.hear = it.s, ns.Voice(it)
    ex.opts = {}
    for _, o in ipairs(ns.Shuffle({ it, unpack(Others(it, function(x) return x.m end)) })) do
        ex.opts[#ex.opts + 1] = { text = o.m, right = o == it }
    end
end
KINDS.rev = function(it, ex, def)
    ex.ask = ("How do you say this in %s?"):format(def.name)
    ex.english = it.m
    ex.opts = {}
    for _, o in ipairs(ns.Shuffle({ it, unpack(Others(it, function(x) return ns.Key(x.a) end)) })) do
        ex.opts[#ex.opts + 1] = { text = o.s, ar = true, right = o == it }
    end
end
KINDS.listen = function(it, ex)
    ex.ask = "Listen. Which one did you hear?"
    ex.say = ns.Voice(it)
    ex.opts = {}
    for _, o in ipairs(ns.Shuffle({ it, unpack(Others(it, function(x) return ns.Key(x.a) end)) })) do
        ex.opts[#ex.opts + 1] = { text = o.s, ar = true, right = o == it }
    end
end
KINDS.buildW = function(it, ex)
    ex.ask = ('Put the words in order: "%s"'):format(it.m)
    ex.build = { answer = it.wta, shown = it.wt, wide = true }
end

-- An exercise for an item (of the kind asked, or a random one that fits). Nil when none fits.
function P.Make(it, kind)
    local def = ns.Lang()
    if not kind then
        local kinds = P.Kinds(it)
        if #kinds == 0 then return nil end
        kind = ns.Pick(kinds)
    end
    local ex = { it = it, kind = kind }
    local own = def and def.kinds and def.kinds[kind]
    if own then
        own.make(it, ex)
        if not (ex.opts or ex.build or ex.self) then
            -- the language couldn't make it: a plain meaning question, or a self-graded card
            if it.m then return P.Make(it, "mean") end
            ex.self, ex.ask, ex.english = true, ex.ask or "Do you know this one?", ex.english or ""
        end
    elseif KINDS[kind] and it.m then
        KINDS[kind](it, ex, def)
    elseif it.m then
        return P.Make(it, "mean")   -- a kind nobody makes (an old saved bookmark): a meaning question
    else
        return nil
    end
    if P.PIC_KINDS[ex.kind] then ex.pic = ns.Picture(it) end
    if ex.build then
        local order = {}
        for i = 1, #ex.build.answer do order[i] = i end
        ex.build.tiles = ns.Shuffle(order)
    end
    return ex
end

-- === SHOWING THEM =====================================================================

local ui
local run   -- { list, at, right, extra, onDone, onAnswer }

local UW, UH = 760, 540     -- the exercise card (taller when a wrong answer's line needs it)
local TW = 700              -- its texts' width
local FW = UW - 30 - 230    -- the line after an answer, beside Continue
local ROOM = 720 - 134 - 14 - 16 - 4   -- below the card's top on a book page (UI.lua: book 720, page from 134 to 14 from its edges)
local PIC = 180             -- a picture on the card (say, rev, buildW: Practice.PIC_KINDS)

local function Build(parent)
    ui = CreateFrame("Frame", nil, parent)
    ui:SetSize(UW, UH)
    local paper = U.Tex(ui, "BACKGROUND", 0.98, 0.94, 0.85, 1)
    paper:SetAllPoints()
    U.Border(ui, U.INK[1], U.INK[2], U.INK[3], 0.25)
    ui.track = U.Tex(ui, "ARTWORK", U.INK[1], U.INK[2], U.INK[3], 0.12)
    ui.track:SetPoint("TOPLEFT", 24, -22); ui.track:SetPoint("TOPRIGHT", -24, -22); ui.track:SetHeight(8)
    ui.prog = U.Tex(ui, "OVERLAY", U.WINE[1], U.WINE[2], U.WINE[3], 1)
    ui.prog:SetPoint("LEFT", ui.track, "LEFT"); ui.prog:SetHeight(8)
    ui.ask = U.Text(ui, 20, U.INK)
    ui.ask:SetPoint("TOPLEFT", 24, -38); ui.ask:SetWidth(UW - 48)
    -- (the rest is placed top to bottom by Flow, each as tall as its text; the picture first)
    ui.pic = U.Picture(ui, PIC)
    ui.big = U.Text(ui, 64, U.INK, "CENTER"); ui.big:SetWidth(TW)
    ui.english = U.Text(ui, 30, U.INK, "CENTER"); ui.english:SetWidth(TW)
    ui.sub = U.Text(ui, 18, U.FADED, "CENTER"); ui.sub:SetWidth(TW)
    ui.shown = U.Text(ui, 40, U.INK, "CENTER"); ui.shown:SetWidth(TW)
    ui.shownSub = U.Text(ui, 18, U.WINE, "CENTER"); ui.shownSub:SetWidth(TW)
    ui.shownNote = U.Text(ui, 14, U.FADED, "CENTER"); ui.shownNote:SetWidth(TW)
    ui.reveal = U.Button(ui, "Check", 180, 40, function() P.Reveal() end, "main", 18)
    ui.yes = U.Button(ui, "", 230, 44, function() P.Grade(true) end, "main", 18)
    ui.no = U.Button(ui, "", 230, 44, function() P.Grade(false) end, "plain", 18)
    ui.hear = U.Button(ui, "Hear it", 140, 34, function() if run and run.ex then ns.Speech.Say(run.ex.hear or run.ex.say) end end)
    ui.opts = {}
    for i = 1, 4 do
        local b = U.Button(ui, "", 340, 62, function(self) P.Choose(self.i) end, "plain", 22)
        b.i = i
        ui.opts[i] = b
    end
    -- building: the answer so far (right to left), the tiles, undo and check
    ui.answer = U.Text(ui, 40, U.INK, "CENTER"); ui.answer:SetWidth(TW)
    ui.answerLine = U.Tex(ui, "ARTWORK", U.INK[1], U.INK[2], U.INK[3], 0.3)
    ui.answerLine:SetSize(600, 2)
    ui.tiles = {}
    for i = 1, 8 do
        local b = U.Button(ui, "", 78, 56, function(self) P.Tile(self.i) end, "plain", 30)
        b.i = i
        ui.tiles[i] = b
    end
    ui.undo = U.Button(ui, "Undo", 120, 34, function() P.Undo() end)
    ui.check = U.Button(ui, "Check", 160, 34, function() P.Check() end, "main")
    ui.check:SetPoint("LEFT", ui.undo, "RIGHT", 12, 0)
    ui.feedback = U.Text(ui, 20, U.INK)
    ui.feedback:SetWidth(FW)
    ui.continue = U.Button(ui, "Continue", 170, 40, function() P.Next() end, "main", 18)
    ui.continue:SetPoint("BOTTOMRIGHT", -30, 24)
    -- the end
    ui.score = U.Text(ui, 56, U.WINE, "CENTER")
    ui.score:SetPoint("TOP", 0, -100); ui.score:SetWidth(TW)
    ui.result = U.Text(ui, 20, U.INK, "CENTER")
    ui.result:SetPoint("TOP", ui.score, "BOTTOM", 0, -12); ui.result:SetWidth(680)
    ui.done1 = U.Button(ui, "", 300, 40, nil, "main", 18)
    ui.done1:SetPoint("TOPRIGHT", ui.result, "BOTTOM", -8, -26)
    ui.done2 = U.Button(ui, "", 300, 40, nil, "plain", 18)
    ui.done2:SetPoint("TOPLEFT", ui.result, "BOTTOM", 8, -26)
end

-- Places what's shown top to bottom, each part as tall as its text (texts shrink a little to fit,
-- then wrap), so nothing overlaps whatever its length.
-- The card's height: its own, or taller for what it shows (and the line after an answer: need),
-- drawn smaller if it would then leave the page. Never cut short.
local function Size(need)
    local h = math.max(UH, math.ceil((ui.flowEnd or 0) + 80), math.ceil(need or 0))
    ui:SetHeight(h)
    ui:SetScale(h > ROOM and ROOM / h or 1)
    return h
end

local function Flow()
    local ex = run and run.ex
    local y = 38 + U.Fit(ui.ask, UW - 48) + 8
    local function Put(r, h, gap)
        if not r:IsShown() then return end
        r:ClearAllPoints()
        r:SetPoint("TOP", ui, "TOP", 0, -y)
        y = y + h + (gap or 10)
    end
    local function TextRow(fs) return fs:IsShown() and U.Fit(fs, TW, fs ~= ui.sub and fs ~= ui.shownSub) or 0 end
    Put(ui.pic, PIC, 12)
    Put(ui.big, TextRow(ui.big), 4)
    Put(ui.english, TextRow(ui.english), 4)
    Put(ui.sub, TextRow(ui.sub), 12)
    if ex and ex.build then
        local ah = math.max(U.Fit(ui.answer, TW, true), 40 * U.LINE)
        Put(ui.answer, ah, 4)
        ui.answerLine:ClearAllPoints(); ui.answerLine:SetPoint("TOP", ui, "TOP", 0, -y)
        y = y + 18
        -- the tiles, centred, rows as tall as their tallest tile
        local n = #ex.build.tiles
        local wide = ex.build.wide                  -- whole words: wider tiles, up to four a row
        local w, gap, per = wide and 170 or 78, wide and 180 or 86, wide and 4 or 8
        local row, rowH = 0, 0
        for i = 1, n do
            local b = ui.tiles[i]
            local col = (i - 1) % per
            if col == 0 and i > 1 then y = y + rowH + 8; rowH = 0; row = row + 1 end
            local inRow = math.min(per, n - row * per)
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", (UW - inRow * gap) / 2 + col * gap, -y)
            -- (a row's tiles line up at the top; the row is as tall as its tallest)
            rowH = math.max(rowH, b:GetHeight())
            if w ~= b:GetWidth() then b:SetWidth(w); b:Fit() end
        end
        y = y + rowH + 16
        ui.undo:ClearAllPoints()
        ui.undo:SetPoint("TOPLEFT", (UW - 292) / 2, -y)
        y = y + ui.undo:GetHeight() + 10
    end
    Put(ui.hear, ui.hear:GetHeight(), 12)
    Put(ui.shown, TextRow(ui.shown), 2)
    Put(ui.shownSub, TextRow(ui.shownSub), ui.shownNote:IsShown() and 4 or 12)
    Put(ui.shownNote, ui.shownNote:IsShown() and U.Fit(ui.shownNote, TW) or 0, 12)
    Put(ui.reveal, ui.reveal:GetHeight(), 12)
    if ui.yes:IsShown() then
        ui.yes:ClearAllPoints(); ui.yes:SetPoint("TOPRIGHT", ui, "TOP", -10, -y)
        ui.no:ClearAllPoints(); ui.no:SetPoint("TOPLEFT", ui, "TOP", 10, -y)
        y = y + math.max(ui.yes:GetHeight(), ui.no:GetHeight()) + 12
    end
    -- the choices: two a row, each row as tall as its taller choice; one a row, full width, when a
    -- choice's text doesn't fit half the width on one line (long phrases: Arabic never wraps there)
    local shown = {}
    for _, b in ipairs(ui.opts) do if b:IsShown() then shown[#shown + 1] = b end end
    local w, per = 340, 2
    for _, b in ipairs(shown) do b.minH = 62; b:SetWidth(340); b:Fit() end
    for _, b in ipairs(shown) do if U.Lines(b.text, 340 - 12) > 1 then w, per = TW, 1 end end
    for i, b in ipairs(shown) do
        if w ~= 340 then b.minH = 46; b:SetWidth(w); b:Fit() end   -- (one a row: lower rows)
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", (UW - TW) / 2 + ((i - 1) % per) * 360, -y)
        if i % per == 0 or i == #shown then
            local h = b:GetHeight()
            if per == 2 and i % 2 == 0 then h = math.max(h, shown[i - 1]:GetHeight()) end
            y = y + h + (per == 2 and 12 or 6)
        end
    end
    ui.flowEnd = y
    Size()
end

local function HideAll()
    for _, r in ipairs({ ui.big, ui.english, ui.answer, ui.answerLine, ui.score, ui.result, ui.sub, ui.shown, ui.shownSub, ui.shownNote }) do r:Hide() end
    for _, b in ipairs(ui.opts) do b:Hide() end
    for _, b in ipairs(ui.tiles) do b:Hide() end
    for _, b in ipairs({ ui.hear, ui.undo, ui.check, ui.continue, ui.done1, ui.done2, ui.reveal, ui.yes, ui.no }) do b:Hide() end
    ui.pic:Set(nil)
    ui.feedback:SetText("")
    ui.flowEnd = nil
    ui:SetHeight(UH); ui:SetScale(1)    -- (back to its own size after a long answer or a picture grew it)
end

local function ShowAnswerSoFar()
    local ex = run.ex
    local parts = {}
    for i = #ex.picked, 1, -1 do parts[#parts + 1] = ex.build.shown[ex.picked[i]] end -- right to left
    ui.answer:SetText(table.concat(parts, " "))
    if ui.flowEnd then Flow() end
    for i, b in ipairs(ui.tiles) do
        local used = false
        for _, p in ipairs(ex.picked) do if p == b.slot then used = true end end
        b:SetEnabled(not ex.answered and not used)
    end
end

local function Render()
    HideAll()
    local ex = run.ex
    ui.prog:SetWidth(math.max(1, (ui.track:GetWidth() or 712) * (run.at - 1) / #run.list))
    ui.ask:SetText(ex.ask)
    for _, r in ipairs({ ui.sub, ui.shown, ui.shownSub, ui.answer, ui.feedback }) do U.Target(r) end
    if ex.big then U.Target(ui.big, ex.size or 64); ui.big:SetText(ex.big); ui.big:Show() end
    if ex.sub then ui.sub:SetText(ex.sub); ui.sub:Show() end
    if ex.english then ui.english:SetText(ex.english); ui.english:Show() end
    ui.pic:Set(ex.pic)
    if ex.hear or ex.say then
        ui.hear:SetLabel(ex.say and "Play again" or "Hear it")
        ui.hear:Show()
    end
    if ex.self then
        if ex.reveal then
            ui.reveal:Show()
        else
            ui.yes:SetLabel("Sounded right"); ui.no:SetLabel("Need more practice")
            ui.yes:Show(); ui.no:Show()
        end
    elseif ex.build then
        ex.picked = {}
        ui.answer:Show(); ui.answerLine:Show()
        local w = ex.build.wide and 170 or 78       -- whole words: wider tiles
        for i, slot in ipairs(ex.build.tiles) do
            local b = ui.tiles[i]
            b.slot = slot
            U.Target(b.text, 30)
            b:SetWidth(w)
            b:SetLabel(ex.build.shown[slot])
            b:Show()
        end
        ui.undo:Show(); ui.check:Show()
        ShowAnswerSoFar()
    else
        for i, o in ipairs(ex.opts) do
            local b = ui.opts[i]
            U.Target(b.text, o.size or (o.ar and 32 or 20), not o.ar)
            b:SetLabel(o.text)
            U.Mark(b, nil)
            b:SetEnabled(true)
            b:Show()
        end
    end
    Flow()
    if ex.say then ns.Speech.Say(ex.say) end
end

local function Finish(right)
    local ex = run.ex
    ex.answered = true
    local it = ex.it
    local def = ns.Lang()
    if def and def.onAnswer then def.onAnswer(it, right) end
    if right then
        run.right = run.right + 1
        ui.feedback:SetText(ex.self and "Nice. It comes back later and later." or "Correct!")
        ui.feedback:SetTextColor(U.OK[1], U.OK[2], U.OK[3])
    else
        local again = run.extra < 6 and not run.noRetry and P.Make(it)
        if again then
            run.extra = run.extra + 1
            run.list[#run.list + 1] = again   -- try it again later
        end
        local own = def and def.feedback and def.feedback(it, right)
        ui.feedback:SetText(type(own) == "string" and own or ex.self and "It comes back again in this round, and tomorrow."
            or ("Answer: %s  ·  %s  ·  %s"):format(it.s or "", it.t or "", it.m or ""))
        if it.note then ui.feedback:SetText(ui.feedback:GetText() .. "\n" .. it.note) end
        ui.feedback:SetTextColor(U.BAD[1], U.BAD[2], U.BAD[3])
    end
    -- (at the bottom, beside Continue; higher up only if it would reach what's above it)
    local fh = U.Fit(ui.feedback, FW)
    local top = (ui.flowEnd or 0) + 4
    if top + fh > UH - 10 then fh = U.Fit(ui.feedback, FW, true) end
    -- still too long (a sentence-long reply under four rows of choices): the card grows to hold it,
    -- and draws a little smaller if it would then leave the page (Size). Never cut short.
    local h = Size(top + fh + 10)
    ui.feedback:ClearAllPoints()
    ui.feedback:SetPoint("TOPLEFT", 30, -math.max(top, h - 30 - fh))
    if not ex.self and ns.Voice(it) then ns.Speech.Say(ns.Voice(it)) end
    ns.Touch()
    ui.continue:Show()
    -- last, so the run's own handler sees the score and any retry added (a contract's bookmark)
    if run.onAnswer then run.onAnswer(ex, right) end
end

function P.Choose(i)
    local ex = run and run.ex
    if not ex or ex.answered or ex.build or not ex.opts then return end
    for j, o in ipairs(ex.opts) do
        local b = ui.opts[j]
        if o.right then U.Mark(b, "right") elseif j == i then U.Mark(b, "wrong") end
        b:SetEnabled(false)
        b:SetAlpha(1)
    end
    Finish(ex.opts[i].right)
end

-- "Say it": show the answer and play it, then you grade yourself.
function P.Reveal()
    local ex = run and run.ex
    if not ex or not ex.reveal or ex.answered then return end
    local it = ex.it
    ui.reveal:Hide()
    ui.shown:SetText(it.s); ui.shown:Show()
    ui.shownSub:SetText(P.ShownSub(ex)); ui.shownSub:Show()
    if it.note then ui.shownNote:SetText(it.note); ui.shownNote:Show() end
    ex.say = ns.Voice(it)
    ui.hear:SetLabel("Play again")
    ui.hear:Show()
    ui.yes:SetLabel("I said it right"); ui.no:SetLabel("Not yet")
    ui.yes:Show(); ui.no:Show()
    Flow()
    ns.Speech.Say(ex.say)
end

-- Your own grade for a "say it" or "shadow" exercise.
function P.Grade(right)
    local ex = run and run.ex
    if not ex or not ex.self or ex.answered or (ex.reveal and not ui.yes:IsShown()) then return end
    ui.yes:Hide(); ui.no:Hide()
    Finish(right)
end

function P.Tile(i)
    local ex = run and run.ex
    if not ex or ex.answered or not ex.build then return end
    table.insert(ex.picked, ui.tiles[i].slot)
    ShowAnswerSoFar()
end

function P.Undo()
    local ex = run and run.ex
    if not ex or ex.answered or not ex.build then return end
    table.remove(ex.picked)
    ShowAnswerSoFar()
end

function P.Check()
    local ex = run and run.ex
    if not ex or ex.answered or not ex.build or #ex.picked == 0 then return end
    local right = #ex.picked == #ex.build.answer
    for i, slot in ipairs(ex.picked) do
        if ex.build.answer[slot] ~= ex.build.answer[i] then right = false end
    end
    ui.check:Hide(); ui.undo:Hide()
    ui.answer:SetTextColor((right and U.OK or U.BAD)[1], (right and U.OK or U.BAD)[2], (right and U.OK or U.BAD)[3])
    ShowAnswerSoFar()
    Finish(right)
end

function P.Next()
    if not run then return end
    run.at = run.at + 1
    if run.at > #run.list then
        local r = run
        run = nil
        r.onDone(r.right, #r.list, r)
        return
    end
    run.ex = run.list[run.at]
    ui.answer:SetTextColor(U.INK[1], U.INK[2], U.INK[3])
    Render()
end

-- Starts a run of exercises on a page. opts: onDone(right, total), onAnswer(ex, right), noRetry,
-- and to carry on a run left half done: at (the question to start at), right, extra.
function P.Start(page, list, opts)
    if not ui then Build(page) end
    ui:SetParent(page)
    ui:ClearAllPoints()
    ui:SetPoint("TOP", page, "TOP", 0, -16)
    ui:Show()
    run = { list = list, at = opts.at or 1, right = opts.right or 0, extra = opts.extra or 0,
        onDone = opts.onDone, onAnswer = opts.onAnswer, noRetry = opts.noRetry }
    run.ex = list[run.at]
    Render()
end

-- The end card: a score, a line, and up to two buttons { label, fn }.
function P.End(page, score, line, b1, b2)
    if not ui then Build(page) end
    ui:SetParent(page)
    ui:Show()
    HideAll()
    ui.ask:SetText("")
    ui.prog:SetWidth(math.max(1, ui.track:GetWidth() or 712))
    ui.score:SetText(score); ui.score:Show()
    ui.result:SetText(line); ui.result:Show()
    for i, spec in ipairs({ b1, b2 }) do
        local b = i == 1 and ui.done1 or ui.done2
        U.Target(b.text, 18)     -- "Next: <a lesson's title>"
        if spec then
            b:SetLabel(spec[1])
            b:SetScript("OnClick", spec[2])
            b:Show()
        end
    end
end

function P.Hide() if ui then ui:Hide() end; run = nil end
function P.Current() return run and run.ex end
-- The question being asked (1 for the first), the run's questions so far (retries included),
-- the right answers so far, and the retries added.
function P.Progress() return run and run.at end
function P.List() return run and run.list end
function P.Score() if run then return run.right, run.extra end end
function P.Frame() return ui end
