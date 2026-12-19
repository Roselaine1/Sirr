-- Sirr — the language registry. Each language addon calls Sirr.RegisterLanguage(def) with its
-- course; the core checks it, indexes it and keeps its progress apart (SirrDB.lang[id]).
-- A broken definition is refused with a plain reason and never stops the other languages.
--
-- A definition: { id, name, units, lessons } and, all optional:
--   a lesson's plain = text   its title without the language's script, for outside the book (the
--                             minimap button's tooltip is in the game's font, which has no baked words)
--   font = path               a font for text in the language (Arabic: its baked glyphs)
--   voice = { "hint", ... }   parts of Windows voice names that speak it ("Arabic", "Hoda")
--   kinds[name] = { applies = function(it) -> bool, weight = n, make = function(it, ex) end }
--                             extra exercise kinds; make fills ex like the core's kinds do
--                             (ask, big, size, sub, english, hear, say, opts, build, self, reveal);
--                             a name can't be one of the core's (ns.CORE_KINDS: mean, rev, listen,
--                             say, shadow, reply, twin, buildW; exactly Sirr.Practice.KINDS)
--   feedback(it, right) -> text or nil     the line after a wrong answer (core: "Answer: s · t · m")
--   onAnswer(it, right)                    after every answer (Arabic: scores letters)
--   sections(lesson, parent, y, width) -> y   drawn on a lesson page before the core's sections
--   key(text) -> text                      how answers are compared
--   glyph(lesson or nil) -> shown text     the big picture on the contracts page (nil: all done)
--   spell(it) -> text                      "Letter by letter" on a word card
--   tabs = { { key, label, fill(page, ...), order } }   book pages shown while it's current
--   text = { mark, tagline, spoken, done, speakNote, voiceHelp, sample, twin, twinAsk, introBy, from }
--                             lines for the book; twin is the label before a phrase's formal written
--                             twin ("Written:", the core's default) and twinAsk the question that
--                             asks for it (the twin kind is offered only for items with fa); introBy
--                             is the line above a lesson page's intro (core: "A note about this
--                             contract:"; Arabic: Zahra's note); from is who the contracts come
--                             from, after "Contract 3 of 16  ·  " on the contracts page (core:
--                             nothing; Arabic: "from Zahra, the fence")
--   pictures = { key = "Interface\\AddOns\\Module\\Pictures\\key" }   texture paths (no extension)
--                             a lesson's scene = key: the picture for the situation (shown on its
--                             phrase cards); an item's pic = key: its own picture (a word's);
--                             an item's task = "You're at the counter. Ask for a coffee.": what a
--                             phrase's say card asks in English instead of the plain meaning
--                             (the meaning then shows after Check, with the answer).
--                             Pictures show only on say, rev and buildW cards (Practice.PIC_KINDS);
--                             a missing texture file shows nothing, the card still works.
-- An item may carry note = "A man says: cansado" (plain Latin text): small print under its meaning
-- on phrase and word cards, after Check, and under a wrong answer.
-- A font that won't load (a missing file) falls back to Sirr's own text font (UI.lua, U.Target).
--
-- Modules are their own addons (Sirr_Arabic, ...) with their own ns, and reach the core only
-- through the global Sirr:
--   Sirr.RegisterLanguage(def) -> true, or false and the reason      Sirr.version
--   Sirr.UI        the book's building blocks (Text, TText, Target, Card, Button, Tex, Picture, colours ...)
--                  and text that fits: Fit(fs, width) -> height (shrinks to 14, or 26 in the
--                  language's font, then wraps), Height(fs, width), Lines(fs, width), Longest(fs)
--                  (widths are measured once and kept: Width(path, size, text)); a Button's
--                  OnClick, set at once or later with SetScript, is a safe handler (SafeClicks(f))
--   Sirr.Book      Show(key, ...), Frame(), Current(), HasPage(key), PageFrame(key)
--   Sirr.Speech    Say(text), CanSpeak(), Voice() (the current language's pick, else its voice hints)
--   Sirr.Practice  Others(it, key), Make(it, kind), Start, Hide, Current, Progress (exercises)
--   Sirr.P()       the current language's progress (xp, done, srs, known, streak, traced, resume ...;
--                  a review card is { b = box, d = day due, t = when last answered })
--   Sirr.S()       the settings          Sirr.AddXP(n)          Sirr.Lang()   the current language
--   Sirr.Shuffle(list), Sirr.Pick(list), Sirr.Voice(it)  (the text the voice reads for an item)

local _, ns = ...

ns.Langs = {}     -- registered definitions, in registration order
ns.LANG = {}      -- [id] = definition
ns.Failed = {}    -- { id = ..., reason = ... } for every refused definition

-- === CHECKING A DEFINITION ============================================================
local function IsText(v) return type(v) == "string" and v ~= "" end

local function Check(def)
    if type(def) ~= "table" then return "not a language definition" end
    if type(def.id) ~= "string" or not def.id:match("^[a-z][a-z_]*$") then
        return "the id must be lowercase letters (like \"ar\")"
    end
    if ns.LANG[def.id] then return "a language with the id " .. def.id .. " is already loaded" end
    if not IsText(def.name) then return "no name" end
    if type(def.units) ~= "table" or #def.units == 0 then return "no units" end
    for i, u in ipairs(def.units) do
        if not IsText(u) then return ("unit %d: no title"):format(i) end
    end
    if type(def.lessons) ~= "table" or #def.lessons == 0 then return "no lessons" end
    if def.pictures ~= nil then
        if type(def.pictures) ~= "table" then return "pictures must be a table of picture paths" end
        for key, path in pairs(def.pictures) do
            if not IsText(key) or not IsText(path) then return "pictures: every picture needs a name and a texture path (as text)" end
        end
    end
    local seen = {}
    for li, lesson in ipairs(def.lessons) do
        if type(lesson) ~= "table" then return ("lesson %d: not a lesson"):format(li) end
        if not IsText(lesson.id) then return ("lesson %d: no id"):format(li) end
        local where = "lesson " .. lesson.id
        if seen[lesson.id] then return where .. ": the id is used twice" end
        seen[lesson.id] = true
        if type(lesson.u) ~= "number" or not def.units[lesson.u] then return where .. ": no such unit" end
        if not IsText(lesson.t) then return where .. ": no title" end
        if type(lesson.sub) ~= "string" then return where .. ": no subtitle" end
        if type(lesson.intro) ~= "table" then return where .. ": no intro" end
        if lesson.scene ~= nil and not (IsText(lesson.scene) and def.pictures and def.pictures[lesson.scene]) then
            return ("%s: scene \"%s\" isn't in pictures"):format(where, tostring(lesson.scene))
        end
        for i, p in ipairs(lesson.intro) do
            if type(p) ~= "string" then return ("%s, intro %d: not text"):format(where, i) end
        end
        if type(lesson.items) ~= "table" or #lesson.items == 0 then return where .. ": no items" end
        for ii, it in ipairs(lesson.items) do
            local at = ("%s, item %d"):format(where, ii)
            if type(it) ~= "table" then return at .. ": not an item" end
            if not IsText(it.k) then return at .. ": no kind" end
            if not IsText(it.id) then return at .. ": no id" end
            if it.note ~= nil and not IsText(it.note) then return at .. ": the note must be text" end
            if it.task ~= nil and not IsText(it.task) then return at .. ": the picture task must be text" end
            if it.pic ~= nil and not (IsText(it.pic) and def.pictures and def.pictures[it.pic]) then
                return ("%s: picture \"%s\" isn't in pictures"):format(at, tostring(it.pic))
            end
            if it.k == "L" then
                -- a letter of the alphabet: the language draws it from its character
                if not IsText(it.c) then return at .. ": no letter" end
            else
                if type(it.s) ~= "string" then return at .. ": no shown text" end
                if not IsText(it.m) then return at .. ": no meaning" end
                if not IsText(it.a) then return at .. ": no text" end
            end
        end
    end
end

-- The core's own exercise kinds: a module kind can't take one of these names (a module kind that
-- fails falls back to "mean", so a module "mean" would fall back to itself for ever).
ns.CORE_KINDS = { mean = true, rev = true, listen = true, say = true, shadow = true, reply = true, twin = true, buildW = true }

ns.TWIN_LABEL = "Written:"
ns.TWIN_ASK = "That's how people say it. Which is the formal, written way?"
ns.INTRO_BY = "A note about this contract:"

local HOOKS = { "feedback", "onAnswer", "sections", "key", "glyph", "spell" }
local TEXTS = { "mark", "tagline", "spoken", "done", "speakNote", "voiceHelp", "sample", "twin", "twinAsk", "introBy", "from" }

-- The optional parts: fonts, voices, hooks, kinds, tabs and texts.
local function CheckExtras(def)
    if def.font ~= nil and not IsText(def.font) then return "the font must be a file path" end
    if def.voice ~= nil then
        if type(def.voice) ~= "table" then return "voice must be a list of names" end
        for _, v in ipairs(def.voice) do if not IsText(v) then return "voice must be a list of names" end end
    end
    for _, h in ipairs(HOOKS) do
        if def[h] ~= nil and type(def[h]) ~= "function" then return h .. " must be a function" end
    end
    if def.text ~= nil then
        if type(def.text) ~= "table" then return "text must be a table" end
        for _, k in ipairs(TEXTS) do
            if def.text[k] ~= nil and type(def.text[k]) ~= "string" then return "text." .. k .. " must be text" end
        end
    end
    if def.kinds ~= nil then
        if type(def.kinds) ~= "table" then return "kinds must be a table" end
        for name, k in pairs(def.kinds) do
            local at = "kind " .. tostring(name)
            if type(name) ~= "string" or type(k) ~= "table" then return at .. ": not a kind" end
            if ns.CORE_KINDS[name] then return at .. ": the core already has a kind called " .. name end
            if type(k.applies) ~= "function" then return at .. ": no applies function" end
            if type(k.make) ~= "function" then return at .. ": no make function" end
            if k.weight ~= nil and (type(k.weight) ~= "number" or k.weight < 0) then return at .. ": weight must be a number" end
        end
    end
    if def.tabs ~= nil then
        if type(def.tabs) ~= "table" then return "tabs must be a list" end
        local keys = {}
        for i, t in ipairs(def.tabs) do
            local at = ("tab %d"):format(i)
            if type(t) ~= "table" or not IsText(t.key) then return at .. ": no key" end
            at = "tab " .. t.key
            if not IsText(t.label) then return at .. ": no label" end
            if type(t.fill) ~= "function" then return at .. ": no fill function" end
            if t.order ~= nil and type(t.order) ~= "number" then return at .. ": order must be a number" end
            if keys[t.key] or (ns.Book and ns.Book.IsCorePage(t.key)) then return at .. ": the book already has a page called " .. t.key end
            keys[t.key] = true
        end
    end
end

-- A module's functions run as safe handlers: one that fails reports once and returns nothing,
-- and the core carries on with its own default.
local function Guard(def)
    for _, h in ipairs(HOOKS) do if def[h] then def[h] = ns.Safe(def[h]) end end
    for _, k in pairs(def.kinds or {}) do
        k.applies, k.make = ns.Safe(k.applies), ns.Safe(k.make)
        k.weight = k.weight or 1
    end
    for _, t in ipairs(def.tabs or {}) do t.fill = ns.Safe(t.fill); t.order = t.order or 45 end
    def.text = def.text or {}
    -- the twin line's label and question: the language's own, else the core's (a phrase's formal
    -- written way, item field fa / f)
    def.text.twin = def.text.twin or ns.TWIN_LABEL
    def.text.twinAsk = def.text.twinAsk or ns.TWIN_ASK
    def.text.introBy = def.text.introBy or ns.INTRO_BY
