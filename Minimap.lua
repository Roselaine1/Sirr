-- Sirr — the minimap button. Left-click opens or closes the book; right-click opens the settings;
-- drag it around the minimap's edge. Its tooltip says what's due.

local _, ns = ...
local M = {}
ns.Minimap = M

local btn
local function Place()
    local a = math.rad(ns.S().minimap.angle or 215)
    -- by the minimap's real size (Forever's minimap was redesigned)
    local r = (Minimap:GetWidth() or 140) / 2 + 6
    btn:ClearAllPoints()
    btn:SetPoint("CENTER", Minimap, "CENTER", math.cos(a) * r, math.sin(a) * r)
end

function M.Update()
    if not btn then return end
    btn:SetShown(not ns.S().minimap.hidden)
    Place()
end

local function Build()
    if btn then M.Update() return end
    btn = CreateFrame("Button", "SirrMinimapButton", Minimap)
    btn:SetSize(32, 32)
    btn:SetFrameStrata("MEDIUM")
    btn:SetFrameLevel(8)
    btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    btn:RegisterForDrag("LeftButton")
    local icon = btn:CreateTexture(nil, "ARTWORK")
    icon:SetTexture("Interface\\Icons\\INV_Misc_Book_09")
    icon:SetSize(20, 20)
    icon:SetPoint("CENTER")
    local ring = btn:CreateTexture(nil, "OVERLAY")
    ring:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    ring:SetSize(54, 54)
    ring:SetPoint("TOPLEFT")
    btn:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
    btn:SetScript("OnClick", ns.Safe(function(_, button)
        if button == "RightButton" then ns.Book.Open("settings") else ns.Book.Toggle() end
    end))
    btn:SetScript("OnDragStart", function(self)
        self:SetScript("OnUpdate", function()
            local mx, my = Minimap:GetCenter()
            local x, y = GetCursorPosition()
            local s = Minimap:GetEffectiveScale()
            ns.S().minimap.angle = math.deg(math.atan2(y / s - my, x / s - mx))
            Place()
        end)
    end)
    btn:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
    btn:SetScript("OnEnter", ns.Safe(function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        local def = ns.Lang()
        GameTooltip:SetText(def and ("Sirr: " .. def.name) or "Sirr")
        if def then
            local due = #ns.Due()
            local nextL = ns.NextLesson()
            -- (outside the book, in the game's own font: the title without the language's script)
            GameTooltip:AddLine(nextL and ("Next contract: " .. (nextL.plain or nextL.t)) or "Every contract fulfilled", 1, 1, 1)
            GameTooltip:AddLine(due > 0 and (due .. " cards to review") or "Review up to date", 1, 1, 1)
        else
            GameTooltip:AddLine("Install a language module to start", 1, 1, 1)
        end
        GameTooltip:AddLine("Click: open the book  ·  Right-click: settings", 0.7, 0.7, 0.7)
        GameTooltip:Show()
    end))
    btn:SetScript("OnLeave", function() GameTooltip:Hide() end)
    M.Update()
end

ns.Listen("LOADED", Build)
