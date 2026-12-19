-- Sirr — the tracing pad. Draw over a faint letter with the mouse (hold the left button). Pick
-- the letter and its shape (alone, start, middle, end); Undo takes back the last stroke. Start on
-- the right; body first, dots and marks last. Each traced shape is worth 3 XP.
-- Part of Arabic: a tab it brings to the book (it reaches the core only through Sirr).

local _, ns = ...
local A = ns.Arabic or {}
ns.Arabic = A
local T = {}
A.Trace = T

local INK_THICK = 9
local DOT = "Interface\\CHARACTERFRAME\\TempPortraitAlphaMask" -- a white disc
local pad, strokes, drawing
local letter, form = 1, 1
local FORMS = { "Alone", "Start", "Middle", "End" }

local function Cursor()
    local x, y = GetCursorPosition()
    local s = pad:GetEffectiveScale()
    return x / s - (pad:GetLeft() or 0), y / s - (pad:GetBottom() or 0)
end

local pool = { lines = {}, dots = {} }
local function Line()
    local l = table.remove(pool.lines) or pad:CreateLine(nil, "OVERLAY")
    l:SetThickness(INK_THICK)
    local U = Sirr.UI
    l:SetColorTexture(U.WINE[1], U.WINE[2], U.WINE[3], 0.95)
    l:Show()
    return l
end
local function Dot(x, y)
    local d = table.remove(pool.dots) or pad:CreateTexture(nil, "OVERLAY")
    local U = Sirr.UI
    d:SetTexture(DOT)
    d:SetVertexColor(U.WINE[1], U.WINE[2], U.WINE[3], 0.95)
    d:SetSize(INK_THICK, INK_THICK)
    d:ClearAllPoints()
    d:SetPoint("CENTER", pad, "BOTTOMLEFT", x, y)
    d:Show()
    return d
end

