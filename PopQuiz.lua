-- Sirr — pop quizzes: a small parchment card (SirrPopQuiz) with three cards from the deck, only
-- when you're plainly idle: on a flight path, or standing still in town (resting) for a minute.
-- Never in combat, in a dungeon, raid, battleground or arena, while casting, with an invite or a
-- ready check up, with the book open, during a cinematic, or while a flight-path game (Tides Aloft,
-- Stars Aloft) is on screen. At most once every 20 minutes (Sometimes) or 10 (Often), or Off.
-- The cards: due ones first, else the ones you know least (ns.PickCards, as a quick round), mostly
-- say-it-aloud. Answers count for the deck and XP of the quiz's language, as in the book.
-- ✕ closes it, "Not now" pauses quizzes for 30 minutes, "Open the book" opens the book. The card
-- can be dragged (its place is kept) and hides in combat. Nothing is said aloud until you press
-- something (Hear it, Check, a choice): a quiz popping up on a flight is silent. Its page-turn sound is off unless you
-- pick a loudness in the settings (three pre-made files, so no game volume is ever changed).

local _, ns = ...
local U = ns.UI
local B = ns.Book
local Q = {}
ns.Quiz = Q

local W = 340                       -- the card's width; its height follows what it shows (Flow)
local PAD = 14
local INNER = W - 2 * PAD
local HEAD = 30                     -- the dark header
local FOOT = 40                     -- the footer (Not now, Open the book)
local OPT = 32                      -- a choice's height
local LINE = 1.76                   -- the font's line height, times its size
local MOST = 420                    -- the tallest the card gets (for fitting it on the screen)
local SIZE = 0.8                    -- the card's scale next to the book's
local CARDS = 3
local XP_RIGHT = 4                  -- per right answer, as in the book
local EVERY = { sometimes = 20 * 60, often = 10 * 60 }
local PAUSE = 30 * 60               -- "Not now"
local STILL = 60                    -- in town: standing still this long
local TICK = 5
local SOUND = "Interface\\AddOns\\" .. ns.NAME .. "\\Sounds\\pageturn_%d.ogg"
Q.LOUDNESS = { [0] = "Off", "Soft", "Medium", "Loud" }
-- mostly say-it-aloud, now and then a choice
local KINDS = { "say", "say", "say", "mean", "rev" }

local card                          -- the frame
local run                           -- the quiz on it: { lang, list, at, ex, right, gained }
local last = 0                      -- when the last quiz showed
local turn = 0                      -- "both": whose turn it is
local spot, since                   -- where you stand, and since when
local ticker

local function Set() return ns.S().quiz end

-- The game's answers, read safely: a call that fails, or a hidden (secret) value, counts as nothing.
local function Plain(v)
    if issecretvalue and issecretvalue(v) then return nil end
    return v
