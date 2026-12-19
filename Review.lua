-- Sirr — the review deck. Everything from fulfilled contracts lands here. A card you get right
-- comes back later and later (1, 1, 2, 4, 8, 16, 32 days); a card you miss comes back tomorrow.
-- Extra practice runs any ten cards without touching the schedule; the speaking drill runs ten
-- phrases as say-it-aloud and shadowing exercises (Home's Speaking drill opens it: "drill").

local _, ns = ...
local U = ns.UI
local B = ns.Book

local function Run(page, ids, scheduled, kinds)
    if page.holder then page.holder:Hide() end
    local items = ns.Lang().items
    local list = {}
    for _, id in ipairs(ids) do
        local it = items[id]
        local ex = it and ns.Practice.Make(it, kinds and ns.Pick(kinds(it)) or nil)
        if ex then list[#list + 1] = ex end
    end
    if #list == 0 then return B.Show("review") end
    local gained = 0
    ns.Practice.Start(page, list, {
        noRetry = true,
        onAnswer = function(ex, right)
            if scheduled then ns.Reviewed(ex.it.id, right) end
            if right then gained = gained + 4 end
        end,
        onDone = function(right, total)
            ns.AddXP(gained)
            ns.Practice.End(page, ("%d / %d"):format(right, total), ("Correct  ·  +%d XP"):format(gained),
                { "Back to the deck", function() B.Show("review") end }, { "Contracts", function() B.Show("contracts") end })
        end,
    })
end

-- Speaking only: say it aloud from English, or shadow the voice.
local function SpeakKinds(it)
    if ns.Speech.CanSpeak() then return { "say", "say", "shadow" } end
    return { "say" }
end

-- The deck's spoken phrases (for the speaking drill): ns.Spoken, the rule Home's button uses too.
local Spoken = ns.Spoken

local function Drill(page)
    local spoken = Spoken()
    Run(page, { unpack(ns.Shuffle(spoken), 1, math.min(10, #spoken)) }, false, SpeakKinds)
end

-- mode "drill": straight into the speaking drill (from Home), when the deck has phrases.
local function Page(page, mode)
    if page.holder then page.holder:Hide() end
    ns.Practice.Hide()
    if mode == "drill" and #Spoken() > 0 then return Drill(page) end
    local h = CreateFrame("Frame", nil, page)
    h:SetAllPoints()
    page.holder = h
    local title = U.Text(h, 30, U.INK)
    title:SetPoint("TOPLEFT", 30, -24)
    title:SetText("Review")
    local about = U.Text(h, 17, U.FADED)
    about:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -6); about:SetWidth(900)
    about:SetText("Everything from fulfilled contracts goes into this deck. Cards you get right come back later and later; cards you miss come back tomorrow.")
    -- what's below starts under the title and this line, however many lines it takes
    local top = 24 + U.Height(title) + 6 + U.Height(about, 900) + 14
    local db = ns.P()
    local items = ns.Lang().items
    local due = ns.Due()
    local size = ns.DeckSize()
    if size == 0 then
        local empty = U.Text(h, 20, U.INK)
        empty:SetPoint("TOPLEFT", 30, -top); empty:SetWidth(800)
        empty:SetText("Your deck is empty. Fulfil your first contract and its words land here.")
        local go = U.Button(h, "To the contracts", 220, 40, function() B.Show("contracts") end, "main", 18)
        go:SetPoint("TOPLEFT", 30, -(top + U.Height(empty, 800) + 14))
        return
    end
    -- three numbers, then how well you know the deck, box by box
    local well = 0
    local boxes = { 0, 0, 0, 0, 0, 0 }
    for id, card in pairs(db.srs) do
        if items[id] then
            local b = math.min(5, card.b)
            boxes[b + 1] = boxes[b + 1] + 1
            if b >= 4 then well = well + 1 end
        end
    end
    local stats = { { #due, "due today" }, { size, "cards in the deck" }, { well, "well known" } }
    for i, s in ipairs(stats) do
        local n = U.Text(h, 44, U.WINE)
        n:SetPoint("TOPLEFT", 30 + (i - 1) * 220, -top)
        n:SetText(tostring(s[1]))
        local l = U.Text(h, 16, U.INK)
        l:SetPoint("TOPLEFT", n, "BOTTOMLEFT", 0, -2)
        l:SetText(s[2])
    end
    local most = 1
    for _, n in ipairs(boxes) do most = math.max(most, n) end
    local label = U.Text(h, 15, U.FADED)
    label:SetPoint("TOPLEFT", 30, -(top + 112))
    label:SetText("Cards by how well you know them")
    for i, n in ipairs(boxes) do
        local bar = U.Tex(h, "ARTWORK", U.WINE[1], U.WINE[2], U.WINE[3], 0.85)
        local height = math.max(3, 110 * n / most)
        bar:SetSize(56, height)
        bar:SetPoint("BOTTOMLEFT", h, "TOPLEFT", 30 + (i - 1) * 66, -(top + 252))
        local t = U.Text(h, 13, U.FADED, "CENTER")
        t:SetPoint("TOP", bar, "BOTTOM", 0, -4); t:SetWidth(56)
        t:SetText(({ "new", "1", "2", "3", "4", "5+" })[i])
    end
    local go = U.Button(h, #due > 0 and ("Review " .. math.min(15, #due) .. " cards") or "Nothing due today", 240, 42, function()
        Run(page, { unpack(ns.Shuffle(due), 1, math.min(15, #due)) }, true)
    end, "main", 18)
    go:SetPoint("TOPLEFT", 30, -(top + 306))
    go:SetEnabled(#due > 0)
    local extra = U.Button(h, "Extra practice (any 10)", 240, 42, function()
        local all = {}
        for id in pairs(db.srs) do if items[id] then all[#all + 1] = id end end
        table.sort(all)
        Run(page, { unpack(ns.Shuffle(all), 1, math.min(10, #all)) }, false)
    end, "plain", 18)
    extra:SetPoint("LEFT", go, "RIGHT", 14, 0)
    local drill = U.Button(h, "Speaking drill (10)", 240, 42, function() Drill(page) end, "plain", 18)
    drill:SetPoint("LEFT", extra, "RIGHT", 14, 0)
    drill:SetEnabled(#Spoken() > 0)
    if #due == 0 then
        local come = U.Text(h, 16, U.FADED)
        come:SetPoint("TOPLEFT", go, "BOTTOMLEFT", 0, -12)
        come:SetText("Nothing due. Come back tomorrow, or practise anything now.")
    end
end

B.AddPage("review", "Review", Page, 20)
