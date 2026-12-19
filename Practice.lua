-- Sirr — practice: the exercises after each lesson, and in the review deck.
-- Kinds of exercise (as in the web course):
--   letters: which sound does this letter make, which letter did you hear, which letter is this joined shape
--   words:   what does it mean, how do you say it in Arabic, which one did you hear, how is it read,
--            spell it letter by letter, put the words in order
--   speaking (Egyptian phrases), mostly recall rather than recognition:
--            say:    see the English, say the Arabic out loud, then check and grade yourself
--            shadow: say it along with the voice, then alone, and grade yourself
--            reply:  someone says a line from the conversation; pick what you say back
--            twin:   pick the formal, written way of saying an Egyptian phrase
-- "Heard" exercises (and shadowing) only come up when the game has an Arabic voice.

local _, ns = ...
local U = ns.UI
local P = {}
ns.Practice = P

-- === MAKING EXERCISES ================================================================

function P.Kinds(it)
    local listen = ns.Speech.CanSpeak()
    if it.k == "L" then
        local k = { "sound", "shape" }
        if listen then k[#k + 1] = "hearL" end
        return k
    end
    if it.speak then
        local k = { "say", "say", "mean", "rev" }
        if listen then k[#k + 1] = "shadow"; k[#k + 1] = "listen" end
        if it.ps then k[#k + 1] = "reply"; k[#k + 1] = "reply" end
        if it.fa and #P.Formal() >= 4 then k[#k + 1] = "twin" end
        if it.wt then k[#k + 1] = "buildW" end
        return k
    end
    local k = { "mean", "rev", "translit" }
    if listen then k[#k + 1] = "listen" end
    if it.lt then k[#k + 1] = "buildL" end
    if it.wt then k[#k + 1] = "buildW"; k[#k + 1] = "buildW" end
    return k
end

-- Up to three wrong answers: other words from the same lesson first, then anything.
local function Others(it, key)
    local out, seen = {}, { [key(it)] = true }
    local lesson = ns.LESSON[it.lesson]
    local pool = {}
    for _, x in ipairs(ns.Shuffle(lesson and lesson.items or {})) do if x.k ~= "L" then pool[#pool + 1] = x end end
    for _, x in ipairs(ns.Shuffle(ns.WORDS)) do pool[#pool + 1] = x end
    for _, x in ipairs(pool) do
        if #out >= 3 then break end
        local k = key(x)
        if not seen[k] then seen[k] = true; out[#out + 1] = x end
    end
    return out
end

-- Every phrase that has a formal written twin (wrong answers for "twin" questions).
local formal
function P.Formal()
    if not formal then
        formal = {}
        for _, x in ipairs(ns.WORDS) do if x.fa then formal[#formal + 1] = x end end
    end
    return formal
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
    local out, seen = {}, { [ns.Key(it.a)] = true }
    local lesson = ns.LESSON[it.lesson]
    local pool = {}
    for _, x in ipairs(ns.Shuffle(lesson and lesson.items or {})) do
        if x.k == "D" and x.sp == "a" then pool[#pool + 1] = x end
    end
    for _, x in ipairs(ns.Shuffle(lesson and lesson.items or {})) do if x.k == "P" then pool[#pool + 1] = x end end
    for _, x in ipairs(ns.Shuffle(ns.WORDS)) do if x.speak then pool[#pool + 1] = x end end
    for _, x in ipairs(pool) do
        if #out >= 3 then break end
        local k = ns.Key(x.a)
        if not seen[k] then seen[k] = true; out[#out + 1] = x end
    end
    return out
end

local function LetterOthers(L)
    local out = {}
    for _, x in ipairs(ns.Shuffle(ns.LETTERS)) do
        if x ~= L and #out < 3 then out[#out + 1] = x end
    end
    return out
end

function P.Make(it, kind)
    kind = kind or ns.Pick(P.Kinds(it))
    local ex = { it = it, kind = kind }
    if it.k == "L" then
        local L = ns.LETTER[it.c]
        local opts = ns.Shuffle({ L, unpack(LetterOthers(L)) })
        if kind == "sound" then
            ex.ask = "Which sound does this letter make?"
            ex.big = L.forms[math.random(4)]
            ex.opts = {}
            for _, o in ipairs(opts) do ex.opts[#ex.opts + 1] = { text = o.t .. "  ·  " .. o.name, right = o == L } end
        elseif kind == "hearL" then
            ex.ask = "Listen. Which letter is it?"
            ex.say = L.n
            ex.opts = {}
            for _, o in ipairs(opts) do ex.opts[#ex.opts + 1] = { text = o.cs, ar = true, right = o == L } end
        else
            ex.ask = "Which letter is this joined shape?"
            ex.big = L.j and L.forms[1 + math.random(3)] or L.forms[2 + math.random(2)]
            ex.opts = {}
            for _, o in ipairs(opts) do ex.opts[#ex.opts + 1] = { text = o.cs, ar = true, right = o == L } end
        end
        return ex
    end
    if kind == "say" then
        ex.ask = "Say it in Egyptian Arabic, out loud. Then check."
        ex.english = it.m
        ex.self, ex.reveal = true, true
        return ex
    elseif kind == "shadow" then
        ex.ask = "Say it along with the voice, then once more on your own."
        ex.big, ex.size = it.s, 44
        ex.sub = it.t .. "  ·  " .. it.m
        ex.say = ns.Voice(it)
        ex.self = true
        return ex
    elseif kind == "reply" then
        local lesson = ns.LESSON[it.lesson]
        ex.ask = ("%s says this. What do you say back?"):format(lesson and lesson.who or "They")
        ex.big, ex.size = it.ps, 40
        ex.sub = it.pt .. "  ·  " .. it.pm
        ex.say = it.pa
        ex.opts = {}
        for _, o in ipairs(ns.Shuffle({ it, unpack(ReplyOthers(it)) })) do
            ex.opts[#ex.opts + 1] = { text = o.s, ar = true, size = 26, right = o == it }
        end
        return ex
    elseif kind == "twin" then
        ex.ask = "That's how people say it. Which is the formal, written way?"
        ex.big, ex.size = it.s, 44
        ex.sub = it.t .. "  ·  " .. it.m
        ex.hear = ns.Voice(it)
        ex.opts = {}
        for _, o in ipairs(ns.Shuffle({ it, unpack(TwinOthers(it)) })) do
            ex.opts[#ex.opts + 1] = { text = o.f, ar = true, size = 26, right = o == it }
        end
        return ex
    end
    if kind == "mean" then
        ex.ask = "What does this mean?"
        ex.big, ex.hear = it.s, ns.Voice(it)
        ex.opts = {}
        for _, o in ipairs(ns.Shuffle({ it, unpack(Others(it, function(x) return x.m end)) })) do
            ex.opts[#ex.opts + 1] = { text = o.m, right = o == it }
        end
    elseif kind == "rev" then
        ex.ask = "How do you say this in Arabic?"
        ex.english = it.m
        ex.opts = {}
        for _, o in ipairs(ns.Shuffle({ it, unpack(Others(it, function(x) return ns.Key(x.a) end)) })) do
            ex.opts[#ex.opts + 1] = { text = o.s, ar = true, right = o == it }
        end
    elseif kind == "listen" then
        ex.ask = "Listen. Which one did you hear?"
        ex.say = ns.Voice(it)
        ex.opts = {}
        for _, o in ipairs(ns.Shuffle({ it, unpack(Others(it, function(x) return ns.Key(x.a) end)) })) do
            ex.opts[#ex.opts + 1] = { text = o.s, ar = true, right = o == it }
        end
    elseif kind == "translit" then
        ex.ask = "How is this read?"
        ex.big = it.s
        ex.opts = {}
        for _, o in ipairs(ns.Shuffle({ it, unpack(Others(it, function(x) return x.t end)) })) do
            ex.opts[#ex.opts + 1] = { text = o.t, right = o == it }
        end
    elseif kind == "buildL" then
        ex.ask = ('Spell it letter by letter: "%s" (%s)'):format(it.m, it.t)
        ex.build = { answer = it.lta, shown = it.lt }
    else
        ex.ask = ('Put the words in order: "%s"'):format(it.m)
        ex.build = { answer = it.wta, shown = it.wt }
    end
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

local function Build(parent)
    ui = CreateFrame("Frame", nil, parent)
    ui:SetSize(760, 560)
    local paper = U.Tex(ui, "BACKGROUND", 0.98, 0.94, 0.85, 1)
    paper:SetAllPoints()
    U.Border(ui, U.INK[1], U.INK[2], U.INK[3], 0.25)
    ui.track = U.Tex(ui, "ARTWORK", U.INK[1], U.INK[2], U.INK[3], 0.12)
    ui.track:SetPoint("TOPLEFT", 24, -22); ui.track:SetPoint("TOPRIGHT", -24, -22); ui.track:SetHeight(8)
    ui.prog = U.Tex(ui, "OVERLAY", U.WINE[1], U.WINE[2], U.WINE[3], 1)
    ui.prog:SetPoint("LEFT", ui.track, "LEFT"); ui.prog:SetHeight(8)
    ui.ask = U.Text(ui, 20, U.INK)
    ui.ask:SetPoint("TOPLEFT", 24, -44); ui.ask:SetPoint("RIGHT", -24, 0)
    ui.big = U.Text(ui, 64, U.INK, "CENTER")
    ui.big:SetPoint("TOP", 0, -90); ui.big:SetWidth(700)
    ui.english = U.Text(ui, 30, U.INK, "CENTER")
    ui.english:SetPoint("TOP", 0, -110); ui.english:SetWidth(700)
    ui.sub = U.Text(ui, 18, U.FADED, "CENTER")
    ui.sub:SetPoint("TOP", 0, -172); ui.sub:SetWidth(700)
    ui.shown = U.Text(ui, 40, U.INK, "CENTER")
    ui.shown:SetPoint("TOP", 0, -172); ui.shown:SetWidth(700)
    ui.shownSub = U.Text(ui, 18, U.WINE, "CENTER")
    ui.shownSub:SetPoint("TOP", 0, -240); ui.shownSub:SetWidth(700)
    ui.reveal = U.Button(ui, "Check", 180, 40, function() P.Reveal() end, "main", 18)
    ui.reveal:SetPoint("TOP", 0, -250)
    ui.yes = U.Button(ui, "", 230, 44, function() P.Grade(true) end, "main", 18)
    ui.yes:SetPoint("TOP", -125, -350)
    ui.no = U.Button(ui, "", 230, 44, function() P.Grade(false) end, "plain", 18)
    ui.no:SetPoint("TOP", 125, -350)
    ui.hear = U.Button(ui, "Hear it", 140, 34, function() if run and run.ex then ns.Speech.Say(run.ex.hear or run.ex.say) end end)
    ui.hear:SetPoint("TOP", 0, -204)
    ui.opts = {}
    for i = 1, 4 do
        local b = U.Button(ui, "", 340, 62, function(self) P.Choose(self.i) end, "plain", 22)
        b.i = i
        b:SetPoint("TOPLEFT", (i % 2 == 1) and 30 or 390, -254 - math.floor((i - 1) / 2) * 74)
        ui.opts[i] = b
    end
    -- building: the answer so far (right to left), the tiles, undo and check
    ui.answer = U.Text(ui, 40, U.INK, "CENTER")
    ui.answer:SetPoint("TOP", 0, -110); ui.answer:SetWidth(700)
    ui.answerLine = U.Tex(ui, "ARTWORK", U.INK[1], U.INK[2], U.INK[3], 0.3)
    ui.answerLine:SetPoint("TOP", 0, -176); ui.answerLine:SetSize(600, 2)
    ui.tiles = {}
    for i = 1, 8 do
        local b = U.Button(ui, "", 78, 56, function(self) P.Tile(self.i) end, "plain", 30)
        b.i = i
        ui.tiles[i] = b
    end
    ui.undo = U.Button(ui, "Undo", 120, 34, function() P.Undo() end)
    ui.undo:SetPoint("TOPLEFT", 230, -330)
    ui.check = U.Button(ui, "Check", 160, 34, function() P.Check() end, "main")
    ui.check:SetPoint("LEFT", ui.undo, "RIGHT", 12, 0)
    ui.feedback = U.Text(ui, 20, U.INK)
    ui.feedback:SetPoint("BOTTOMLEFT", 30, 34); ui.feedback:SetPoint("RIGHT", -230, 0)
    ui.feedback:SetJustifyV("BOTTOM")
    ui.continue = U.Button(ui, "Continue", 170, 40, function() P.Next() end, "main", 18)
    ui.continue:SetPoint("BOTTOMRIGHT", -30, 24)
    -- the end
    ui.score = U.Text(ui, 56, U.WINE, "CENTER")
    ui.score:SetPoint("TOP", 0, -120); ui.score:SetWidth(700)
    ui.result = U.Text(ui, 20, U.INK, "CENTER")
    ui.result:SetPoint("TOP", ui.score, "BOTTOM", 0, -16); ui.result:SetWidth(680)
    ui.done1 = U.Button(ui, "", 260, 40, nil, "main", 18)
    ui.done1:SetPoint("TOP", ui.result, "BOTTOM", -140, -30)
    ui.done2 = U.Button(ui, "", 260, 40, nil, "plain", 18)
    ui.done2:SetPoint("TOP", ui.result, "BOTTOM", 140, -30)
end

local function HideAll()
    for _, r in ipairs({ ui.big, ui.english, ui.answer, ui.answerLine, ui.score, ui.result, ui.sub, ui.shown, ui.shownSub }) do r:Hide() end
    for _, b in ipairs(ui.opts) do b:Hide() end
    for _, b in ipairs(ui.tiles) do b:Hide() end
    for _, b in ipairs({ ui.hear, ui.undo, ui.check, ui.continue, ui.done1, ui.done2, ui.reveal, ui.yes, ui.no }) do b:Hide() end
    ui.hear:ClearAllPoints()
    ui.hear:SetPoint("TOP", 0, -214)
    ui.feedback:SetText("")
end

local function ShowAnswerSoFar()
    local ex = run.ex
    local parts = {}
    for i = #ex.picked, 1, -1 do parts[#parts + 1] = ex.build.shown[ex.picked[i]] end -- right to left
    ui.answer:SetText(table.concat(parts, " "))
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
    if ex.big then ui.big:SetFont(ns.FONT, ex.size or 64, ""); ui.big:SetText(ex.big); ui.big:Show() end
    if ex.sub then ui.sub:SetText(ex.sub); ui.sub:Show() end
    if ex.english then ui.english:SetText(ex.english); ui.english:Show() end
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
        local n = #ex.build.tiles
        local wide = ex.kind == "buildW"            -- whole words: wider tiles, up to four a row
        local w, gap, per = wide and 170 or 78, wide and 180 or 86, wide and 4 or 8
        for i, slot in ipairs(ex.build.tiles) do
            local b = ui.tiles[i]
            b.slot = slot
            b:SetLabel(ex.build.shown[slot])
            b:SetWidth(w)
            b:ClearAllPoints()
            local row, col = math.floor((i - 1) / per), (i - 1) % per
            local inRow = math.min(per, n - row * per)
            b:SetPoint("TOPLEFT", (760 - inRow * gap) / 2 + col * gap, -200 - row * 64)
            b:Show()
        end
        local rows = math.ceil(n / per)
        ui.undo:ClearAllPoints()
        ui.undo:SetPoint("TOPLEFT", 230, -216 - rows * 64)
        ui.undo:Show(); ui.check:Show()
        ShowAnswerSoFar()
    else
        for i, o in ipairs(ex.opts) do
            local b = ui.opts[i]
            b:SetLabel(o.text)
            b.text:SetFont(ns.FONT, o.size or (o.ar and 32 or 20), "")
            U.Mark(b, nil)
            b:SetEnabled(true)
            b:Show()
        end
    end
    if ex.say then ns.Speech.Say(ex.say) end
end

local function Finish(right)
    local ex = run.ex
    ex.answered = true
    local it = ex.it
    if it.k == "L" then ns.LetterScore(it.c, right) end
    if run.onAnswer then run.onAnswer(ex, right) end
    if right then
        run.right = run.right + 1
        ui.feedback:SetText(ex.self and "Nice. It comes back later and later." or "Correct!")
        ui.feedback:SetTextColor(U.OK[1], U.OK[2], U.OK[3])
    else
        if run.extra < 6 and not run.noRetry then
            run.extra = run.extra + 1
            run.list[#run.list + 1] = P.Make(it)   -- try it again later
        end
        if it.k == "L" then
            local L = ns.LETTER[it.c]
            ui.feedback:SetText(("It's %s  %s  (%s)"):format(L.cs, L.name, L.t))
        else
            ui.feedback:SetText(ex.self and "It comes back again in this round, and tomorrow."
                or ("Answer: %s  ·  %s  ·  %s"):format(it.s, it.t, it.m))
        end
        ui.feedback:SetTextColor(U.BAD[1], U.BAD[2], U.BAD[3])
    end
    if it.k ~= "L" then
        if not ex.self then ns.Speech.Say(ns.Voice(it)) end
    elseif not right then
        ns.Speech.Say(ns.LETTER[it.c].n)
    end
    ns.Touch()
    ui.continue:Show()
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
    ui.shownSub:SetText(it.f and (it.t .. "     Written: " .. it.f) or it.t); ui.shownSub:Show()
    ex.say = ns.Voice(it)
    ui.hear:SetLabel("Play again")
    ui.hear:ClearAllPoints()
    ui.hear:SetPoint("TOP", 0, -290)
    ui.hear:Show()
    ui.yes:SetLabel("I said it right"); ui.no:SetLabel("Not yet")
    ui.yes:Show(); ui.no:Show()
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

-- Starts a run of exercises on a page. opts: onDone(right, total), onAnswer(ex, right), noRetry.
function P.Start(page, list, opts)
    if not ui then Build(page) end
    ui:SetParent(page)
    ui:ClearAllPoints()
    ui:SetPoint("TOP", page, "TOP", 0, -20)
    ui:Show()
    run = { list = list, at = 1, right = 0, extra = 0, onDone = opts.onDone, onAnswer = opts.onAnswer, noRetry = opts.noRetry }
    run.ex = list[1]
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
        if spec then
            b:SetLabel(spec[1])
            b:SetScript("OnClick", spec[2])
            b:Show()
        end
    end
end

function P.Hide() if ui then ui:Hide() end; run = nil end
function P.Current() return run and run.ex end
function P.Frame() return ui end
