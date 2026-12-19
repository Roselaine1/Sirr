-- Sirr — the core: saved progress, the review deck's schedule, XP, and events.
--
-- Everything is reached with buttons: the minimap button opens the book (right-click: settings),
-- and so does the game's AddOns menu entry. /sirr opens it too, but never as the only way.

local addonName, ns = ...
ns.NAME = addonName
ns.FONT = "Interface\\AddOns\\" .. addonName .. "\\Fonts\\SirrNaskh.ttf"

-- === EVENTS ==========================================================================
local events = CreateFrame("Frame")
local handlers = {}
function ns.On(event, fn)
    if not handlers[event] then
        handlers[event] = {}
        events:RegisterEvent(event)
    end
    table.insert(handlers[event], fn)
end
events:SetScript("OnEvent", function(_, event, ...)
    for _, fn in ipairs(handlers[event] or {}) do
        local ok, err = pcall(fn, event, ...)
        if not ok then geterrorhandler()(err) end
    end
end)

-- === SAVED PROGRESS ==================================================================
local DEFAULTS = {
    xp = 0,
    done = {},          -- [lesson id] = true
    srs = {},           -- [item id] = { b = box, d = day it's due }
    known = {},         -- [letter] = how many times in a row you've got it right (letter mastery)
    streak = { d = 0, n = 0 },
    traced = 0,
    set = {
        scale = 1,      -- the book's size (on top of fitting your screen)
        volume = 80,    -- the voice's volume, 0 to 100
        rate = -3,      -- the voice's speed, -10 (slow) to 10 (fast); a little slow for learning
        voice = nil,    -- the voice's name, when you've picked one
        mute = false,
        minimap = { angle = 215, hidden = false },
    },
}

local function Fill(t, d)
    for k, v in pairs(d) do
        if type(v) == "table" then
            if type(t[k]) ~= "table" then t[k] = {} end
            Fill(t[k], v)
        elseif t[k] == nil then
            t[k] = v
        end
    end
end

function ns.DB() return SirrDB end
function ns.S() return SirrDB.set end

-- === THE COURSE'S ITEMS ===============================================================
-- Every letter and word, by id ("L:ب", "W:كِتَاب"), and the lesson that teaches it first.
ns.ITEMS, ns.LESSON = {}, {}
ns.LETTER = {}
for _, L in ipairs(ns.LETTERS) do ns.LETTER[L.c] = L end
for i, lesson in ipairs(ns.LESSONS) do
    lesson.i = i
    ns.LESSON[lesson.id] = lesson
    for _, it in ipairs(lesson.items) do
        it.lesson = lesson.id
        it.speak = lesson.speak
        if not ns.ITEMS[it.id] then ns.ITEMS[it.id] = it end
    end
end

-- What the voice reads for an item: Egyptian words with ق get a spelling with ء (said as a catch).
function ns.Voice(it) return it.v or it.a end
-- every word and phrase (not the letters), for the dictionary and wrong answers
ns.WORDS = {}
for _, lesson in ipairs(ns.LESSONS) do
    for _, it in ipairs(lesson.items) do
        if it.k ~= "L" and ns.ITEMS[it.id] == it then table.insert(ns.WORDS, it) end
    end
end

-- Arabic without its vowel marks (fatḥa, kasra, ḍamma, sukūn, shadda, tanwīn, dagger alif) and tatweel.
function ns.Bare(s)
    return (s:gsub("\217[\139-\159]", ""):gsub("\217\176", ""):gsub("\217\128", ""))
end

-- A text for comparing answers: no vowel marks, punctuation or spaces (so "lā." and "lā" match).
function ns.Key(s)
    return (ns.Bare(s):gsub("\216[\140\155\159]", ""):gsub("[%p%s]", ""))
end

-- The letters of a text, one by one (UTF-8 characters, spaces left out).
function ns.Chars(s)
    local out = {}
    for ch in s:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
        if ch ~= " " then out[#out + 1] = ch end
    end
    return out
end

-- === DAYS AND STREAK =================================================================
function ns.Today()
    local t = date("*t")
    return math.floor(time({ year = t.year, month = t.month, day = t.day, hour = 12 }) / 86400)
end

function ns.Touch()
    local s, today = SirrDB.streak, ns.Today()
    if s.d == today then return end
    s.n = (s.d == today - 1) and (s.n + 1) or 1
    s.d = today
end

function ns.Streak()
    local s = SirrDB.streak
    return (s.d >= ns.Today() - 1) and s.n or 0
end

-- === XP AND RANK ======================================================================
local RANKS = {
    { 60, "Master of the secret script" }, { 50, "Keeper of ciphers" }, { 35, "Cipher-breaker" },
    { 20, "Journeyman of letters" }, { 10, "Apprentice of letters" }, { 1, "Initiate" },
}
function ns.Level() return math.min(60, 1 + math.floor(SirrDB.xp / 100)) end
function ns.Rank()
    local lv = ns.Level()
    for _, r in ipairs(RANKS) do if lv >= r[1] then return r[2] end end
end
function ns.AddXP(n)
    SirrDB.xp = SirrDB.xp + n
    ns.Touch()
    ns.Fire("XP")
end

-- === THE REVIEW DECK ==================================================================
-- Cards you get right come back later and later (1, 1, 2, 4, 8, 16, 32 days); a miss starts over.
local INTERVALS = { 1, 1, 2, 4, 8, 16, 32 }
ns.TODAY_REVIEWS = 20   -- reviews in "today's session" (about ten minutes), before the new contract

function ns.AddToDeck(lesson)
    local tomorrow = ns.Today() + 1
    for _, it in ipairs(lesson.items) do
        if not SirrDB.srs[it.id] then SirrDB.srs[it.id] = { b = 0, d = tomorrow } end
    end
end

function ns.Reviewed(id, right)
    local card = SirrDB.srs[id]
    if not card then return end
    card.b = right and card.b + 1 or 0
    card.d = ns.Today() + INTERVALS[math.min(#INTERVALS, card.b + 1)]
end

function ns.Due()
    local today, out = ns.Today(), {}
    for id, card in pairs(SirrDB.srs) do
        if card.d <= today and ns.ITEMS[id] then out[#out + 1] = id end
    end
    table.sort(out)
    return out
end

function ns.DeckSize()
    local n = 0
    for id in pairs(SirrDB.srs) do if ns.ITEMS[id] then n = n + 1 end end
    return n
end

function ns.NextLesson()
    for _, lesson in ipairs(ns.LESSONS) do
        if not SirrDB.done[lesson.id] then return lesson end
    end
end

function ns.LetterScore(c, right)
    local k = SirrDB.known
    k[c] = right and (k[c] or 0) + 1 or math.max(0, (k[c] or 0) - 1)
end

-- === LITTLE SIGNALS BETWEEN PARTS ===================================================
local listeners = {}
function ns.Listen(what, fn)
    listeners[what] = listeners[what] or {}
    table.insert(listeners[what], fn)
end
function ns.Fire(what, ...)
    for _, fn in ipairs(listeners[what] or {}) do fn(...) end
end

-- === STARTUP ==========================================================================
ns.On("ADDON_LOADED", function(_, name)
    if name ~= addonName then return end
    SirrDB = type(SirrDB) == "table" and SirrDB or {}
    Fill(SirrDB, DEFAULTS)
    ns.Fire("LOADED")
end)

-- A random pick and a shuffled copy.
function ns.Pick(list) return list[math.random(#list)] end
function ns.Shuffle(list)
    local out = {}
    for i, v in ipairs(list) do out[i] = v end
    for i = #out, 2, -1 do
        local j = math.random(i)
        out[i], out[j] = out[j], out[i]
    end
    return out
end

-- The game's AddOns menu entry (the compartment by the minimap).
function Sirr_OnCompartmentClick(_, button)
    if ns.Book then
        if button == "RightButton" then ns.Book.Open("settings") else ns.Book.Toggle() end
    end
end

SLASH_SIRR1 = "/sirr"
SlashCmdList.SIRR = function() if ns.Book then ns.Book.Toggle() end end
