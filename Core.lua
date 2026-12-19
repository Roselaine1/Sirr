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
    srs = {},           -- [item id] = { b = box, d = day it's due, t = when last answered (time()) }
    known = {},         -- [thing] = right answers in a row, for a language's own scores (Arabic: letters)
    streak = { d = 0, n = 0 },
    traced = 0,
    resume = {},        -- [lesson id] = { ids, kinds, at, right }: a contract test left half done
}
local DEFAULTS = {
    lang = {},
    set = {
        scale = 1,      -- the book's size (on top of fitting your screen)
        volume = 80,    -- the voice's volume, 0 to 100
        rate = -3,      -- the voice's speed, -10 (slow) to 10 (fast); a little slow for learning
        voices = {},    -- [language id] = the voice's name, when you've picked one for it
        mute = false,
        minimap = { angle = 215, hidden = false },
        -- pop quizzes (PopQuiz.lua): how often (off, sometimes, often), in which language ("both" or
        -- an id), the page-turn sound's loudness (0 silent, 1-3), a pause ("Not now") and the card's place
        quiz = { mode = "sometimes", lang = "both", volume = 0, pausedUntil = 0 },
    },
}
local QUIZ_MODES = { off = true, sometimes = true, often = true }

-- Settings Fill can't check: a known quiz mode, a loudness of 0 to 3, a place of two numbers.
local function CheckQuiz(q)
    if not QUIZ_MODES[q.mode] then q.mode = "sometimes" end
    q.volume = math.max(0, math.min(3, math.floor(q.volume)))
    for _, k in ipairs({ "point", "spot" }) do
        if q[k] ~= nil and not (type(q[k]) == "table" and type(q[k][1]) == "number" and type(q[k][2]) == "number") then
            q[k] = nil
        end
    end
end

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
            if card.t ~= nil and type(card.t) ~= "number" then card.t = nil end   -- (older cards have none)
        end
    end
    for id, r in pairs(p.resume) do
        if type(r) ~= "table" or type(r.ids) ~= "table" or type(r.kinds) ~= "table" or type(r.at) ~= "number" then
            p.resume[id] = nil
        else
            r.at = math.max(1, math.floor(r.at))    -- never before the first question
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