local function DropStroke(s)
    for _, l in ipairs(s.lines) do l:Hide(); pool.lines[#pool.lines + 1] = l end
    for _, d in ipairs(s.dots) do d:Hide(); pool.dots[#pool.dots + 1] = d end
end

function T.Undo()
    local s = table.remove(strokes or {})
    if s then DropStroke(s) end
end

function T.Clear()
    while strokes and #strokes > 0 do T.Undo() end
end

function T.Strokes() return strokes and #strokes or 0 end

local function Add(x, y)
    local s = drawing
    local last = s.pts[#s.pts]
    if last and (x - last[1]) ^ 2 + (y - last[2]) ^ 2 < 9 then return end
    if last then
        local l = Line()
        l:SetStartPoint("BOTTOMLEFT", pad, last[1], last[2])
        l:SetEndPoint("BOTTOMLEFT", pad, x, y)
        s.lines[#s.lines + 1] = l
    end
    s.dots[#s.dots + 1] = Dot(x, y)
    s.pts[#s.pts + 1] = { x, y }
end

function T.Begin()
    drawing = { pts = {}, lines = {}, dots = {} }
    strokes[#strokes + 1] = drawing
    Add(Cursor())
end
function T.Move() if drawing then Add(Cursor()) end end
function T.End() drawing = nil end

function A.TracePage(page, c, f)
    local U, B = Sirr.UI, Sirr.Book
    if page.holder then page.holder:Hide() end
    Sirr.Practice.Hide()
    if c then for i, L in ipairs(ns.LETTERS) do if L.c == c then letter = i end end end
    if f then form = f end
    local h = CreateFrame("Frame", nil, page)
    h:SetAllPoints()
    page.holder = h
    local L = ns.LETTERS[letter]
    local title = U.Text(h, 30, U.INK)
    title:SetPoint("TOPLEFT", 24, -20)
    title:SetText("Trace the letters")
    local about = U.Text(h, 15, U.FADED)
    about:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -4); about:SetWidth(640)
    about:SetText("Hold the left mouse button and draw over the faint letter. Start on the right. Body first, dots and marks last.")

    -- the pad
    pad = CreateFrame("Frame", nil, h)
    pad:SetSize(640, 430)
    pad:SetPoint("TOPLEFT", 24, -112)
    local bg = U.Tex(pad, "BACKGROUND", 0.99, 0.96, 0.89, 1)
    bg:SetAllPoints()
    U.Border(pad, U.INK[1], U.INK[2], U.INK[3], 0.3)
    for i = 0, 30 do -- the dashed baseline
        local dash = U.Tex(pad, "BORDER", U.INK[1], U.INK[2], U.INK[3], 0.25)
        dash:SetSize(12, 2)
        dash:SetPoint("BOTTOMLEFT", 14 + i * 20, 150)
    end
    local ghostFrame = CreateFrame("Frame", nil, pad)
    ghostFrame:SetSize(640 / 2.4, 440 / 2.4)
    ghostFrame:SetPoint("CENTER", pad, "CENTER", 0, 0)
    ghostFrame:SetScale(2.4)
    pad.ghost = U.TText(ghostFrame, 100, { U.INK[1], U.INK[2], U.INK[3], 0.28 }, "CENTER")
    pad.ghost:SetPoint("CENTER", 0, 6)
    pad.ghost:SetText(L.forms[form])
    pad.ghost:SetShown(Sirr.S().guide ~= false)
    strokes = {}
    pool = { lines = {}, dots = {} }
    pad:EnableMouse(true)
    pad:SetScript("OnMouseDown", function(_, button) if button == "LeftButton" then T.Begin() end end)
    pad:SetScript("OnMouseUp", function() T.End() end)
    pad:SetScript("OnHide", function() T.End() end)
    pad:SetScript("OnUpdate", function() if drawing then
        if IsMouseButtonDown and not IsMouseButtonDown("LeftButton") then T.End() else T.Move() end
    end end)

    -- the controls
    local side = CreateFrame("Frame", nil, h)
    side:SetPoint("TOPLEFT", pad, "TOPRIGHT", 20, 0)
    side:SetSize(300, 440)
    local which = U.TText(side, 60, U.WINE, "CENTER")
    which:SetPoint("TOP", 0, 6); which:SetWidth(300)
    which:SetText(L.cs)
    local nm = U.Text(side, 18, U.INK, "CENTER")
    nm:SetPoint("TOP", 0, -100); nm:SetWidth(300)
    nm:SetText(("%s  ·  %s  ·  %s"):format(L.name, L.t, FORMS[form]))
    local prev = U.Button(side, "< Letter", 140, 32, function() letter = letter % 28 + 1; form = 1; B.Show("trace") end)
    prev:SetPoint("TOPLEFT", 0, -140)   -- the alphabet runs right to left: "back" is the next letter
    local nextB = U.Button(side, "Letter >", 140, 32, function() letter = (letter - 2) % 28 + 1; form = 1; B.Show("trace") end)
    nextB:SetPoint("LEFT", prev, "RIGHT", 10, 0)
    for i = 1, 4 do
        local b = U.Button(side, FORMS[i], 70, 30, function() form = i; B.Show("trace") end, i == form and "main" or "plain", 14)
        b:SetPoint("TOPLEFT", (i - 1) * 74, -182)
    end
    local hear = U.Button(side, "Hear it", 140, 32, function() Sirr.Speech.Say(L.n) end)
    hear:SetPoint("TOPLEFT", 0, -224)
    local guide = U.Button(side, Sirr.S().guide ~= false and "Guide: on" or "Guide: off", 140, 32, function(self)
        local s = Sirr.S()
        s.guide = s.guide == false
        pad.ghost:SetShown(s.guide)
        self:SetLabel(s.guide and "Guide: on" or "Guide: off")
    end)
    guide:SetPoint("LEFT", hear, "RIGHT", 10, 0)
    local undo = U.Button(side, "Undo", 140, 32, T.Undo)
    undo:SetPoint("TOPLEFT", 0, -264)
    local clear = U.Button(side, "Clear", 140, 32, T.Clear)
    clear:SetPoint("LEFT", undo, "RIGHT", 10, 0)
    local nextShape = U.Button(side, "Next shape  +3 XP", 290, 40, function()
        if T.Strokes() > 0 then Sirr.P().traced = (tonumber(Sirr.P().traced) or 0) + 1; Sirr.AddXP(3) end
        if form < 4 then form = form + 1 else letter = letter % 28 + 1; form = 1 end
        B.Show("trace")
    end, "main", 18)
    nextShape:SetPoint("TOPLEFT", 0, -310)
    local tip = U.Text(side, 14, U.FADED)
    tip:SetPoint("TOPLEFT", 0, -362); tip:SetWidth(296)
    tip:SetText(L.j and "Joins on both sides." or "Joins only to the letter before it.")
end

