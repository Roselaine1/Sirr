-- Sirr — the language registry. Each language addon calls Sirr.RegisterLanguage(def) with its
-- course; the core checks it, indexes it and keeps its progress apart (SirrDB.lang[id]).
-- A broken definition is refused with a plain reason and never stops the other languages.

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
        for i, p in ipairs(lesson.intro) do
            if type(p) ~= "string" then return ("%s, intro %d: not text"):format(where, i) end
        end
        if type(lesson.items) ~= "table" or #lesson.items == 0 then return where .. ": no items" end
        for ii, it in ipairs(lesson.items) do
            local at = ("%s, item %d"):format(where, ii)
            if type(it) ~= "table" then return at .. ": not an item" end
            if not IsText(it.k) then return at .. ": no kind" end
            if not IsText(it.id) then return at .. ": no id" end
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
            if not def.items[it.id] then
                def.items[it.id] = it
                if it.k ~= "L" then table.insert(def.words, it) end
            end
        end
    end
end

-- === THE CURRENT LANGUAGE ===============================================================
-- The one saved in the settings if it's loaded, otherwise the first one registered.
function ns.Lang()
    local set = type(SirrDB) == "table" and type(SirrDB.set) == "table" and SirrDB.set
    return (set and ns.LANG[set.lang]) or ns.Langs[1]
end

-- The parts of the book still read the course from ns.ITEMS, ns.LESSON, ns.LESSONS, ns.WORDS and
-- ns.UNITS: point them at the current language.
function ns.UseLang()
    local def = ns.Lang()
    if not def then return end
    ns.ITEMS, ns.LESSON, ns.LESSONS, ns.WORDS, ns.UNITS = def.items, def.lesson, def.lessons, def.words, def.units
end

function ns.SetLang(id)
    if not ns.LANG[id] then return end
    if type(SirrDB) == "table" and type(SirrDB.set) == "table" then SirrDB.set.lang = id end
    ns.UseLang()
    ns.Fire("LANG")
end

-- === THE ONE GLOBAL ======================================================================
local function Register(def)
    local why = Check(def)
    if why then return false, why end
    Index(def)
    table.insert(ns.Langs, def)
    ns.LANG[def.id] = def
    ns.UseLang()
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
        table.insert(ns.Failed, { id = type(id) == "string" and id or "?", reason = why })
        return false, why
    end,
}
