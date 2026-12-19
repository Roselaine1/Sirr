-- Sirr — Arabic, registered with the core like any other language (for now its course still
-- lives in this addon's Data.lua; it moves to its own module later).

local _, ns = ...

-- the alphabet's letters by their character
ns.LETTER = {}
for _, L in ipairs(ns.LETTERS) do ns.LETTER[L.c] = L end

Sirr.RegisterLanguage({
    id = "ar",
    name = "Arabic",
    font = ns.FONT,
    units = ns.UNITS,
    lessons = ns.LESSONS,
})
