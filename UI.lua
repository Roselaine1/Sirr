-- Sirr — the book: its window, tabs, and the small pieces every page is built from.
-- Sirr's own text is written in Fonts\SirrText.ttf (ns.TextFont); text in the language being learnt
-- in the language's font (ns.TargetFont: Arabic's has every word of its course ready-typeset).
-- The window fits your screen (a 4K TV included), and Window size in the settings changes it.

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
    fs.size = size or 16
    fs.base = fs.size
    if fs:SetFont(ns.TextFont(), fs.size, "") then fs.path = ns.TextFont() else fs:SetFontObject(GameFontHighlight) end
    local c = color or U.INK
    fs:SetTextColor(c[1], c[2], c[3], c[4] or 1)
    fs:SetJustifyH(justify or "LEFT")
    fs:SetJustifyV("TOP")
    fs:SetWordWrap(true)
    return fs
end

-- Puts a text in the font of the language being learnt (or back in Sirr's own), at its size or a new one.
-- If the language's font file won't load (a module moved or half installed), Sirr's own font is used,
-- so the text never ends up with no font at all.
function U.Target(fs, size, own)
    fs.size = size or fs.base or fs.size or 16
    fs.base = fs.size
    fs.target = nil
    if not own and fs:SetFont(ns.TargetFont(), fs.size, "") then
        -- (a language's own font, its script: shrinks only down to 26)
        fs.path, fs.target = ns.TargetFont(), ns.TargetFont() ~= ns.TextFont()
    elseif fs:SetFont(ns.TextFont(), fs.size, "") then
        fs.path = ns.TextFont()
    else
        fs.path = nil
        fs:SetFontObject(GameFontHighlight)
    end
    return fs
end

-- A text in the language being learnt.
function U.TText(parent, size, color, justify)
    return U.Target(U.Text(parent, size, color, justify))
end

-- === TEXT THAT FITS ===================================================================
-- Nothing is cut short with "...": a long text shrinks, down to 14 (Sirr's text) or 26 (a
-- language's own big text, which may hold Arabic), and past that it wraps onto more lines, and
-- the page makes room for them. Heights come from the lines a text really takes at its width,
-- measured with its font (lines are 1.76 times the font size: Amiri's, and every Sirr font's).
U.LINE = 1.76
U.MIN_TEXT, U.MIN_TARGET = 14, 26
-- Texts are measured as if 10% narrower than they are: drawn small (a 720p screen, Window size at
-- its least), each letter is rounded to whole pixels and a line comes out a little wider.
U.SLACK = 0.9

-- A width is measured once per font, size and text, then kept (a page laid out again, or the
-- same search in the Dictionary, measures nothing again); past WIDTHS_KEPT the kept ones are dropped.
local scratch      -- an invisible text for measuring
local scratchPath, scratchSize   -- the font it's set in now
local widths, kept = {}, 0
U.WIDTHS_KEPT = 4000
function U.ForgetWidths() widths, kept = {}, 0 end
function U.WidthsKept() return kept end
local function Width(path, size, text)
    if not path then return #text * size * 0.5 end
    local key = path .. "\0" .. size .. "\0" .. text
    local w = widths[key]
    if w then return w end
    if not scratch then
        scratch = UIParent:CreateFontString(nil, "OVERLAY")
        scratch:SetPoint("TOPLEFT", UIParent, "BOTTOMRIGHT", 100, -100)
        scratch:SetAlpha(0)
    end
    if path ~= scratchPath or size ~= scratchSize then
        if not scratch:SetFont(path, size, "") then
            scratchPath, scratchSize = nil, nil
            return #text * size * 0.5     -- (not kept: the font may load later)
        end
        scratchPath, scratchSize = path, size
    end
    scratch:SetText(text)
    w = tonumber(scratch:GetUnboundedStringWidth()) or #text * size * 0.5
    if kept >= U.WIDTHS_KEPT then widths, kept = {}, 0 end
    widths[key], kept = w, kept + 1
    return w
end
U.Width = Width

-- The lines a text takes at a width (and its size): broken at spaces, as the game wraps.
function U.Lines(fs, width, size)
    local text = fs:GetText() or ""
    size = size or fs.size
    if text == "" then return 1 end
    local n = 0
    for para in (text .. "\n"):gmatch("(.-)\n") do
        n = n + 1
        if width and width > 0 then
            local cur, pos = nil, 1
            while pos <= #para + 1 do
                local stop = para:find(" ", pos, true) or (#para + 1)
                local word = para:sub(pos, stop - 1)
                local try = cur and (cur .. " " .. word) or word
                if cur and Width(fs.path, size, try) > width * U.SLACK then
                    n = n + 1
                    cur = word
                else
                    cur = try
                end
                pos = stop + 1
            end
        end
    end
    return n
end

-- How tall a text is at a width (with 3% to spare: drawn small, line heights round up too).
function U.Height(fs, width) return U.Lines(fs, width) * fs.size * U.LINE * 1.03 end

-- Its widest line, unwrapped.
local function Longest(fs, size)
    local most = 0
    for para in ((fs:GetText() or "") .. "\n"):gmatch("(.-)\n") do most = math.max(most, Width(fs.path, size, para)) end
    return most
end
function U.Longest(fs) return Longest(fs, fs.base or fs.size) end

-- Shrinks a text (from its own size, down to the minimum) so it fits the width on one line. If it
-- won't fit even at the minimum, it wraps instead: at its own size (Sirr's text), or at the
-- minimum (a language's own script, or small: so it takes as few lines as it can). Returns its
-- height. (Paragraphs that are meant to wrap use U.Height, not this.)
function U.Fit(fs, width, small)
    local base = fs.base or fs.size
    local least = math.min(base, fs.target and U.MIN_TARGET or U.MIN_TEXT)
    local size = base
    if fs.path then
        while size > least and Longest(fs, size) > width * U.SLACK do size = size - 1 end
        if Longest(fs, size) > width * U.SLACK and not (fs.target or small) then size = base end
        if size ~= fs.size then fs:SetFont(fs.path, size, "") end
    end
    fs.size = size
    return U.Height(fs, width)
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

-- A frame whose OnClick handlers are always safe handlers (ns.Safe), however they're set later:
-- one that fails reports its first error and the next click still works.
function U.SafeClicks(f)
    local set = f.SetScript
    f.SetScript = function(self, what, fn)
        if what == "OnClick" and type(fn) == "function" then fn = ns.Safe(fn) end
        return set(self, what, fn)
    end
    return f
end

-- A button. style: "main" (wine, for the thing to do next), "plain" (paper), or "tab". Its label
-- shrinks to fit (down to 14), then wraps, and the button grows taller for it: never cut short.
-- A button is at least as tall as a line of its label. Changed its width? Call b:Fit().
function U.Button(parent, text, w, h, onClick, style, size)
    local b = CreateFrame("Button", nil, parent)
    size = size or 16
    b.minH = math.max(h or 30, math.ceil(size * U.LINE + 2))
    b:SetSize(w or 120, b.minH)
    style = style or "plain"
    local bg = style == "main" and U.WINE or { 0.86, 0.78, 0.62 }
    b.bg = U.Tex(b, "BACKGROUND", bg[1], bg[2], bg[3], 1)
    b.bg:SetAllPoints()
    U.Border(b, U.INK[1], U.INK[2], U.INK[3], 0.45)
    local hl = U.Tex(b, "HIGHLIGHT", 1, 0.9, 0.6, 0.18)
    hl:SetAllPoints()
    b.text = U.Text(b, size, style == "main" and { 1, 0.95, 0.88 } or U.INK, "CENTER")
    b.text:SetPoint("LEFT", 6, 0)
    b.text:SetPoint("RIGHT", -6, 0)
    b.text:SetJustifyV("MIDDLE")
    b.Fit = function(self)
        local need = U.Fit(self.text, (self:GetWidth() or 120) - 12)
        self:SetHeight(math.max(self.minH, math.ceil(need + 4)))
        return self:GetHeight()
    end
    b.SetLabel = function(self, t) self.text:SetText(t or ""); self:Fit() end
    b:SetLabel(text)
    -- (a click handler set later, b:SetScript("OnClick", fn), is made safe the same way)
    U.SafeClicks(b)
    b:SetScript("OnClick", function(self, ...) if onClick then onClick(self, ...) end end)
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

-- A framed picture (a language's scene or word picture) drawn on the card itself, size x size,
-- with an ink border (a little darker than the cards', so it holds against pale pictures). Textures on the card, not a child frame: regions draw under
-- child frames, so a frame of its own would hide the card's text. pic:Set(path) shows it (path: a
-- texture without its extension), pic:Set(nil) hides it and its border. Place it with SetPoint.
function U.Picture(parent, size)
    local pic = parent:CreateTexture(nil, "ARTWORK")
    pic:SetSize(size, size)
    pic.picture = true                  -- (tools/check_layout.py: text over it is a problem)
    local function Edge(a, b, w, h)
        local e = U.Tex(parent, "OVERLAY", U.INK[1], U.INK[2], U.INK[3], 0.4)
        e:SetPoint(a, pic, a); e:SetPoint(b, pic, b)
        if w then e:SetWidth(w) else e:SetHeight(h) end
        e.picture = true
        return e
    end
    pic.edges = { Edge("TOPLEFT", "TOPRIGHT", nil, 2), Edge("BOTTOMLEFT", "BOTTOMRIGHT", nil, 2),
        Edge("TOPLEFT", "BOTTOMLEFT", 2), Edge("TOPRIGHT", "BOTTOMRIGHT", 2) }
    pic.Set = function(self, path)
        if path then self:SetTexture(path); self:Show() else self:Hide() end
        for _, e in ipairs(self.edges) do if path then e:Show() else e:Hide() end end
    end
    pic:Set(nil)
    return pic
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
local current, currentArgs
local switch = {}   -- the header's language buttons, by language id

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

-- A core page: key, its tab's label (nil: no tab), and fn(page frame, ...) that fills it.
function B.AddPage(key, label, fill, order)
    pages[key] = { key = key, label = label, fill = fill, order = order or 50 }
end
function B.IsCorePage(key) return pages[key] ~= nil end

-- A page by key: the core's, or a tab of the current language.
local function Page(key)
    local def = ns.Lang()
    if not def then return key == "nolang" and pages.nolang or nil end
    if key == "nolang" then return nil end
    if pages[key] then return pages[key] end
    for _, t in ipairs(def.tabs or {}) do if t.key == key then return t end end
end
function B.HasPage(key) return Page(key) ~= nil end
-- A page's frame, once it has been shown (the layout check runs exercises on it).
function B.PageFrame(key) local p = Page(key); return p and p.frame end

local function Header()
    local h = CreateFrame("Frame", nil, book)
    book.head = h
    h:SetPoint("TOPLEFT", 0, 0)
    h:SetPoint("TOPRIGHT", 0, 0)
    h:SetHeight(96)
    h:EnableMouse(true)
    h:RegisterForDrag("LeftButton")
    h:SetScript("OnDragStart", function() book:StartMoving() end)
    h:SetScript("OnDragStop", function() book:StopMovingOrSizing() end)
    book.title = U.Text(h, 34, U.GOLD)
    book.title:SetPoint("TOPLEFT", 22, -11)
    book.title:SetText("Sirr")
    book.mark = U.Text(h, 34, U.GOLD)        -- the language's own word for it (Arabic: سِرّ)
    book.mark:SetPoint("LEFT", book.title, "RIGHT", 14, 0)
    book.sub = U.Text(h, 14, { 0.85, 0.75, 0.62 })
    book.sub:SetPoint("TOPLEFT", book.title, "BOTTOMLEFT", 2, 0)   -- (its line ends above the tabs)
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
    local close = U.Button(h, "✕", 34, 30, function() book:Hide() end)
    close:SetPoint("TOPRIGHT", -14, -14)
end

-- The language switch: a button for each language, the current one on paper. A language that
-- registers after the book was made gets its button the next time the header is drawn.
local function Switch()
    for _, b in pairs(switch) do b:Hide() end
    local cur, prev = ns.Lang(), nil
    for _, def in ipairs(ns.Langs) do
        local b = switch[def.id]
        if not b then
            local id = def.id
            b = U.Button(book.head, def.name, 100, 28, function() if ns.Lang() and ns.Lang().id ~= id then ns.SetLang(id) end end, "tab", 16)
            switch[id] = b
        end
        b.text:SetText(def.name)
        b:SetWidth(math.max(90, math.min(200, U.Longest(b.text) + 28)))
        b:SetLabel(def.name)
        b:ClearAllPoints()
        if prev then b:SetPoint("LEFT", prev, "RIGHT", 6, 0) else b:SetPoint("LEFT", book.mark, "RIGHT", 26, 0) end
        local on = def == cur
        b.bg:SetVertexColor(on and U.PAPER[1] or 0.22, on and U.PAPER[2] or 0.14, on and U.PAPER[3] or 0.14, 1)
        U.SetBorderColor(b, on and U.GOLD or { 0.42, 0.32, 0.19 }, on and 1 or 0.8)
        local c = on and U.INK or { 0.80, 0.72, 0.56 }
        b.text:SetTextColor(c[1], c[2], c[3])
        b:Show()
        prev = b
    end
end

function B.UpdateHeader()
    if not book then return end
    Switch()
    local def = ns.Lang()
    U.Target(book.mark)
    book.mark:SetText(def and def.text.mark or "")
    book.sub:SetText(def and (def.text.tagline or (def.name .. ", one contract at a time")) or "Learn a language, one contract at a time")
    local db = ns.P()
    local lv = ns.Level()
    book.rank:SetText(("Level %d  ·  %s"):format(lv, ns.Rank()))
    book.fill:SetWidth(math.max(1, 260 * ((lv >= 60) and 1 or (db.xp % 100) / 100)))
    local streak = ns.Streak()
    local due = #ns.Due()
    book.meta:SetText(("%d XP  ·  %s  ·  %s"):format(db.xp, streak > 0 and (streak .. "-day streak") or "no streak yet",
        due > 0 and (due .. " to review") or "review up to date"))
    if tabs.review then tabs.review:SetLabel(due > 0 and ("Review (" .. due .. ")") or "Review") end
end

-- The tab row: the core's tabs and the current language's, in order (none without a language).
local function Tabs()
    local list = {}
    if ns.Lang() then
        for _, p in pairs(pages) do if p.label then list[#list + 1] = p end end
        for _, t in ipairs(ns.Lang().tabs or {}) do list[#list + 1] = t end
    end
    table.sort(list, function(a, b) return a.order < b.order end)
    for _, t in pairs(tabs) do t:Hide() end
    -- as wide as fits: 150 each, narrower when a language brings more tabs
    local step = math.min(156, math.floor((W - 40) / math.max(1, #list)))
    local x = 20
    for _, p in ipairs(list) do
        local t = tabs[p.key]
        if not t then
            local key = p.key
            t = U.Button(book, p.label, 150, 34, function() B.Show(key) end, "tab", 17)
            tabs[key] = t
        end
        t:SetWidth(step - 6)
        t:SetLabel(p.label)
        t:ClearAllPoints()
        t:SetPoint("TOPLEFT", x, -100)
        t:Show()
        x = x + step
    end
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

    content = CreateFrame("Frame", nil, book)
    content:SetPoint("TOPLEFT", 14, -134)
    content:SetPoint("BOTTOMRIGHT", -14, 14)
    local paper = U.Tex(content, "BACKGROUND", U.PAPER[1], U.PAPER[2], U.PAPER[3], 1)
    paper:SetAllPoints()

    book:SetScript("OnShow", ns.Safe(function() Fit(); B.UpdateHeader(); ns.Fire("BOOK") end))
    book:SetScript("OnHide", ns.Safe(function() ns.Speech.Stop() end))
    if UISpecialFrames then table.insert(UISpecialFrames, "SirrBook") end
    ns.On("DISPLAY_SIZE_CHANGED", Fit)
    ns.On("UI_SCALE_CHANGED", Fit)
end

-- Every page frame made so far (core pages and every language's tabs), to hide the others.
local frames = {}
local function FrameOf(p)
    if not p.frame then
        p.frame = CreateFrame("Frame", nil, content)
        p.frame:SetAllPoints(content)
        p.frame:Hide()
        frames[#frames + 1] = p.frame
    end
    return p.frame
end

-- Shows a page (and fills it again, so it's always up to date). With no language loaded, every
-- page is the "install a language" page.
function B.Show(key, ...)
    if not book then Build() end
    if not ns.Lang() then key = "nolang" end
    local p = Page(key)
    if not p then return end
    local f = FrameOf(p)
    for _, other in ipairs(frames) do if other ~= f then other:Hide() end end
    current, currentArgs = key, key == "lesson" and { ... } or nil
    f:Show()
    p.fill(f, ...)
    if not book:IsShown() then book:Show() end
    Tabs()
    B.UpdateHeader()
end

-- Opens at Home, or where you were (a lesson page again, with its test's bookmark).
function B.Open(key) B.Show(key or "home") end
function B.Toggle()
    if book and book:IsShown() then
        book:Hide()
    elseif current == "lesson" and currentArgs then
        B.Show("lesson", unpack(currentArgs))
    else
        B.Open(current)
    end
end
function B.IsOpen() return book and book:IsShown() or false end
function B.Current() return current end
function B.Frame() return book end

-- Core alone (or every module refused): say how to add a language, and why a module didn't load.
B.AddPage("nolang", nil, function(page)
    if page.holder then page.holder:Hide() end
    local h = CreateFrame("Frame", nil, page)
    h:SetAllPoints()
    page.holder = h
    local title = U.Text(h, 30, U.INK)
    title:SetPoint("TOPLEFT", 40, -40)
    title:SetText("Install a language")
    local about = U.Text(h, 18, U.INK)
    about:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -14); about:SetWidth(900)
    about:SetText("Sirr is the book; each language is its own addon. Clone a language module (for example "
        .. "Sirr_Arabic) into the AddOns folder next to Sirr with GitHub Desktop, then restart the game.")
    local why = U.Text(h, 17, U.BAD)
    why:SetPoint("TOPLEFT", about, "BOTTOMLEFT", 0, -24); why:SetWidth(900)
    why:SetText(table.concat(ns.FailedLines(), "\n"))
end)

-- A new language: the same page again, in that language (a lesson page goes back to the map).
ns.Listen("LANG", function()
    if not book then return end
    if not B.HasPage(current) then current = nil end
    if book:IsShown() then
        B.Show(not current and "home" or current ~= "lesson" and current or "contracts")
    else
        Tabs()
    end
end)
ns.Listen("XP", function() B.UpdateHeader() end)

-- Combat: the book gets out of the way (a contract test keeps its bookmark). It stays shut after;
-- the minimap button opens it again where you were.
ns.On("PLAYER_REGEN_DISABLED", function()
    if book and book:IsShown() then book:Hide() end
end)