end

-- === INDEXING ==========================================================================
-- Every item by id (the lesson that teaches it first), every lesson by id, and the words:
-- everything but the letters, first occurrence only (for the dictionary and wrong answers).
local function Index(def)
    def.items, def.lesson, def.words = {}, {}, {}
    for i, lesson in ipairs(def.lessons) do
        lesson.i = i
        def.lesson[lesson.id] = lesson
        for _, it in ipairs(lesson.items) do
            it.lesson = lesson.id
            it.speak = lesson.speak
            if it.m and not it.t then it.t = it.a end   -- how it's read: its own text, unless given
            if not def.items[it.id] then
                def.items[it.id] = it
                if it.m then table.insert(def.words, it) end
            end
        end
    end
end

-- The picture path for an item in the current language: its own pic, else its lesson's scene when
-- it's a phrase (k == "P"), else nil.
function ns.Picture(it)
    local def = ns.Lang()
    if not (def and def.pictures and type(it) == "table") then return nil end
    if it.pic then return def.pictures[it.pic] end
    if it.k == "P" then
        local lesson = def.lesson and def.lesson[it.lesson]
        if lesson and lesson.scene then return def.pictures[lesson.scene] end
    end
    return nil
end

-- === THE CURRENT LANGUAGE ===============================================================
-- The one saved in the settings if it's loaded, otherwise the first one registered.
function ns.Lang()
    local set = type(SirrDB) == "table" and type(SirrDB.set) == "table" and SirrDB.set
    return (set and ns.LANG[set.lang]) or ns.Langs[1]
