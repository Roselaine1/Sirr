-- Sirr — the core: saved progress, the review deck's schedule, XP, and events.
--
-- Everything is reached with buttons: the minimap button opens the book (right-click: settings),
-- and so does the game's AddOns menu entry. /sirr opens it too, but never as the only way.

local addonName, ns = ...
ns.NAME = addonName

-- === FONTS ==========================================================================
-- Sirr's own text (Latin with the transliteration letters: ā, ḥ, ʿ ...) is Fonts\SirrText.ttf.
-- Text in the language being learnt uses the language's font (Arabic: its baked glyphs).
local TEXT_FONT = "Interface\\AddOns\\" .. addonName .. "\\Fonts\\SirrText.ttf"
function ns.TextFont() return TEXT_FONT end
function ns.TargetFont()
    local def = ns.Lang and ns.Lang()
    return def and def.font or TEXT_FONT
end

-- === SAFE HANDLERS ===================================================================
-- A handler that fails reports its first error and stays quiet after that, so one broken part
-- never floods the screen or stops the others.
function ns.Safe(fn)
    local reported = false
    local function Done(ok, ...)
        if ok then return ... end
        if not reported then
            reported = true
            geterrorhandler()((...))
        end
    end
    return function(...) return Done(pcall(fn, ...)) end
end

-- === EVENTS ==========================================================================
local events = CreateFrame("Frame")
local handlers = {}
function ns.On(event, fn)
    if not handlers[event] then
        handlers[event] = {}
        events:RegisterEvent(event)
    end
    table.insert(handlers[event], ns.Safe(fn))
end
events:SetScript("OnEvent", function(_, event, ...)
    for _, fn in ipairs(handlers[event] or {}) do fn(event, ...) end
end)

