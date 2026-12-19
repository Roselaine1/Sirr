-- Sirr — settings: the voice (which one, how loud, how fast, mute), the book's size, and the
-- minimap button. Everything is a button or a slider.

local _, ns = ...
local U = ns.UI
local B = ns.Book
local Sp = ns.Speech

local function Slider(parent, label, min, max, step, get, set, fmt)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(440, 56)
    local t = U.Text(f, 17, U.INK)
    t:SetPoint("TOPLEFT", 0, 0)
    local value = U.Text(f, 17, U.WINE, "RIGHT")
    value:SetPoint("TOPRIGHT", 0, 0)
    local s = CreateFrame("Slider", nil, f, "MinimalSliderTemplate")
    s:SetPoint("TOPLEFT", 0, -26)
    s:SetSize(440, 20)
    s:SetMinMaxValues(min, max)
    s:SetValueStep(step)
    if s.SetObeyStepOnDrag then s:SetObeyStepOnDrag(true) end
    t:SetText(label)
    local function Show(v) value:SetText(fmt and fmt(v) or tostring(v)) end
    s:SetValue(get())
    Show(get())
    s:SetScript("OnValueChanged", function(_, v)
        v = math.floor(v / step + 0.5) * step
        set(v)
        Show(v)
    end)
    f.slider = s
    return f
end

local function Page(page)
    if page.holder then page.holder:Hide() end
    ns.Practice.Hide()
    local h = CreateFrame("Frame", nil, page)
    h:SetAllPoints()
    page.holder = h
    local s = ns.S()
    local title = U.Text(h, 30, U.INK)
    title:SetPoint("TOPLEFT", 24, -20)
    title:SetText("Settings")

    -- the voice
    local vh = U.Text(h, 22, U.WINE)
    vh:SetPoint("TOPLEFT", 30, -76)
    vh:SetText("The voice")
    local def = ns.Lang()
    local status, fits = Sp.Status()
    local vs = U.Text(h, 17, fits and U.OK or U.BAD)
    vs:SetPoint("TOPLEFT", vh, "BOTTOMLEFT", 0, -8); vs:SetWidth(460)
    vs:SetText("Speaking with: " .. status)
    local pick = U.Button(h, Sp.Picked() and "Next voice" or "Pick a voice", 180, 32, function() Sp.NextVoice(); B.Show("settings") end)
    pick:SetPoint("TOPLEFT", vs, "BOTTOMLEFT", 0, -10)
    local auto = U.Button(h, "Pick for me", 140, 32, function() Sp.SetPicked(nil); B.Show("settings") end)
    auto:SetPoint("LEFT", pick, "RIGHT", 8, 0)
    auto:SetEnabled(Sp.Picked() ~= nil)
    local test = U.Button(h, "Test", 100, 32, function()
        Sp.Say(def.text.sample or (def.words[1] and ns.Voice(def.words[1])))
    end, "main")
    test:SetPoint("LEFT", auto, "RIGHT", 8, 0)
    local mute = U.Button(h, s.mute and "Unmute" or "Mute", 100, 32, function() s.mute = not s.mute; Sp.Stop(); B.Show("settings") end)
    mute:SetPoint("LEFT", test, "RIGHT", 8, 0)
    local vol = Slider(h, "Volume", 0, 100, 5, function() return s.volume end, function(v) s.volume = v end, function(v) return v .. "%" end)
    vol:SetPoint("TOPLEFT", pick, "BOTTOMLEFT", 0, -20)
    local rate = Slider(h, "Speed", -10, 10, 1, function() return s.rate end, function(v) s.rate = v end, function(v)
        return v == 0 and "normal" or v < 0 and ("slower " .. -v) or ("faster " .. v)
    end)
    rate:SetPoint("TOPLEFT", vol, "BOTTOMLEFT", 0, -12)
    local seen = {}
    for _, v in ipairs(Sp.Voices()) do seen[#seen + 1] = v.name end
    local list = U.Text(h, 14, U.FADED)
    list:SetPoint("TOPLEFT", rate, "BOTTOMLEFT", 0, -14); list:SetWidth(460)
    list:SetText(#seen > 0 and ("Voices the game sees: " .. table.concat(seen, ", ")) or "The game sees no voices.")
    if not fits then
        local help = U.Text(h, 15, U.INK)
        help:SetPoint("TOPLEFT", list, "BOTTOMLEFT", 0, -10); help:SetWidth(460)
        help:SetText(Sp.Help())
    end

    -- the book and the minimap button
    local bh = U.Text(h, 22, U.WINE)
    bh:SetPoint("TOPLEFT", 540, -76)
    bh:SetText("The book")
    local size = Slider(h, "Window size", 0.6, 1.6, 0.05, function() return s.scale end, function(v) s.scale = v; B.Fit() end,
        function(v) return math.floor(v * 100 + 0.5) .. "%" end)
    size:SetPoint("TOPLEFT", bh, "BOTTOMLEFT", 0, -10)
    local mm = U.Button(h, s.minimap.hidden and "Show the minimap button" or "Hide the minimap button", 260, 32, function()
        s.minimap.hidden = not s.minimap.hidden
        if ns.Minimap then ns.Minimap.Update() end
        B.Show("settings")
    end)
    mm:SetPoint("TOPLEFT", size, "BOTTOMLEFT", 0, -16)
    local where = U.Text(h, 14, U.FADED)
    where:SetPoint("TOPLEFT", mm, "BOTTOMLEFT", 0, -8); where:SetWidth(440)
    where:SetText("With the minimap button hidden, open the book from the game's AddOns menu (by the minimap).")
    local db = ns.P()
    local progress = U.Text(h, 16, U.INK)
    progress:SetPoint("TOPLEFT", where, "BOTTOMLEFT", 0, -24); progress:SetWidth(440)
    local done = 0
    for _ in pairs(db.done) do done = done + 1 end
    local lines = ("Contracts fulfilled: %d of %d\nCards in your deck: %d"):format(done, #def.lessons, ns.DeckSize())
    if (tonumber(db.traced) or 0) > 0 then lines = lines .. "\nShapes traced: " .. db.traced end
    progress:SetText(lines)
    local reset = U.Button(h, "Start the course over", 260, 32, function()
        if StaticPopup_Show then StaticPopup_Show("SIRR_RESET") end
    end)
    reset:SetPoint("TOPLEFT", progress, "BOTTOMLEFT", 0, -16)
end

if StaticPopupDialogs then
    StaticPopupDialogs.SIRR_RESET = {
        text = "Start this language's course over? Its contracts, review deck and XP are cleared (other languages stay). This can't be undone.",
        button1 = YES or "Yes", button2 = NO or "No",
        OnAccept = function()
            ns.ResetProgress()
            B.Show("contracts")
        end,
        timeout = 0, whileDead = true, hideOnEscape = true,
    }
end

B.AddPage("settings", "Settings", Page, 60)
