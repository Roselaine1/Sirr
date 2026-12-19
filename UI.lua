-- Sirr — the book: its window, tabs, and the small pieces every page is built from.
-- Text that may hold Arabic always uses the addon's own font (Fonts\SirrNaskh.ttf), where every
-- Arabic word of the course is ready-typeset. The window fits your screen (a 4K TV included),
-- and Window size in the settings makes it bigger or smaller.

local _, ns = ...
local U = {}
ns.UI = U

U.INK = { 0.19, 0.10, 0.06 }
U.FADED = { 0.45, 0.34, 0.24 }
U.WINE = { 0.52, 0.10, 0.22 }
U.GOLD = { 0.88, 0.70, 0.32 }
U.PAPER = { 0.94, 0.88, 0.75 }
U.LEATHER = { 0.10, 0.06, 0.07 }
U.OK = { 0.12, 0.45, 0.22 }
U.BAD = { 0.66, 0.14, 0.12 }
local WHITE = "Interface\\Buttons\\WHITE8X8"

function U.Tex(parent, layer, r, g, b, a)
    local t = parent:CreateTexture(nil, layer or "ARTWORK")
    t:SetTexture(WHITE)
    t:SetVertexColor(r or 1, g or 1, b or 1, a or 1)
    return t
end

function U.Text(parent, size, color, justify)
    local fs = parent:CreateFontString(nil, "OVERLAY")
    if not fs:SetFont(ns.FONT, size or 16, "") then fs:SetFontObject(GameFontHighlight) end
    local c = color or U.INK
    fs:SetTextColor(c[1], c[2], c[3], c[4] or 1)
    fs:SetJustifyH(justify or "LEFT")
    fs:SetJustifyV("TOP")
    fs:SetWordWrap(true)
    return fs
end

function U.Border(f, r, g, b, a, size)
    size = size or 1
    local t = U.Tex(f, "BORDER", r, g, b, a)
    t:SetPoint("TOPLEFT"); t:SetPoint("TOPRIGHT"); t:SetHeight(size)
    local bt = U.Tex(f, "BORDER", r, g, b, a)
    bt:SetPoint("BOTTOMLEFT"); bt:SetPoint("BOTTOMRIGHT"); bt:SetHeight(size)
    local l = U.Tex(f, "BORDER", r, g, b, a)
    l:SetPoint("TOPLEFT"); l:SetPoint("BOTTOMLEFT"); l:SetWidth(size)
    local rt = U.Tex(f, "BORDER", r, g, b, a)
    rt:SetPoint("TOPRIGHT"); rt:SetPoint("BOTTOMRIGHT"); rt:SetWidth(size)
    f.edges = { t, bt, l, rt }
end

function U.SetBorderColor(f, c, a)
    for _, e in ipairs(f.edges or {}) do e:SetVertexColor(c[1], c[2], c[3], a or 1) end
end

-- A button. style: "main" (wine, for the thing to do next), "plain" (paper), or "tab".
function U.Button(parent, text, w, h, onClick, style, size)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(w or 120, h or 30)
    style = style or "plain"
    local bg = style == "main" and U.WINE or { 0.86, 0.78, 0.62 }
    b.bg = U.Tex(b, "BACKGROUND", bg[1], bg[2], bg[3], 1)
    b.bg:SetAllPoints()
    U.Border(b, U.INK[1], U.INK[2], U.INK[3], 0.45)
    local hl = U.Tex(b, "HIGHLIGHT", 1, 0.9, 0.6, 0.18)
    hl:SetAllPoints()
    b.text = U.Text(b, size or 16, style == "main" and { 1, 0.95, 0.88 } or U.INK, "CENTER")
    b.text:SetPoint("LEFT", 6, 0)
    b.text:SetPoint("RIGHT", -6, 0)
    b.text:SetJustifyV("MIDDLE")
    b.text:SetText(text or "")
    b.SetLabel = function(self, t) self.text:SetText(t or "") end
    b:SetScript("OnClick", ns.Safe(function(self, ...) if onClick then onClick(self, ...) end end))
    b:SetScript("OnEnable", function(self) self:SetAlpha(1) end)
    b:SetScript("OnDisable", function(self) self:SetAlpha(0.45) end)
    b.style = style
    return b
end

