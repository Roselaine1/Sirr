-- Sirr — Arabic, a language like any other: it registers its course with the core and adds what
-- only Arabic needs through the core's hooks: the 28 letters (letter cards on lesson pages, letter
-- exercises, the Letters and Trace tabs), reading and spelling exercises, and comparing answers
-- without vowel marks. It reaches the core only through the global Sirr. (For now it lives in the
-- core's folder and shares its course data, Data.lua; it moves to its own module, Sirr_Arabic.)

local addonName, ns = ...
local A = ns.Arabic or {}
ns.Arabic = A

-- the alphabet's letters by their character
A.LETTER = {}
for _, L in ipairs(ns.LETTERS) do A.LETTER[L.c] = L end

-- === TEXT =================================================================================

-- Arabic without its vowel marks (fatḥa, kasra, ḍamma, sukūn, shadda, tanwīn, dagger alif) and tatweel.
function A.Bare(s)
    return (s:gsub("\217[\139-\159]", ""):gsub("\217\176", ""):gsub("\217\128", ""))
end

-- A text for comparing answers: no vowel marks, punctuation or spaces (so "lā." and "lā" match).
function A.Key(s)
    return (A.Bare(s):gsub("\216[\140\155\159]", ""):gsub("[%p%s]", ""))
end

-- The letters of a text, one by one (UTF-8 characters, spaces left out).
function A.Chars(s)
    local out = {}
    for ch in s:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
        if ch ~= " " then out[#out + 1] = ch end
    end
    return out
end

-- How a word sounds, letter by letter: "خ kh · ن n · ج j · ر r".
function A.Sounds(it)
    local parts = {}
    for _, ch in ipairs(A.Chars(A.Bare(it.a))) do
        local L = A.LETTER[ch]
        local E = ns.EXTRA[ch]
        local shown = ns.ALONE[ch]
        if L then parts[#parts + 1] = shown .. " " .. L.t
        elseif E then parts[#parts + 1] = shown .. " " .. E.t
        end
    end
    return table.concat(parts, "  ·  ")
end

-- === EXERCISES ============================================================================

local function IsLetter(it) return it.k == "L" and A.LETTER[it.c] ~= nil end

local function LetterOptions(L)
    local others = {}
    for _, x in ipairs(Sirr.Shuffle(ns.LETTERS)) do
        if x ~= L and #others < 3 then others[#others + 1] = x end
    end
    return Sirr.Shuffle({ L, unpack(others) })
end

-- Four letters to pick from; latin: the answers are sounds and names, not Arabic letters.
local function LetterChoices(ex, L, text, latin)
    ex.opts = {}
    for _, o in ipairs(LetterOptions(L)) do ex.opts[#ex.opts + 1] = { text = text(o), ar = not latin, right = o == L } end
end

local KINDS = {
    -- which sound does this letter make
    sound = { applies = IsLetter, make = function(it, ex)
        local L = A.LETTER[it.c]
        ex.ask = "Which sound does this letter make?"
        ex.big = L.forms[math.random(4)]
        LetterChoices(ex, L, function(o) return o.t .. "  ·  " .. o.name end, true)
    end },
    -- which letter is this joined shape
    shape = { applies = IsLetter, make = function(it, ex)
        local L = A.LETTER[it.c]
        ex.ask = "Which letter is this joined shape?"
        ex.big = L.j and L.forms[1 + math.random(3)] or L.forms[2 + math.random(2)]
        LetterChoices(ex, L, function(o) return o.cs end)
    end },
    -- which letter did you hear (with a voice)
    hearL = { applies = function(it) return IsLetter(it) and Sirr.Speech.CanSpeak() end, make = function(it, ex)
        local L = A.LETTER[it.c]
        ex.ask = "Listen. Which letter is it?"
        ex.say = L.n
        LetterChoices(ex, L, function(o) return o.cs end)
    end },
    -- how is this word read (reading contracts)
    translit = { applies = function(it) return it.m ~= nil and not it.speak end, make = function(it, ex)
        ex.ask = "How is this read?"
        ex.big = it.s
        ex.opts = {}
        for _, o in ipairs(Sirr.Shuffle({ it, unpack(Sirr.Practice.Others(it, function(x) return x.t end)) })) do
            ex.opts[#ex.opts + 1] = { text = o.t, right = o == it }
        end
    end },
    -- spell it letter by letter
    buildL = { applies = function(it) return it.lt ~= nil and not it.speak end, make = function(it, ex)
        ex.ask = ('Spell it letter by letter: "%s" (%s)'):format(it.m, it.t)
        ex.build = { answer = it.lta, shown = it.lt }
    end },
}

-- After a wrong letter: which one it was.
local function Feedback(it)
    if not IsLetter(it) then return nil end
    local L = A.LETTER[it.c]
    return ("It's %s  %s  (%s)"):format(L.cs, L.name, L.t)
end

-- Letter mastery (the green marks on the Letters tab), and the letter's name after a miss.
local function OnAnswer(it, right)
    if not IsLetter(it) then return end
    local k = Sirr.P().known
    k[it.c] = right and (k[it.c] or 0) + 1 or math.max(0, (k[it.c] or 0) - 1)
    if not right then Sirr.Speech.Say(A.LETTER[it.c].n) end
end

-- === THE LETTERS ON A LESSON PAGE ============================================================

local LETTER_CARD_H = 420
function A.LetterCard(parent, L, w)
    local U = Sirr.UI
    local card = U.Card(parent, w, LETTER_CARD_H)
    local big = U.TText(card, 64, U.WINE, "CENTER")
    big:SetPoint("TOP", 0, 0); big:SetWidth(w - 20)
    big:SetText(L.cs)
    local name = U.TText(card, 17, U.INK, "CENTER")
    name:SetPoint("TOP", 0, -112); name:SetWidth(w - 20)
    name:SetText(("%s  ·  %s  ·  sounds like  %s"):format(L.name, L.ns, L.t))
    -- its four shapes, right to left like the script
    local labels = { "alone", "start", "middle", "end" }
    local cell = (w - 24) / 4
    for i = 1, 4 do
        local f = U.TText(card, 32, U.INK, "CENTER")
        f:SetPoint("TOPRIGHT", -12 - (i - 1) * cell, -146); f:SetWidth(cell)
        f:SetText(L.forms[i])
        local l = U.Text(card, 12, U.FADED, "CENTER")
        l:SetPoint("TOPRIGHT", -12 - (i - 1) * cell, -206); l:SetWidth(cell)
        l:SetText(labels[i])
    end
    local tip = U.TText(card, 15, U.INK)
    tip:SetPoint("TOPLEFT", 12, -236); tip:SetWidth(w - 24)
    tip:SetText(L.tip)
    local hear = U.Button(card, "Hear it", 100, 28, function() Sirr.Speech.Say(L.n) end)
    hear:SetPoint("BOTTOMLEFT", 12, 10)
    local trace = U.Button(card, "Trace it", 100, 28, function() Sirr.Book.Show("trace", L.c, 1) end)
    trace:SetPoint("LEFT", hear, "RIGHT", 8, 0)
    return card
end

-- "The letters": a card for each letter the lesson teaches, three to a row. Returns the new y.
local function Sections(lesson, parent, y)
    local letters = {}
    for _, it in ipairs(lesson.items) do if IsLetter(it) then letters[#letters + 1] = it end end
    if #letters == 0 then return y end
    local U = Sirr.UI
    local head = U.Text(parent, 22, U.WINE)
    head:SetPoint("TOPLEFT", 0, -y)
    head:SetText("The letters")
    y = y + 36
    for i, it in ipairs(letters) do
        local card = A.LetterCard(parent, A.LETTER[it.c], 310)
        card:SetPoint("TOPLEFT", ((i - 1) % 3) * 322, -y - math.floor((i - 1) / 3) * (LETTER_CARD_H + 12))
    end
    return y + math.ceil(#letters / 3) * (LETTER_CARD_H + 12) + 10
end

-- The big picture on the contracts page: the next lesson's letters (right to left), or, at the
-- end, mabrūk. Lessons without letters show their first word (the core's default).
local function Glyph(lesson)
    if not lesson then return ns.UI_AR["مَبْرُوك"] end
    local big = {}
    for _, c in ipairs(lesson.letters or {}) do big[#big + 1] = ns.ALONE[c] end
    if #big == 0 then return nil end
    local rtl = {}
    for i = #big, 1, -1 do rtl[#rtl + 1] = big[i] end
    return table.concat(rtl, "  ")
end

-- === REGISTERING ============================================================================

Sirr.RegisterLanguage({
    id = "ar",
    name = "Arabic",
    font = "Interface\\AddOns\\" .. addonName .. "\\Fonts\\SirrNaskh.ttf",
    -- Windows' Arabic voices go by these names (the list's names say "Arabic" too)
    voice = { "arabic", "hoda", "naayf", "salma", "hamed", "zariyah", "shakir", "fatima", "hamdan" },
    units = ns.UNITS,
    lessons = ns.LESSONS,
    kinds = KINDS,
    feedback = Feedback,
    onAnswer = OnAnswer,
    sections = Sections,
    key = A.Key,
    glyph = Glyph,
    spell = A.Sounds,
    tabs = {
        { key = "letters", label = "Letters", fill = function(...) return A.LettersPage(...) end, order = 30 },
        { key = "trace", label = "Trace", fill = function(...) return A.TracePage(...) end, order = 40 },
    },
    text = {
        mark = ns.UI_AR["سِرّ"],
        tagline = "The secret script: Arabic, one contract at a time",
        spoken = "Egyptian Arabic",
        done = "You can read the secret script.",
        speakNote = "The game's voice reads Arabic the formal way. Where it differs from Egyptian (jīm is said g, as in go), trust the transliteration.",
        sample = "السَّلَامُ عَلَيْكُمْ",
    },
})