end

-- Runs fn(...) as if the language id were current (its progress, font, voice and kinds), without
-- switching the book: the pop quiz asks in its own language. The current one is back after, even
-- when fn fails (its error goes on).
function ns.WithLang(id, fn, ...)
    local set = type(SirrDB) == "table" and type(SirrDB.set) == "table" and SirrDB.set
    if not (set and ns.LANG[id]) then return fn(...) end
    local old = set.lang
    set.lang = id
    local res = { pcall(fn, ...) }
    set.lang = old
    if not res[1] then error(res[2], 0) end
    return unpack(res, 2, table.maxn(res))
end

function ns.SetLang(id)
    if not ns.LANG[id] then return end
    if type(SirrDB) == "table" and type(SirrDB.set) == "table" then SirrDB.set.lang = id end
    ns.Fire("LANG")
end

-- === THE ONE GLOBAL ======================================================================
local function Register(def)
    local why = Check(def) or CheckExtras(def)
    if why then return false, why end
    Guard(def)
    Index(def)
    table.insert(ns.Langs, def)
    ns.LANG[def.id] = def
    return true
end

Sirr = {
    version = "2.0.0",
    -- -> true, or false and the reason (a sentence naming the lesson and item)
    RegisterLanguage = function(def)
        local ok, done, why = pcall(Register, def)
        if ok and done then return true end
        why = ok and why or ("could not be loaded: " .. tostring(done))
        local id = type(def) == "table" and def.id
        local name = type(def) == "table" and def.name
        table.insert(ns.Failed, { id = type(id) == "string" and id or "?", name = IsText(name) and name or nil, reason = why })
        return false, why
    end,
}

-- What a module may use of the core (looked up when asked, so later files' parts are there).
local API = { UI = "UI", Book = "Book", Speech = "Speech", Practice = "Practice", P = "P", S = "S", AddXP = "AddXP",
    Shuffle = "Shuffle", Pick = "Pick", Voice = "Voice", Lang = "Lang" }
setmetatable(Sirr, { __index = function(_, k) return API[k] and ns[API[k]] end })

-- "Sirr: the Spanish module couldn't load (lesson e2, item 3: no meaning)", one per refused module.
function ns.FailedLines()
    local out = {}
    for _, f in ipairs(ns.Failed) do
        out[#out + 1] = ("Sirr: the %s module couldn't load (%s)"):format(f.name or f.id, f.reason)
    end
    return out
end