-- Colours a button as a right (green) or wrong (red) answer, or back to normal.
function U.Mark(b, how)
    local c = how == "right" and U.OK or how == "wrong" and U.BAD or (b.style == "main" and U.WINE or { 0.86, 0.78, 0.62 })
    b.bg:SetVertexColor(c[1], c[2], c[3], 1)
    local t = (how or b.style == "main") and { 1, 0.97, 0.9 } or U.INK
    b.text:SetTextColor(t[1], t[2], t[3])
end

-- A box of paper with a thin border (cards).
function U.Card(parent, w, h)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(w, h)
    local bg = U.Tex(f, "BACKGROUND", 0.98, 0.94, 0.85, 1)
    bg:SetAllPoints()
    U.Border(f, U.INK[1], U.INK[2], U.INK[3], 0.25)
    return f
end

-- A scrolling area: put things on .child, then call :SetContentHeight(h).
function U.Scroll(parent)
    local sf = CreateFrame("ScrollFrame", nil, parent)
    local child = CreateFrame("Frame", nil, sf)
    child:SetSize(10, 10)
    sf:SetScrollChild(child)
    sf.child = child
    sf.offset = 0
    sf:EnableMouseWheel(true)
    sf:SetScript("OnMouseWheel", function(self, delta)
        local view = tonumber(self:GetHeight()) or 0
        local most = math.max(0, (self.contentHeight or 0) - view)
        self.offset = math.max(0, math.min(most, self.offset - delta * 60))
        self:SetVerticalScroll(self.offset)
    end)
    sf:SetScript("OnSizeChanged", function(self, w) self.child:SetWidth(w) end)
    function sf.SetContentHeight(self, h)
        self.contentHeight = h
        self.child:SetHeight(math.max(1, h))
    end
    function sf.ToTop(self)
        self.offset = 0
        self:SetVerticalScroll(0)
    end
    return sf
end

-- Hides and forgets everything that was put on a frame (pages are rebuilt each time).
function U.Clear(f)
    for _, kid in ipairs({ f:GetChildren() }) do kid:Hide() kid:ClearAllPoints() end
    for _, r in ipairs({ f:GetRegions() }) do r:Hide() end
end

-- === THE BOOK =========================================================================

local B = {}
ns.Book = B

local W, H = 1040, 720
local book, content
local pages, tabs = {}, {}
local current

-- The size on screen: readable at any resolution (a 4K TV included), never bigger than it.
local function Fit()
    if not book then return end
    local sh = UIParent:GetHeight() or 768
    local sw = UIParent:GetWidth() or 1024
    local s = math.max(0.6, math.min(3, sh / 820)) * math.max(0.5, math.min(2, ns.S().scale or 1))
    s = math.min(s, sw * 0.98 / W, sh * 0.96 / H)
    book:SetScale(math.max(0.2, s))
end
B.Fit = Fit

-- A page: key, its tab's label (nil: no tab), and fn(page frame, ...) that fills it.
function B.AddPage(key, label, fill, order)
    pages[key] = { key = key, label = label, fill = fill, order = order or 50 }
end

local function Header()
    local h = CreateFrame("Frame", nil, book)
    h:SetPoint("TOPLEFT", 0, 0)
    h:SetPoint("TOPRIGHT", 0, 0)
    h:SetHeight(96)
    h:EnableMouse(true)
    h:RegisterForDrag("LeftButton")
    h:SetScript("OnDragStart", function() book:StartMoving() end)
    h:SetScript("OnDragStop", function() book:StopMovingOrSizing() end)
    book.title = U.Text(h, 34, U.GOLD)
    book.title:SetPoint("TOPLEFT", 22, -14)
    book.title:SetText("Sirr  " .. (ns.UI_AR["سِرّ"] or ""))
    book.sub = U.Text(h, 14, { 0.85, 0.75, 0.62 })
    book.sub:SetPoint("TOPLEFT", book.title, "BOTTOMLEFT", 2, -2)
    book.sub:SetText("The secret script: Arabic, one contract at a time")
    book.rank = U.Text(h, 16, { 0.97, 0.9, 0.78 }, "RIGHT")
    book.rank:SetPoint("TOPRIGHT", -60, -16)
    book.bar = U.Tex(h, "ARTWORK", 1, 1, 1, 0.12)
    book.bar:SetPoint("TOPRIGHT", book.rank, "BOTTOMRIGHT", 0, -6)
    book.bar:SetSize(260, 8)
    book.fill = U.Tex(h, "OVERLAY", U.GOLD[1], U.GOLD[2], U.GOLD[3], 1)
    book.fill:SetPoint("LEFT", book.bar, "LEFT")
    book.fill:SetSize(1, 8)
    book.meta = U.Text(h, 14, { 0.85, 0.75, 0.62 }, "RIGHT")
    book.meta:SetPoint("TOPRIGHT", book.bar, "BOTTOMRIGHT", 0, -6)
    local close = U.Button(h, "X", 34, 30, function() book:Hide() end)
    close:SetPoint("TOPRIGHT", -14, -14)
