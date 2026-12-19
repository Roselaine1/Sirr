-- A fake WoW: Forever for Sirr's offline tests: frames, fonts, lines, the text-to-speech voices,
-- the clock and the cursor. Just enough to load the addon, open every page and click through.

MOCK = { frames = {}, events = {}, errors = {}, spoken = {}, voices = {}, now = 1765000000, cursor = { 0, 0 },
         mouseDown = false, fontsSet = {}, addonDirs = {}, sounds = {}, soundChannels = {}, tickers = {},
         cond = {}, pos = { 100, 200 } }
local M = MOCK

local Obj = {}
local METHODS = {}
Obj.__index = function(self, k)
    local m = METHODS[k]
    if m then return m end
    if type(k) == "string" and k:match("^[A-Z]") then return function() end end -- anything else: does nothing
    return nil
end

local function New(kind, name, parent)
    local o = setmetatable({ __kind = kind, __shown = true, __scripts = {}, __points = {}, __parent = parent,
        __kids = {}, __regions = {}, __w = 100, __h = 100, __text = "", __level = 1, __scale = 1, __alpha = 1 }, Obj)
    if parent and parent.__kids then table.insert(parent.__kids, o) end
    if name then _G[name] = o; o.__name = name end
    M.frames[#M.frames + 1] = o
    o.__id = #M.frames
    return o
end
MOCK.New = New

function METHODS:Show()
    local was = self.__shown
    self.__shown = true
    if not was and self.__scripts.OnShow then self.__scripts.OnShow(self) end
end
function METHODS:Hide()
    local was = self.__shown
    self.__shown = false
    if was and self.__scripts.OnHide then self.__scripts.OnHide(self) end
end
function METHODS:SetShown(v) if v then self:Show() else self:Hide() end end
function METHODS:IsShown() return self.__shown end
function METHODS:IsVisible()
    local o = self
    while o do
        if not o.__shown then return false end
        o = o.__parent
    end
    return true
end
function METHODS:SetScript(n, fn) self.__scripts[n] = fn end
function METHODS:GetScript(n) return self.__scripts[n] end
function METHODS:HookScript(n, fn)
    local old = self.__scripts[n]
    self.__scripts[n] = function(...) if old then old(...) end; fn(...) end
end
function METHODS:RegisterEvent(e) M.events[e] = M.events[e] or {}; table.insert(M.events[e], self) end
function METHODS:SetPoint(...) table.insert(self.__points, { ... }) end
function METHODS:ClearAllPoints() self.__points = {} end
function METHODS:SetAllPoints(rel)
    self.__points = { { "TOPLEFT", rel or self.__parent, "TOPLEFT", 0, 0 }, { "BOTTOMRIGHT", rel or self.__parent, "BOTTOMRIGHT", 0, 0 } }
end
function METHODS:SetJustifyH(j) self.__justify = j end
function METHODS:SetJustifyV(j) self.__justifyV = j end
-- (render.py treats these as the game does: at most n lines, or one line cut with "...", which
-- the layout check reports: Sirr's texts wrap or shrink instead)
function METHODS:SetMaxLines(n) self.__maxLines = n end
function METHODS:SetWordWrap(v) self.__nowrap = not v end
function METHODS:GetPoint(i) local p = self.__points[i or 1]; if p then return unpack(p) end end
function METHODS:SetSize(w, h) self.__w, self.__h = w, h; self.__wsetreal = true; self.__hset = true end
function METHODS:SetWidth(w) self.__w = w; self.__wsetreal = true end
function METHODS:SetClipsChildren(v) self.__clips = v end
function METHODS:SetHeight(h) self.__h = h; self.__hset = true end
function METHODS:GetWidth() return self.__w end
function METHODS:GetHeight() return self.__h end
function METHODS:GetSize() return self.__w, self.__h end
function METHODS:SetScale(s) assert(type(s) == "number" and s > 0, "SetScale needs a positive number"); self.__scale = s end
function METHODS:GetScale() return self.__scale end
function METHODS:GetEffectiveScale()
    local p = self.__parent
    return (p and p.GetEffectiveScale and p:GetEffectiveScale() or 1) * self.__scale
end
function METHODS:SetAlpha(a) self.__alpha = a end
function METHODS:GetAlpha() return self.__alpha end
function METHODS:SetText(t) self.__text = t == nil and "" or tostring(t) end
function METHODS:GetText() return self.__text end
-- Like the game: a font file that isn't there is refused (false) and the old font stays.
-- MOCK.addonDirs maps an addon's name to its folder on disk (tests/run.py fills it in).
function M.FontExists(path)
    local name, rest = tostring(path):match("^Interface\\AddOns\\([^\\]+)\\(.+)$")
    local dir = name and M.addonDirs[name]
    if not dir then return false end
    local f = io.open(dir .. "/" .. (rest:gsub("\\", "/")), "rb")
    if not f then return false end
    f:close()
    return true
end
M.FileExists = M.FontExists    -- any addon file (a picture's texture: path .. ".tga")
function METHODS:SetFont(path, size)
    if not M.FontExists(path) then return false end
    self.__font, self.__fontSize = path, size
    M.fontsSet[path] = true
    return true
end
function METHODS:SetFontObject(obj) self.__font = "GameFontObject"; self.__fontObject = obj end
function METHODS:GetStringHeight() return (self.__fontSize or 14) * 1.4 end
function METHODS:GetStringWidth() return #(self.__text or "") * 7 end
-- the text's width on one line: MOCK.measure(font, size, text) when set (tools/render.py sets it:
-- the previews and the layout check measure with the real font files), else a rough guess of half
-- the font size per letter (Amiri's letters average a little less, so the tests' guess is on the
-- wide side). Heights pinned in the tests (the pop quiz's) come from this guess; the real widths
-- are checked by tools/check_layout.py on every page.
function METHODS:GetUnboundedStringWidth()
    if M.measure then return M.measure(self.__font, self.__fontSize or 14, self.__text or "") end
    return #(self.__text or "") * (self.__fontSize or 14) * 0.5
end
function METHODS:SetTextColor(r, g, b) self.__color = { r, g, b } end
function METHODS:SetVertexColor(r, g, b, a) self.__color = { r, g, b, a } end
function METHODS:SetColorTexture(r, g, b, a) self.__color = { r, g, b, a } end
function METHODS:SetTexture(t) self.__texture = t end
function METHODS:GetFrameLevel() return self.__level end
function METHODS:SetFrameLevel(l) self.__level = l end
function METHODS:GetParent() return self.__parent end
function METHODS:SetParent(p)
    if self.__parent and self.__parent.__kids then
        for i, k in ipairs(self.__parent.__kids) do if k == self then table.remove(self.__parent.__kids, i) break end end
    end
    self.__parent = p
    if p and p.__kids then table.insert(p.__kids, self) end
end
function METHODS:GetName() return self.__name end
function METHODS:GetChildren() return unpack(self.__kids) end
function METHODS:GetRegions() return unpack(self.__regions) end
function METHODS:SetEnabled(v)
    self.__disabled = not v
    local s = self.__scripts[v and "OnEnable" or "OnDisable"]
    if s then s(self) end
end
function METHODS:IsEnabled() return not self.__disabled end
function METHODS:Enable() self:SetEnabled(true) end
function METHODS:Disable() self:SetEnabled(false) end
function METHODS:GetLeft() return self.__left or 100 end
function METHODS:GetBottom() return self.__bottom or 100 end
function METHODS:GetTop() return self.__top or 600 end
function METHODS:GetCenter() return 500, 400 end
function METHODS:SetChecked(v) self.__checked = v end
function METHODS:GetChecked() return self.__checked end
function METHODS:SetMinMaxValues(a, b) self.__min, self.__max = a, b end
function METHODS:SetValue(v)
    self.__value = v
    if self.__scripts.OnValueChanged then self.__scripts.OnValueChanged(self, v) end
end
function METHODS:GetValue() return self.__value end
function METHODS:Click(button)
    if self.__disabled then return end
    if self.__scripts.OnClick then self.__scripts.OnClick(self, button or "LeftButton") end
end
local function Region(self, kind, layer)
    local r = New(kind, nil, nil)
    r.__layer = layer
    r.__parent = self
    table.insert(self.__regions, r)
    return r
end
function METHODS:CreateTexture(_, layer) return Region(self, "Texture", layer) end
function METHODS:CreateFontString(_, layer) return Region(self, "FontString", layer) end
function METHODS:CreateLine(_, layer) return Region(self, "Line", layer) end
function METHODS:CreateMaskTexture() return Region(self, "MaskTexture") end
function METHODS:SetStartPoint(_, _, x, y) self.__start = { x, y } end
function METHODS:SetEndPoint(_, _, x, y) self.__finish = { x, y } end

function CreateFrame(kind, name, parent)
    local f = New(kind, name, parent)
    if kind == "EditBox" then f.__text = "" end
    return f
end

UIParent = New("Frame", "UIParent")
UIParent.__w, UIParent.__h = 1920, 1080
Minimap = New("Frame", "Minimap", UIParent)
Minimap.__w = 200
GameTooltip = New("GameTooltip", "GameTooltip", UIParent)
GameFontHighlight = {}
UISpecialFrames = {}
StaticPopupDialogs = {}
function StaticPopup_Show(which) M.popup = which end
SlashCmdList = {}
YES, NO = "Yes", "No"

function geterrorhandler() return function(e) table.insert(M.errors, tostring(e)) end end
function time(t)
    if t then return os.time(t) end
    return M.now
end
function date(fmt, t) return os.date(fmt, t or M.now) end
function GetCursorPosition() return M.cursor[1], M.cursor[2] end
function IsMouseButtonDown() return M.mouseDown end
function PlaySound() end
function PlaySoundFile(path, channel)
    table.insert(M.sounds, path)
    table.insert(M.soundChannels, channel)
    return true
end

-- The timers: a ticker is only recorded (the tests call what it would run themselves).
C_Timer = {
    NewTicker = function(secs, fn)
        local t = { secs = secs, fn = fn }
        function t.Cancel() t.cancelled = true end
        table.insert(M.tickers, t)
        return t
    end,
    After = function(_, fn) fn() end,
}

-- What the player is doing (MOCK.cond: combat, instance, casting, channel, invite, taxi, resting;
-- MOCK.pos: where they stand) and the game's frames a pop quiz keeps out of the way of.
function UnitAffectingCombat() return M.cond.combat and true or false end
function IsInInstance() if M.cond.instance then return true, "party" end return false, "none" end
function UnitCastingInfo() if M.cond.casting then return "Mend Pet" end end
function UnitChannelInfo() if M.cond.channel then return "Mind Flay" end end
function StaticPopup_Visible(which) if M.cond.invite and which == "PARTY_INVITE" then return "StaticPopup1" end end
function UnitOnTaxi() return M.cond.taxi and true or false end
function IsResting() return M.cond.resting and true or false end
function UnitPosition() return M.pos[1], M.pos[2], 0, 0 end
for _, name in ipairs({ "LFGDungeonReadyPopup", "ReadyCheckFrame", "CinematicFrame", "MovieFrame", "LFGListInviteDialog",
    "PVPReadyDialog", "LFDRoleCheckPopup", "AuctionHouseFrame", "MailFrame", "BankFrame", "MerchantFrame", "TradeFrame" }) do
    New("Frame", name, UIParent).__shown = false
end

C_VoiceChat = {
    GetTtsVoices = function() return M.voices end,
    SpeakText = function(id, text, rate, volume, overlap)
        table.insert(M.spoken, { id = id, text = text, rate = rate, volume = volume, overlap = overlap })
    end,
    StopSpeakingText = function() M.stopped = (M.stopped or 0) + 1 end,
}

function MOCK.Fire(event, ...)
    for _, f in ipairs(M.events[event] or {}) do
        if f.__scripts.OnEvent then f.__scripts.OnEvent(f, event, ...) end
    end
end

-- Every font string text under a frame (shown or not), for "is this on the page?" checks.
function MOCK.Texts(f, out)
    out = out or {}
    for _, r in ipairs(f.__regions or {}) do if r.__kind == "FontString" and r.__shown then out[#out + 1] = r.__text end end
    for _, k in ipairs(f.__kids or {}) do if k.__shown then MOCK.Texts(k, out) end end
    return out
end

-- The first shown button under a frame whose label contains text.
function MOCK.Button(f, text)
    for _, k in ipairs(f.__kids or {}) do
        if k.__shown then
            if k.__kind == "Button" and k.text and k.text.__text and k.text.__text:find(text, 1, true) then return k end
            local found = MOCK.Button(k, text)
            if found then return found end
        end
    end
end
