-- Sirr — the dictionary: every word and phrase in the course. Type in the box to find one by its
-- meaning or how it's read (e.g. "book" or "kitab"); accents and marks don't matter.

local _, ns = ...
local U = ns.UI
local B = ns.Book
local D = {}
ns.Dictionary = D

local query = ""
local FOLD = {
    ["ā"] = "a", ["ī"] = "i", ["ū"] = "u", ["ō"] = "o", ["ḥ"] = "h", ["ṣ"] = "s", ["ḍ"] = "d", ["ṭ"] = "t",
    ["ẓ"] = "z", ["Ṭ"] = "t", ["é"] = "e", ["ʿ"] = "", ["ʾ"] = "", ["'"] = "", ["%-"] = "", ["’"] = "",
}
-- Lower case, without accents, glottal marks or hyphens, so "kitab" finds kitāb.
function D.Fold(s)
    s = s:lower()
    for from, to in pairs(FOLD) do s = s:gsub(from, to) end
    return s
end

function D.Find(q)
    local fq = D.Fold(q or "")
    local out = {}
    local def = ns.Lang()
    for _, it in ipairs(def and def.words or {}) do
        if fq == "" or D.Fold(it.t):find(fq, 1, true) or it.m:lower():find(fq, 1, true) then out[#out + 1] = it end
    end
    return out
end

local function Row(sc, i)
    sc.rows = sc.rows or {}
    local row = sc.rows[i]
    if row then return row end
    -- (a row is as tall as its longest text: a long phrase or meaning shrinks a little, then wraps)
    row = CreateFrame("Frame", nil, sc.child)
    row:SetSize(960, 60)
    local line = U.Tex(row, "ARTWORK", U.INK[1], U.INK[2], U.INK[3], 0.12)
    line:SetPoint("BOTTOMLEFT"); line:SetPoint("BOTTOMRIGHT"); line:SetHeight(1)
    row.ar = U.TText(row, 30, U.INK, "RIGHT")
    row.ar:SetPoint("TOPLEFT", 0, -2); row.ar:SetWidth(340)
    row.tr = U.Text(row, 17, U.WINE)
    row.tr:SetPoint("TOPLEFT", 360, -10); row.tr:SetWidth(210)
    row.m = U.Text(row, 16, U.INK)
    row.m:SetPoint("TOPLEFT", 570, -10); row.m:SetWidth(270)
    row.from = U.TText(row, 13, U.FADED)
    row.from:SetPoint("TOPLEFT", row.m, "BOTTOMLEFT", 0, -2); row.from:SetWidth(270)
    row.hear = U.Button(row, "Hear", 80, 28, function(self) ns.Speech.Say(ns.Voice(self:GetParent().item)) end)
    row.hear:SetPoint("RIGHT", -8, 0)
    sc.rows[i] = row
    return row
end

local function Fill(sc)
    local found = D.Find(query)
    local y = 0
    for i, it in ipairs(found) do
        local row = Row(sc, i)
        row.item = it
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", 0, -y)
        U.Target(row.ar)     -- the language may have changed since the row was made
        U.Target(row.from)
        row.ar:SetText(it.s)
        row.tr:SetText(it.t)
        row.m:SetText(it.m)
        local L = ns.Lang().lesson[it.lesson]
        row.from:SetText(("Contract %d  ·  %s"):format(L.i, L.t))
        local h = math.max(2 + U.Fit(row.ar, 340), 10 + U.Fit(row.tr, 210), 10 + U.Fit(row.m, 270) + 2 + U.Fit(row.from, 270))
        row:SetHeight(math.max(60, math.ceil(h + 6)))
        y = y + row:GetHeight() + 4
        row:Show()
    end
    for i = #found + 1, #(sc.rows or {}) do sc.rows[i]:Hide() end
    if not sc.none then
        sc.none = U.Text(sc.child, 17, U.FADED)
        sc.none:SetPoint("TOPLEFT", 0, 0)
        sc.none:SetText("No matches yet. Try another spelling.")
    end
    sc.none:SetShown(#found == 0)
    sc:SetContentHeight(math.max(30, y))
    sc:ToTop()
    return #found
end

local function Page(page)
    if page.holder then page.holder:Hide() end
    ns.Practice.Hide()
    local h = CreateFrame("Frame", nil, page)
    h:SetAllPoints()
    page.holder = h
    local title = U.Text(h, 30, U.INK)
    title:SetPoint("TOPLEFT", 24, -20)
    title:SetText("Dictionary")
    local about = U.Text(h, 15, U.FADED)
    about:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -4)
    about:SetText("Every word and phrase in the course. Search by meaning or by how it's read.")
    local box = CreateFrame("EditBox", "SirrSearch", h, "InputBoxTemplate")
    box:SetSize(360, 32)
    box:SetPoint("TOPLEFT", 30, -110)
    box:SetAutoFocus(false)
    box:SetText(query)
    local sc = U.Scroll(h)
    sc:SetPoint("TOPLEFT", 24, -154)
    sc:SetPoint("BOTTOMRIGHT", -24, 18)
    sc.child:SetWidth(960)
    local count = U.Text(h, 15, U.FADED)
    count:SetPoint("LEFT", box, "RIGHT", 16, 0)
    local function Update()
        query = box:GetText() or ""
        count:SetText(Fill(sc) .. " words")
    end
    box:SetScript("OnTextChanged", Update)
    box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    box:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    Update()
end

B.AddPage("dictionary", "Dictionary", Page, 50)