end

function B.UpdateHeader()
    if not book then return end
    local db = ns.P()
    local lv = ns.Level()
    book.rank:SetText(("Level %d  ·  %s"):format(lv, ns.Rank()))
    book.fill:SetWidth(math.max(1, 260 * ((lv >= 60) and 1 or (db.xp % 100) / 100)))
    local streak = ns.Streak()
    local due = #ns.Due()
    book.meta:SetText(("%d XP  ·  %s  ·  %s"):format(db.xp, streak > 0 and (streak .. "-day streak") or "no streak yet",
        due > 0 and (due .. " to review") or "review up to date"))
    for key, t in pairs(tabs) do
        if key == "review" then t:SetLabel(due > 0 and ("Review (" .. due .. ")") or "Review") end
    end
end

local function TabLook()
    for key, t in pairs(tabs) do
        local on = key == current or (key == "contracts" and (current == "lesson" or current == "practice"))
        t.bg:SetVertexColor(on and U.PAPER[1] or 0.22, on and U.PAPER[2] or 0.14, on and U.PAPER[3] or 0.14, 1)
        local c = on and U.INK or { 0.92, 0.84, 0.72 }
        t.text:SetTextColor(c[1], c[2], c[3])
    end
end

local function Build()
    book = CreateFrame("Frame", "SirrBook", UIParent)
    book:SetSize(W, H)
    book:SetPoint("CENTER")
    book:SetFrameStrata("HIGH")
    book:SetToplevel(true)
    book:SetMovable(true)
    book:SetClampedToScreen(true)
    book:EnableMouse(true)
    book:Hide()
    local bg = U.Tex(book, "BACKGROUND", U.LEATHER[1], U.LEATHER[2], U.LEATHER[3], 0.98)
    bg:SetAllPoints()
    U.Border(book, U.GOLD[1], U.GOLD[2], U.GOLD[3], 0.7, 2)
    Header()

    -- the tabs
    local list = {}
    for _, p in pairs(pages) do if p.label then list[#list + 1] = p end end
    table.sort(list, function(a, b) return a.order < b.order end)
    local x = 20
    for _, p in ipairs(list) do
        local t = U.Button(book, p.label, 150, 34, function() B.Show(p.key) end, "tab", 17)
        t:SetPoint("TOPLEFT", x, -100)
        tabs[p.key] = t
        x = x + 156
    end

    content = CreateFrame("Frame", nil, book)
    content:SetPoint("TOPLEFT", 14, -134)
    content:SetPoint("BOTTOMRIGHT", -14, 14)
    local paper = U.Tex(content, "BACKGROUND", U.PAPER[1], U.PAPER[2], U.PAPER[3], 1)
    paper:SetAllPoints()
    for key, p in pairs(pages) do
        local f = CreateFrame("Frame", nil, content)
        f:SetAllPoints(content)
        f:Hide()
        p.frame = f
        p.key = key
    end

    book:SetScript("OnShow", function() Fit(); B.UpdateHeader() end)
    book:SetScript("OnHide", function() ns.Speech.Stop() end)
    if UISpecialFrames then table.insert(UISpecialFrames, "SirrBook") end
    ns.On("DISPLAY_SIZE_CHANGED", Fit)
    ns.On("UI_SCALE_CHANGED", Fit)
end

-- Shows a page (and fills it again, so it's always up to date).
function B.Show(key, ...)
    if not book then Build() end
    local p = pages[key]
    if not p then return end
    for _, other in pairs(pages) do if other.frame and other ~= p then other.frame:Hide() end end
    current = key
    p.frame:Show()
    p.fill(p.frame, ...)
    if not book:IsShown() then book:Show() end
    TabLook()
    B.UpdateHeader()
end

function B.Open(key) B.Show(key or "contracts") end
function B.Toggle()
    if book and book:IsShown() then book:Hide() else B.Open(current == "lesson" and "contracts" or current or "contracts") end
end
function B.IsOpen() return book and book:IsShown() or false end
function B.Current() return current end
function B.Frame() return book end

ns.Listen("XP", function() B.UpdateHeader() end)