-- === SAVED PROGRESS ==================================================================
-- SirrDB = { v = 2, set = { settings shared by every language }, lang = { [id] = progress } }
local VERSION = 2
-- one language's progress
local PROGRESS = {
    xp = 0,
    done = {},          -- [lesson id] = true
    srs = {},           -- [item id] = { b = box, d = day it's due }
    known = {},         -- [thing] = right answers in a row, for a language's own scores (Arabic: letters)
    streak = { d = 0, n = 0 },
    traced = 0,
}
local DEFAULTS = {
    lang = {},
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
        elseif type(t[k]) ~= type(v) then
            t[k] = v    -- missing, or of the wrong type
        end
    end
end

function ns.DB() return SirrDB end
function ns.S() return SirrDB.set end

-- A language's progress is checked once (when the save loads, or when first used): missing or
-- wrongly typed fields get their defaults, review cards that aren't cards go, broken ones are mended.
local checked = setmetatable({}, { __mode = "k" })
local function Check(p)
    if checked[p] then return p end
    Fill(p, PROGRESS)
    for id, card in pairs(p.srs) do
        if type(card) ~= "table" then
            p.srs[id] = nil
        else
            if type(card.b) ~= "number" then card.b = 0 end
            if type(card.d) ~= "number" then card.d = ns.Today() end
        end
    end
    checked[p] = true
    return p
end

-- The progress of the current language (or of the language id). With no language yet, a blank
-- one that isn't saved, so nothing breaks.
local blank
function ns.P(id)
    if not id then
        local def = ns.Lang and ns.Lang()
        id = def and def.id
    end
    if not id or type(SirrDB) ~= "table" or type(SirrDB.lang) ~= "table" then
        blank = blank or Check({})
        return blank
    end
    local p = SirrDB.lang[id]
    if type(p) ~= "table" then p = {}; SirrDB.lang[id] = p end
    return Check(p)
end

-- Starts the current language over (settings and other languages stay).
function ns.ResetProgress()
    local def = ns.Lang and ns.Lang()
    if def and type(SirrDB) == "table" and type(SirrDB.lang) == "table" then SirrDB.lang[def.id] = nil end
end

-- The save from before languages (Sirr 1.x, Arabic only) moves under lang.ar, once.
local OLD_KEYS = { "xp", "done", "srs", "known", "streak", "traced" }
local function Migrate(db)
    if type(db.v) == "number" then return end   -- already migrated
    local old
    for _, k in ipairs(OLD_KEYS) do if db[k] ~= nil then old = true end end
    if old then
        if type(db.lang) ~= "table" then db.lang = {} end
        if db.lang.ar == nil then
            local p = {}
            for _, k in ipairs(OLD_KEYS) do p[k], db[k] = db[k], nil end
            db.lang.ar = p
        end
    end
    db.v = VERSION
end

-- What the voice reads for an item: its own voice spelling if it has one (Arabic: Egyptian words
-- with ق get a spelling with ء, said as a catch), else its text.
function ns.Voice(it) return it.v or it.a end

-- A text for comparing answers (so "Si, gracias." and "si gracias" match): the language's own
-- way if it has one (Arabic leaves out vowel marks), else lower case without punctuation or spaces.
function ns.Key(s)
    s = s or ""
    local def = ns.Lang and ns.Lang()
    local k = def and def.key and def.key(s)
    if type(k) == "string" then return k end
    return (s:lower():gsub("[%p%s]", ""))
end

-- === DAYS AND STREAK =================================================================
function ns.Today()
    local t = date("*t")
    return math.floor(time({ year = t.year, month = t.month, day = t.day, hour = 12 }) / 86400)
end

function ns.Touch()
    local s, today = ns.P().streak, ns.Today()
    if s.d == today then return end
    s.n = (s.d == today - 1) and (s.n + 1) or 1
    s.d = today
end

function ns.Streak()
    local s = ns.P().streak
    return (s.d >= ns.Today() - 1) and s.n or 0
end

-- === XP AND RANK ======================================================================
local RANKS = {
    { 60, "Master of the secret script" }, { 50, "Keeper of ciphers" }, { 35, "Cipher-breaker" },
    { 20, "Journeyman of letters" }, { 10, "Apprentice of letters" }, { 1, "Initiate" },
}
function ns.Level() return math.min(60, 1 + math.floor(ns.P().xp / 100)) end
function ns.Rank()
    local lv = ns.Level()
    for _, r in ipairs(RANKS) do if lv >= r[1] then return r[2] end end
end
function ns.AddXP(n)
    local p = ns.P()
    p.xp = p.xp + n
    ns.Touch()
    ns.Fire("XP")
end

-- === THE REVIEW DECK ==================================================================
-- Cards you get right come back later and later (1, 1, 2, 4, 8, 16, 32 days); a miss starts over.
local INTERVALS = { 1, 1, 2, 4, 8, 16, 32 }
ns.TODAY_REVIEWS = 20   -- reviews in "today's session" (about ten minutes), before the new contract

function ns.AddToDeck(lesson)
    local tomorrow, srs = ns.Today() + 1, ns.P().srs
    for _, it in ipairs(lesson.items) do
        if type(srs[it.id]) ~= "table" then srs[it.id] = { b = 0, d = tomorrow } end
    end
end

function ns.Reviewed(id, right)
    local card = ns.P().srs[id]
    if type(card) ~= "table" then return end
    if type(card.b) ~= "number" then card.b = 0 end
    card.b = right and card.b + 1 or 0
    card.d = ns.Today() + INTERVALS[math.min(#INTERVALS, card.b + 1)]
end

function ns.Due()
    local def = ns.Lang()
    local today, out = ns.Today(), {}
    if not def then return out end
    for id, card in pairs(ns.P().srs) do
        if type(card) == "table" and type(card.d) == "number" and card.d <= today and def.items[id] then out[#out + 1] = id end
    end
    table.sort(out)
    return out
end

function ns.DeckSize()
    local def, n = ns.Lang(), 0
    if not def then return 0 end
    for id in pairs(ns.P().srs) do if def.items[id] then n = n + 1 end end
    return n
end

function ns.NextLesson()
    local def = ns.Lang()
    if not def then return end
    local done = ns.P().done
    for _, lesson in ipairs(def.lessons) do
        if not done[lesson.id] then return lesson end
    end
end

-- === LITTLE SIGNALS BETWEEN PARTS ===================================================
local listeners = {}
function ns.Listen(what, fn)
    listeners[what] = listeners[what] or {}
    table.insert(listeners[what], ns.Safe(fn))
end
function ns.Fire(what, ...)
    for _, fn in ipairs(listeners[what] or {}) do fn(...) end
end

-- === STARTUP ==========================================================================
ns.On("ADDON_LOADED", function(_, name)
    if name ~= addonName then return end
    SirrDB = type(SirrDB) == "table" and SirrDB or {}
    Migrate(SirrDB)
    Fill(SirrDB, DEFAULTS)
    for id, p in pairs(SirrDB.lang) do
        if type(p) == "table" then Check(p) else SirrDB.lang[id] = nil end
    end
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