end
local function Call(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, a, b = pcall(fn, ...)
    if ok then return Plain(a), Plain(b) end
end
local function Shown(f) return type(f) == "table" and f.IsShown and f:IsShown() and true or false end

-- === WHEN ===================================================================================
local function Where()
    local y, x = Call(UnitPosition, "player")
    if type(y) == "number" and type(x) == "number" then return ("%.1f,%.1f"):format(x, y) end
    if C_Map and C_Map.GetBestMapForUnit then
        local map = Call(C_Map.GetBestMapForUnit, "player")
        local pos = map and Call(C_Map.GetPlayerMapPosition, map, "player")
        if type(pos) == "table" and pos.GetXY then
            local ok, px, py = pcall(pos.GetXY, pos)
            if ok and type(Plain(px)) == "number" and type(Plain(py)) == "number" then return ("%d:%.4f,%.4f"):format(map, px, py) end
        end
    end
end

-- Notes where you stand (the ticker does this every 5 seconds, and every check too).
local function Sample()
    if not Call(IsResting) then spot, since = nil, nil return end
    local here = Where()
    if here ~= spot then spot, since = here, time() end
end

local function Idle()
    if Call(UnitOnTaxi, "player") then return true end
    Sample()
    return spot ~= nil and time() - since >= STILL
end

-- The languages a quiz can ask in now: installed, chosen ("both" or one), with cards in the deck.
local function Candidates()
    local want, out = Set().lang, {}
    if want ~= "both" and not ns.LANG[want] then want = "both" end
    for _, def in ipairs(ns.Langs) do
        if (want == "both" or want == def.id) and ns.DeckSize(def.id) > 0 then out[#out + 1] = def.id end
    end
    return out
end

-- In order. "hard" ones also send away a card already showing.
local CHECKS = {
    { "combat", function() return Call(UnitAffectingCombat, "player") end, true },
    { "instance", function() return Call(IsInInstance) end, true },
    { "casting", function() return Call(UnitCastingInfo, "player") or Call(UnitChannelInfo, "player") end },
    { "invite", function()
        return Call(StaticPopup_Visible, "PARTY_INVITE") or Shown(LFGDungeonReadyPopup) or Shown(ReadyCheckFrame)
    end, true },
    { "book", function() return B.IsOpen() end, true },
    { "cinematic", function() return Shown(CinematicFrame) or Shown(MovieFrame) end, true },
    { "flight game", function() return Shown(TidesAloftFrame) or Shown(StarsAloftFrame) end, true },
    { "not idle", function() return not Idle() end },
    { "nothing to ask", function() return #Candidates() == 0 end },
}

-- Why a quiz can't show now, or nil when it may.
function Q.Blocked()
    local set, now = Set(), time()
    if set.mode == "off" then return "off" end
    if now < (tonumber(set.pausedUntil) or 0) then return "paused" end
    if now - last < (EVERY[set.mode] or EVERY.sometimes) then return "too soon" end
    for _, c in ipairs(CHECKS) do
        if c[2]() then return c[1] end
    end
    return nil
end

local function Hard()
    for _, c in ipairs(CHECKS) do
        if c[3] and c[2]() then return c[1] end
    end
end

-- === THE CARD ===============================================================================
-- The card is as tall as what it shows: each part takes a row only while it's shown (Flow), so a
-- say-it-aloud card is about 190 high and a four-choice one about 330. Text rows are sized from the
-- text's own width (lines of 1.76x the font size, the font's real line height), capped at a set
-- number of lines; longer text ends in "...".
local Render, Answer, Reveal, Next

local function Within(fn)
    return function(...)
        if run then return ns.WithLang(run.lang, fn, ...) end
    end
end

-- The size on screen: like the book (fits a 4K TV; Window size changes it), a little smaller.
local function Scale()
    local sh = UIParent:GetHeight() or 768
    local s = math.max(0.6, math.min(3, sh / 820)) * math.max(0.5, math.min(2, ns.S().scale or 1)) * SIZE
    return math.max(0.2, math.min(s, sh * 0.9 / MOST))
end

local function Place()
    card:SetScale(Scale())
    card:ClearAllPoints()
    local p = Set().point
    if p then
        card:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", p[1], p[2])
    else
        card:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -60, -200)
    end
end

local function Small(parent, text, w, onClick, style, size)
    return U.Button(parent, text, w, 24, onClick, style, size or 13)
end

-- How many lines a text takes at the width (at most `most`), from its unwrapped width.
local function Lines(fs, most)
    local text = fs:GetText() or ""
    if text == "" then return 1 end
    local w = fs.GetUnboundedStringWidth and fs:GetUnboundedStringWidth() or fs:GetStringWidth() or 0
    local width = fs:GetWidth() or INNER
    if w <= width then return 1 end
    -- wrapping at word ends takes a little more room than the bare width: a bit to spare
    return math.max(1, math.min(most or 1, math.ceil(w * 1.08 / width)))
end
local function TextRow(fs) return Lines(fs, fs.most) * fs.size * LINE end

local function Text(size, color, justify, most)
    local fs = U.Text(card, size, color, justify or "CENTER")
    fs:SetWidth(INNER)
    fs.most = most or 1
    fs:SetMaxLines(fs.most)
    if fs.most == 1 then fs:SetWordWrap(false) end
    return fs
end

local function Build()
    if card then return end
    card = CreateFrame("Frame", "SirrPopQuiz", UIParent)
    card:SetSize(W, 200)
    card:SetFrameStrata("DIALOG")
    card:SetMovable(true)
    card:SetClampedToScreen(true)
    card:EnableMouse(true)
    card:Hide()
    local paper = U.Tex(card, "BACKGROUND", U.PAPER[1], U.PAPER[2], U.PAPER[3], 1)
    paper:SetAllPoints()
    U.Border(card, 0.42, 0.32, 0.19, 1, 2)

    -- the dark header: Sirr, the language's mark, which language, X. Drag it to move the card.
    local head = CreateFrame("Frame", nil, card)
    card.head = head
    head:SetPoint("TOPLEFT", 2, -2); head:SetPoint("TOPRIGHT", -2, -2)
    head:SetHeight(HEAD - 2)
    local hbg = U.Tex(head, "BACKGROUND", U.LEATHER[1], U.LEATHER[2], U.LEATHER[3], 1)
    hbg:SetAllPoints()
    head:EnableMouse(true)
    head:RegisterForDrag("LeftButton")
    head:SetScript("OnDragStart", function() card:StartMoving() end)
    head:SetScript("OnDragStop", ns.Safe(function()
        card:StopMovingOrSizing()
        local l, t = card:GetLeft(), card:GetTop()
        if type(l) == "number" and type(t) == "number" then
            Set().point = { math.floor(l + 0.5), math.floor(t + 0.5) }
            Place()
        end
    end))
    card.title = U.Text(head, 17, U.GOLD)
    card.title:SetPoint("LEFT", 10, 0); card.title:SetJustifyV("MIDDLE")
    card.title:SetText("Sirr")
    card.mark = U.Text(head, 17, U.GOLD)
    card.mark:SetPoint("LEFT", card.title, "RIGHT", 8, 0); card.mark:SetJustifyV("MIDDLE")
    card.mark:SetWidth(60); card.mark:SetWordWrap(false)
    -- the language (another one's cards when clicked, if another has any)
    card.lang = U.Button(head, "", 120, 20, function() Q.Other() end, "tab", 13)
    card.lang:SetPoint("LEFT", card.title, "RIGHT", 76, 0)
    card.lang.bg:SetVertexColor(0.22, 0.14, 0.14, 1)
    card.lang.text:SetTextColor(0.80, 0.72, 0.56)
    card.lang.text:SetWordWrap(false)
    card.close = U.Button(head, "X", 24, 20, function() card:Hide() end, "plain", 13)
    card.close:SetPoint("RIGHT", -5, 0)

    -- how far (a thin meter), "1 of 3 · the question"
    card.track = U.Tex(card, "ARTWORK", 0.90, 0.84, 0.71, 1)
    card.track:SetPoint("TOPLEFT", PAD, -(HEAD + 8)); card.track:SetSize(INNER, 4)
    card.prog = U.Tex(card, "OVERLAY", U.WINE[1], U.WINE[2], U.WINE[3], 1)
    card.prog:SetPoint("TOPLEFT", card.track, "TOPLEFT"); card.prog:SetSize(1, 4)
    card.ask = Text(13, U.FADED, "LEFT", 1)
    card.ask:SetPoint("TOPLEFT", PAD, -(HEAD + 16))
    -- the prompt: a text in the language (big, sub) or in English
    card.big = Text(22, U.INK, "CENTER", 2)
    card.english = Text(17, U.INK, "CENTER", 2)
    card.sub = Text(12, U.FADED, "CENTER", 1)
    card.hear = U.Button(card, "Hear it", 96, 22, Within(function()
        if run and run.ex then
            ns.Speech.Say(run.ex.hear or run.ex.say)
            card.hear:SetLabel("Play again")
        end
    end), "plain", 13)
    -- Check shows the answer (said aloud) and you grade yourself; or four choices
    card.shown = Text(22, U.INK, "CENTER", 2)
    card.shownSub = Text(12, U.WINE, "CENTER", 1)
    card.check = U.Button(card, "Check", 120, 28, Within(function() Reveal() end), "main", 15)
    card.yes = U.Button(card, "", 150, 28, Within(function() Answer(true) end), "main", 14)
    card.no = U.Button(card, "", 150, 28, Within(function() Answer(false) end), "plain", 14)
    card.opts = {}
    for i = 1, 4 do
        local b = U.Button(card, "", INNER, OPT, Within(function(self) Answer(self.i) end), "plain", 15)
        b.i = i
        b.text:SetWordWrap(false)
        card.opts[i] = b
    end
    -- after an answer: a line and Next
    card.feedback = Text(13, U.INK, "LEFT", 2)
    card.feedback:SetWidth(INNER - 100)
    card.next = U.Button(card, "Next", 90, 26, Within(function() Next() end), "main", 14)
    -- the end
    card.score = Text(34, U.WINE, "CENTER", 1)
    card.result = Text(14, U.INK, "CENTER", 2)
    card.done = U.Button(card, "Close", 120, 28, function() card:Hide() end, "main", 15)

    -- the footer: Not now, Open the book, and how the deck stands
    card.rule = U.Tex(card, "ARTWORK", 0.71, 0.60, 0.45, 1)
    card.rule:SetPoint("BOTTOMLEFT", PAD, FOOT - 6); card.rule:SetSize(INNER, 1)
    card.later = Small(card, "Not now", 80, function()
        Set().pausedUntil = time() + PAUSE
        card:Hide()
    end)
    card.later:SetPoint("BOTTOMLEFT", PAD, 8)
    card.book = Small(card, "Open the book", 112, function()
        local lang = run and run.lang
        card:Hide()
        if lang and ns.Lang() and ns.Lang().id ~= lang then ns.SetLang(lang) end
        B.Open("home")
    end)
    card.book:SetPoint("LEFT", card.later, "RIGHT", 6, 0)
    card.status = U.Text(card, 11, U.FADED, "RIGHT")
    card.status:SetPoint("BOTTOMRIGHT", -PAD, 6); card.status:SetWidth(INNER - 80 - 6 - 112 - 8)
    card.status:SetMaxLines(2); card.status:SetJustifyV("BOTTOM")

    card:SetScript("OnHide", function()
        run = nil
        ns.Speech.Stop()
    end)
    if UISpecialFrames then table.insert(UISpecialFrames, "SirrPopQuiz") end
end

-- Lays the shown parts out top to bottom and sets the card's height to fit them.
local function Flow()
    local y = HEAD + 16 + 13 * LINE + 6       -- under the meter and the question line
    local function Put(r, h, gap, x, point)
        if not r:IsShown() then return end
        r:ClearAllPoints()
        r:SetPoint(point or "TOP", card, "TOP", x or 0, -y)
        y = y + h + (gap or 6)
    end
    for _, r in ipairs({ card.score, card.big, card.english, card.sub }) do Put(r, TextRow(r), 4) end
    Put(card.result, TextRow(card.result))
    Put(card.hear, 22)
    Put(card.shown, TextRow(card.shown), 2)
    Put(card.shownSub, TextRow(card.shownSub))
    Put(card.check, 28, 8)
    Put(card.done, 28, 8)
    if card.yes:IsShown() then
        card.yes:ClearAllPoints(); card.yes:SetPoint("TOPLEFT", PAD, -y)
        card.no:ClearAllPoints(); card.no:SetPoint("TOPRIGHT", -PAD, -y)
        y = y + 28 + 8
    end
    for _, b in ipairs(card.opts) do Put(b, OPT, 4) end
    if card.next:IsShown() then
        y = y + 2
        card.feedback:ClearAllPoints(); card.feedback:SetPoint("TOPLEFT", PAD, -y)
        card.next:ClearAllPoints(); card.next:SetPoint("TOPRIGHT", -PAD, -y)
        y = y + math.max(26, TextRow(card.feedback)) + 6
    end
    card:SetHeight(math.floor(y + FOOT + 0.5))
end

local function HideAll()
    for _, r in ipairs({ card.big, card.english, card.sub, card.shown, card.shownSub, card.score, card.result }) do r:Hide() end
    for _, b in ipairs(card.opts) do b:Hide() end
    for _, b in ipairs({ card.hear, card.check, card.yes, card.no, card.next, card.done }) do b:Hide() end
    card.feedback:SetText("")
end

-- The header and footer: the language, and "5 due · 61% known" (rounded down, as on Home).
local function Frame()
    local def = ns.Lang()
    U.Target(card.mark)
    card.mark:SetText(def.text.mark or "")
    card.lang:SetLabel(def.name)
    card.lang:SetEnabled(#Candidates() > 1)
    local due, r = #ns.Due(), ns.Ready()
    card.status:SetText(("%d due · %d%% known"):format(due, math.floor(r.known * 100 + 1e-6)))
end

-- Shows the current card. Nothing is said aloud until you press something (Hear it, Check, a choice).
Render = function()
    HideAll()
    Frame()
    local ex = run.ex
    card.prog:SetWidth(math.max(1, INNER * (run.at - 1) / #run.list))
    card.ask:SetText(("%d of %d · %s"):format(run.at, #run.list, ex.ask or ""))
    for _, r in ipairs({ card.sub, card.shown, card.shownSub, card.feedback }) do U.Target(r) end
    if ex.big then
        -- a letter alone (no meaning) big on one line; words and phrases smaller, on up to two
        local letter = not ex.it.m
        U.Target(card.big, letter and 36 or 22)
        card.big.most = letter and 1 or 2
        card.big:SetMaxLines(card.big.most)
        card.big:SetText(ex.big); card.big:Show()
    end
    if ex.sub then card.sub:SetText(ex.sub); card.sub:Show() end
    if ex.english and not ex.big then card.english:SetText(ex.english); card.english:Show() end
    if ex.hear or ex.say then
        card.hear:SetLabel("Hear it")
        card.hear:Show()
    end
    if ex.self then
        if ex.reveal then
            card.check:Show()
        else
            card.yes:SetLabel("Sounded right"); card.no:SetLabel("Need practice")
            card.yes:Show(); card.no:Show()
        end
    else
        for i, o in ipairs(ex.opts) do
            local b = card.opts[i]
            b:SetLabel(o.text)
            U.Target(b.text, o.ar and 16 or 14, not o.ar)
            U.Mark(b, nil)
            b:SetEnabled(true)
            b:Show()
        end
    end
    Flow()
end

-- "Say it": the answer, played (you pressed Check); then you grade yourself.
Reveal = function()
    local ex = run and run.ex
    if not ex or not ex.reveal or ex.answered then return end
    local it = ex.it
    card.check:Hide()
    card.shown:SetText(it.s); card.shown:Show()
    card.shownSub:SetText(it.t or ""); card.shownSub:Show()
    ex.say = ns.Voice(it)
    card.hear:SetLabel("Play again"); card.hear:Show()
    card.yes:SetLabel("I said it right"); card.no:SetLabel("Not yet")
    card.yes:Show(); card.no:Show()
    Flow()
    ns.Speech.Say(ex.say)
end

-- An answer: a choice's number, or your own grade (true / false).
Answer = function(what)
    local ex = run and run.ex
    if not ex or ex.answered then return end
    local right
    if ex.self then
        if type(what) ~= "boolean" or (ex.reveal and not card.yes:IsShown()) then return end
        right = what
        card.yes:Hide(); card.no:Hide()
    else
        if type(what) ~= "number" or not ex.opts[what] then return end
        right = ex.opts[what].right
        for j, o in ipairs(ex.opts) do
            local b = card.opts[j]
            if o.right then U.Mark(b, "right") elseif j == what then U.Mark(b, "wrong") end
            b:SetEnabled(false)
            b:SetAlpha(1)
        end
    end
    ex.answered = true
    local it, def = ex.it, ns.Lang()
    if def.onAnswer then def.onAnswer(it, right) end
    ns.Answered(it.id, right, ex.how)
    if right then
        run.right = run.right + 1
        run.gained = run.gained + XP_RIGHT
        ns.AddXP(XP_RIGHT)
        card.feedback:SetText(ex.self and "Nice." or "Correct!")
        card.feedback:SetTextColor(U.OK[1], U.OK[2], U.OK[3])
    else
        local own = def.feedback and def.feedback(it, right)
        card.feedback:SetText(type(own) == "string" and own or ex.self and "It comes back tomorrow."
            or ("Answer: %s  ·  %s"):format(it.s or "", it.m or ""))
        card.feedback:SetTextColor(U.BAD[1], U.BAD[2], U.BAD[3])
    end
    -- (you pressed a choice: the right answer is said)
    if not ex.self and ns.Voice(it) then ns.Speech.Say(ns.Voice(it)) end
    ns.Touch()
    card.next:SetLabel(run.at < #run.list and "Next" or "Done")
    card.next:Show()
    Frame()
    Flow()
end

Next = function()
    if not (run and run.ex and run.ex.answered) then return end
    run.at = run.at + 1
    if run.at <= #run.list then
        run.ex = run.list[run.at]
        return Render()
    end
    HideAll()
    run.ex = nil
    card.prog:SetWidth(INNER)
    card.ask:SetText("Done for now")
    card.score:SetText(("%d / %d"):format(run.right, #run.list)); card.score:Show()
    card.result:SetText(("+%d XP · see you on the next flight"):format(run.gained)); card.result:Show()
    card.done:Show()
    Frame()
    Flow()
end

-- A card's exercise: mostly say-it-aloud; a language's own kinds for things without a meaning
-- (Arabic's letters). Never a building one (it needs the book's room).
local function Exercise(it)
    if it.m then
        local ex = ns.Practice.Make(it, ns.Pick(KINDS))
        if ex and not ex.build then return ex end
    end
    for _ = 1, 8 do
        local ex = ns.Practice.Make(it)
        if ex and not ex.build and (ex.self or (ex.opts and #ex.opts >= 2 and #ex.opts <= 4)) then return ex end
    end
end

local function Cards()
    local ids, how = ns.PickCards(CARDS, false)
    local items, list = ns.Lang().items, {}
    for _, id in ipairs(ids) do
        local ex = items[id] and Exercise(items[id])
        if ex then ex.how = how[id]; list[#list + 1] = ex end
    end
    return list
end

local function Sound()
    local v = math.floor(tonumber(Set().volume) or 0)
    if v < 1 then return end
    if PlaySoundFile then pcall(PlaySoundFile, SOUND:format(math.min(3, v)), "SFX") end
end
Q.Sound = Sound

-- Shows a quiz now, in the language id (or whose turn it is). False when there's nothing to ask.
function Q.Show(id)
    if not id then
        local list = Candidates()
        if #list == 0 then return false end
        turn = turn % #list + 1
        id = list[turn]
    end
    if not ns.LANG[id] then return false end
    local list = ns.WithLang(id, Cards)
    if #list == 0 then return false end
    Build()
    if card:IsShown() then card:Hide() end
    last = time()
    Place()
    run = { lang = id, list = list, at = 1, ex = list[1], right = 0, gained = 0 }
    card:Show()
    ns.WithLang(id, Render)
    Sound()
    return true
end

-- The header's language: the next language with cards, with new cards.
function Q.Other()
    if not run then return end
    local list, at = Candidates(), 0
    for i, id in ipairs(list) do if id == run.lang then at = i end end
    if #list > 1 then Q.Show(list[at % #list + 1]) end
end

-- Every 5 seconds: notes where you stand; sends a showing card away when something important
-- comes up; otherwise shows a quiz when nothing stands in the way.
function Q.Tick()
    Sample()
    if card and card:IsShown() then
        if Hard() then card:Hide() end
        return
    end
    if Q.Blocked() == nil then Q.Show() end
end

function Q.Count() return run and #run.list or 0 end
function Q.Lang() return run and run.lang end
function Q.Current() return run and run.ex end
function Q.List() return run and run.list end
function Q.Frame() return card end

ns.Listen("LOADED", function()
    last = time()           -- the first quiz comes a while after logging in, not at once
    if not ticker and C_Timer and C_Timer.NewTicker then ticker = C_Timer.NewTicker(TICK, ns.Safe(Q.Tick)) end
end)
ns.Listen("BOOK", function() if card and card:IsShown() then card:Hide() end end)
ns.On("PLAYER_REGEN_DISABLED", function() if card and card:IsShown() then card:Hide() end end)