-- The voice pick from before languages (one name for everything, Arabic's) becomes Arabic's pick.
local function MigrateVoice(set)
    if set.voice == nil then return end
    if type(set.voice) == "string" and set.voices.ar == nil then set.voices.ar = set.voice end
    set.voice = nil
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
function ns.AddToDeck(lesson)
    local tomorrow, srs = ns.Today() + 1, ns.P().srs
    for _, it in ipairs(lesson.items) do
        if type(srs[it.id]) ~= "table" then srs[it.id] = { b = 0, d = tomorrow, t = time() } end
    end
end

-- One item into the deck (a new card from a quick round, once answered): due tomorrow.
function ns.AddItem(id)
    local srs = ns.P().srs
    if type(srs[id]) ~= "table" then srs[id] = { b = 0, d = ns.Today() + 1, t = time() } end
end

function ns.Reviewed(id, right)
    local card = ns.P().srs[id]
    if type(card) ~= "table" then return end
    if type(card.b) ~= "number" then card.b = 0 end
    card.b = right and card.b + 1 or 0
    card.d = ns.Today() + INTERVALS[math.min(#INTERVALS, card.b + 1)]
    card.t = time()
end

-- The current language's (or the language id's) due cards, deck size and next contract.
local function LangOf(id) return id and ns.LANG[id] or ns.Lang() end

function ns.Due(lang)
    local def = LangOf(lang)
    local today, out = ns.Today(), {}
    if not def then return out end
    for id, card in pairs(ns.P(def.id).srs) do
        if type(card) == "table" and type(card.d) == "number" and card.d <= today and def.items[id] then out[#out + 1] = id end
    end
    table.sort(out)
    return out
end

function ns.DeckSize(lang)
    local def, n = LangOf(lang), 0
    if not def then return 0 end
    for id in pairs(ns.P(def.id).srs) do if def.items[id] then n = n + 1 end end
    return n
end

function ns.NextLesson(lang)
    local def = LangOf(lang)
    if not def then return end
    local done = ns.P(def.id).done
    for _, lesson in ipairs(def.lessons) do
        if not done[lesson.id] then return lesson end
    end
end

-- === QUICK ROUNDS, POP QUIZZES AND READINESS ==========================================
-- The one card picker (Home's quick round and the pop quiz): n cards of the current language (or of
-- the language id). The due cards first, oldest first (cards due the same day in a random order);
-- then, with withNew (a quick round), the next contract's items with a meaning that aren't in the
-- deck yet, in lesson order; then the deck's least known cards (lowest box first, then the one answered longest
-- ago), so there is always something to practise while the deck has cards.
-- -> ids, and how each was picked: how[id] = "due", "new" or "weak".
ns.QUICK = 8
local function Answered(card)    -- the day a card was last answered, from its box and due day
    return card.d - INTERVALS[math.min(#INTERVALS, card.b + 1)]
end
function ns.PickCards(n, withNew, lang)
    local out, how = {}, {}
    local def = LangOf(lang)
    if not def then return out, how end
    local srs = ns.P(def.id).srs
    local function Add(id, why)
        if #out < n and not how[id] then out[#out + 1] = id; how[id] = why end
    end
    local function ByAge(list, key)
        local order = {}
        for i, id in ipairs(list) do order[id] = i end
        table.sort(list, function(a, b)
            local ka, kb = key(srs[a]), key(srs[b])
            for i = 1, #ka do if ka[i] ~= kb[i] then return ka[i] < kb[i] end end
            return order[a] < order[b]
        end)
        return list
    end
    for _, id in ipairs(ByAge(ns.Shuffle(ns.Due(def.id)), function(c) return { c.d } end)) do Add(id, "due") end
    if withNew then
        local nextL = ns.NextLesson(def.id)
        for _, it in ipairs(nextL and nextL.items or {}) do
            -- (only items with a meaning: a language's own things, like Arabic's letters, come in
            -- through their contract, which teaches them first)
            if it.m and type(srs[it.id]) ~= "table" and def.items[it.id] == it then Add(it.id, "new") end
        end
    end
    if #out < n then
        local rest = {}
        for id in pairs(srs) do if def.items[id] and not how[id] then rest[#rest + 1] = id end end
        table.sort(rest)
        for _, id in ipairs(ByAge(ns.Shuffle(rest), function(c) return { c.b, Answered(c) } end)) do Add(id, "weak") end
    end
    return out, how
end

-- A quick round (Home): eight cards, about two minutes. A new item joins the deck once answered.
function ns.QuickRound(n) return ns.PickCards(n or ns.QUICK, true) end

-- An answer from a quick round or a pop quiz counts for the deck: a due card is reviewed, a new one
-- joins the deck, and a card practised early (picked as least known) starts over if missed, while a
-- right answer leaves its date alone (practising early never pushes a card on).
function ns.Answered(id, right, how)
    if how == "new" then
        ns.AddItem(id)
    elseif how == "due" or not right then
        ns.Reviewed(id, right)
    end
end

-- The deck's spoken phrases, sorted (Home's Speaking drill button and the Review drill share this).
function ns.Spoken(lang)
    local def, out = LangOf(lang), {}
    if not def then return out end
    for id in pairs(ns.P(def.id).srs) do
        local it = def.items[id]
        if it and it.speak and it.m then out[#out + 1] = id end
    end
    table.sort(out)
    return out
end

-- Ready for the next set of lessons: at least 75% of the deck well known (right four times or more
-- in a row: box 4+) and at most three contracts left. -> { ready, known (0..1), left, deck }
ns.READY_KNOWN, ns.READY_LEFT = 0.75, 3
function ns.Ready(id)
    local def = id and ns.LANG[id] or ns.Lang()
    if not def then return { ready = false, known = 0, left = 0, deck = 0 } end
    local p = ns.P(def.id)
    local deck, well, left = 0, 0, 0
    for item, card in pairs(p.srs) do
        if def.items[item] then
            deck = deck + 1
            if card.b >= 4 then well = well + 1 end
        end
    end
    for _, L in ipairs(def.lessons) do if not p.done[L.id] then left = left + 1 end end
    local known = deck > 0 and well / deck or 0
    return { ready = deck > 0 and known >= ns.READY_KNOWN - 1e-9 and left <= ns.READY_LEFT, known = known, left = left, deck = deck }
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
    MigrateVoice(SirrDB.set)
    CheckQuiz(SirrDB.set.quiz)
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
