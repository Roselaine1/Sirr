-- Sirr — Home, the page the book opens on: a quick round on top (eight cards, about two minutes:
-- the due reviews first, then the next contract's new phrases), the Speaking drill beside it, the
-- readiness note (ready for the next set of lessons?), and the contracts up next and done lately.
-- Every answer in a quick round counts as it's given, so closing the book partway loses nothing.

local _, ns = ...
local U = ns.UI
local B = ns.Book
local H = {}
ns.Home = H

local XP_RIGHT = 4      -- per right answer, as in the review deck
local EDGE = { 0.71, 0.60, 0.45 }

local function Plural(n, one, many) return n == 1 and one or (many or one .. "s") end

-- What's in a round: due reviews and new items (of the next contract), and the line that says so.
local function Plan()
    local ids = ns.QuickRound()
    local srs, due = ns.P().srs, 0
    for _, id in ipairs(ids) do if srs[id] then due = due + 1 end end
    local new, nextL = #ids - due, ns.NextLesson()
    local kind = nextL and nextL.speak and "phrase" or "word"
    local parts = {}
    if due > 0 then parts[#parts + 1] = ("%d due %s"):format(due, Plural(due, "review")) end
    if new > 0 then parts[#parts + 1] = ('%d new %s from "%s"'):format(new, Plural(new, kind), nextL.t) end
    local line
    if #ids == 0 then
        line = nextL and "Nothing to do in a quick round right now: the next contract brings new words."
            or "Nothing to do in a quick round right now: every card is up to date."
    else
        line = table.concat(parts, " and ")
    end
    return ids, line
end

-- The deck has spoken phrases (for the Speaking drill).
local function HasSpoken()
    local items = ns.Lang().items
    for id in pairs(ns.P().srs) do
        local it = items[id]
        if it and it.speak and it.m then return true end
    end
    return false
end

-- === A QUICK ROUND ===========================================================================
function H.Round(page)
    local ids = ns.QuickRound()
    if #ids == 0 then return B.Show("home") end
    if page.holder then page.holder:Hide() end
    local def = ns.Lang()
    local srs = ns.P().srs
    local list, fresh = {}, {}
    for _, id in ipairs(ids) do
        local it = def.items[id]
        local ex
        if srs[id] then
            ex = ns.Practice.Make(it)
        else
            -- a new one: shown as say-it-aloud (Check shows it and plays it), then into the deck
            fresh[id] = true
            ex = it.m and ns.Practice.Make(it, "say") or ns.Practice.Make(it)
            if ex and ex.kind == "say" then
                ex.ask = ("New: say it in %s. Check shows you how."):format(it.speak and def.text.spoken or def.name)
            end
        end
        if ex then list[#list + 1] = ex end
    end
    if #list == 0 then return B.Show("home") end
    local gained, added = 0, 0
    ns.Practice.Start(page, list, {
        noRetry = true,
        onAnswer = function(ex, right)
            local id = ex.it.id
            if fresh[id] then
                fresh[id] = nil
                ns.AddItem(id)
                added = added + 1
            else
                ns.Reviewed(id, right)
            end
            if right then
                gained = gained + XP_RIGHT
                ns.AddXP(XP_RIGHT)
            end
        end,
        onDone = function(right, total)
            local line = ("Quick round done · +%d XP"):format(gained)
            if added > 0 then line = line .. ("\n%d new %s in your deck."):format(added, Plural(added, "card")) end
            ns.Practice.End(page, ("%d / %d"):format(right, total), line,
                { "Another round", function() H.Round(page) end }, { "Home", function() B.Show("home") end })
        end,
    })
end

-- === THE PAGE =================================================================================
local function Meter(card, w, share)
    local outer = U.Tex(card, "ARTWORK", EDGE[1], EDGE[2], EDGE[3], 1)
    outer:SetPoint("TOPLEFT", 18, -48); outer:SetSize(w, 12)
    local inner = U.Tex(card, "ARTWORK", 0.90, 0.84, 0.71, 1)
    inner:SetPoint("TOPLEFT", 19, -49); inner:SetSize(w - 2, 10)
    local fill = U.Tex(card, "OVERLAY", U.OK[1], U.OK[2], U.OK[3], 1)
    fill:SetPoint("TOPLEFT", 19, -49); fill:SetSize(math.max(1, (w - 2) * math.min(1, share)), 10)
    if share <= 0 then fill:Hide() end
end

-- A row of the contracts list: "Contract 11 · At the café" and a chip (up next, half done, fulfilled).
local CHIP = { next = { "up next", U.WINE }, half = { "half done", U.WINE }, done = { "fulfilled", U.OK } }
local function Row(parent, L, state, w, y)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(w, 44)
    b:SetPoint("TOPLEFT", 14, -y)
    local hl = U.Tex(b, "HIGHLIGHT", 1, 0.9, 0.6, 0.18)
    hl:SetAllPoints()
    local line = U.Tex(b, "ARTWORK", 0.88, 0.81, 0.67, 1)
    line:SetPoint("BOTTOMLEFT"); line:SetPoint("BOTTOMRIGHT"); line:SetHeight(1)
    local c = CHIP[state]
    local chip = CreateFrame("Frame", nil, b)
    chip:SetSize(100, 22)
    chip:SetPoint("RIGHT", -4, 0)
    U.Border(chip, c[2][1], c[2][2], c[2][3], 1)
    local ct = U.Text(chip, 13, c[2], "CENTER")
    ct:SetPoint("LEFT"); ct:SetPoint("RIGHT")
    ct:SetJustifyV("MIDDLE")
    ct:SetText(c[1])
    -- (a lesson's title may hold words of the language: its font)
    local t = U.TText(b, 17, U.INK)
    t:SetPoint("LEFT", 4, 0); t:SetWidth(w - 130)
    t:SetWordWrap(false)
    t:SetJustifyV("MIDDLE")
    t:SetText(("Contract %d · %s"):format(L.i, L.t))
    b:SetScript("OnClick", ns.Safe(function() B.Show("lesson", L.id) end))
    return b
end

-- The next contract, any left half done, then the ones fulfilled most lately (four rows at most).
local function Rows()
    local def, p = ns.Lang(), ns.P()
    local nextL, out, seen = ns.NextLesson(), {}, {}
    if nextL then out[1] = { nextL, p.resume[nextL.id] and "half" or "next" }; seen[nextL] = true end
    for _, L in ipairs(def.lessons) do
        if #out < 4 and not seen[L] and p.resume[L.id] then out[#out + 1] = { L, "half" }; seen[L] = true end
    end
    for i = #def.lessons, 1, -1 do
        local L = def.lessons[i]
        if #out < 4 and not seen[L] and p.done[L.id] then out[#out + 1] = { L, "done" }; seen[L] = true end
    end
    return out
end

local function Page(page)
    if page.holder then page.holder:Hide() end
    ns.Practice.Hide()
    local h = CreateFrame("Frame", nil, page)
    h:SetAllPoints()
    page.holder = h

    -- the quick round, first and biggest
    local ids, line = Plan()
    local quick = U.Card(h, 560, 220)
    quick:SetPoint("TOPLEFT", 18, -18)
    local label = U.Text(quick, 15, U.FADED)
    label:SetPoint("TOPLEFT", 18, -14)
    label:SetText("Quick round")
    local big = U.Text(quick, 26, U.INK)
    big:SetPoint("TOPLEFT", 18, -40); big:SetWidth(524)
    local n = #ids
    big:SetText(n > 0 and ("%d %s · about %d %s"):format(n, Plural(n, "card"), math.max(1, math.floor(n / 4 + 0.5)),
        Plural(math.max(1, math.floor(n / 4 + 0.5)), "minute")) or "All caught up")
    local what = U.TText(quick, 15, U.FADED)
    what:SetPoint("TOPLEFT", 18, -92); what:SetWidth(524)
    what:SetMaxLines(2)       -- a very long contract title ends in "..." rather than reaching the buttons
    what:SetText(line)
    local go = U.Button(quick, "Go", 130, 38, function() H.Round(page) end, "main", 18)
    go:SetPoint("BOTTOMLEFT", 18, 16)
    go:SetEnabled(n > 0)
    local drill = U.Button(quick, "Speaking drill", 190, 38, function() B.Show("review", "drill") end, "plain", 18)
    drill:SetPoint("LEFT", go, "RIGHT", 10, 0)
    drill:SetEnabled(HasSpoken())

    -- ready for the next set?
    local r = ns.Ready()
    local ready = U.Card(h, 402, 220)
    ready:SetPoint("TOPLEFT", quick, "TOPRIGHT", 14, 0)
    local rl = U.Text(ready, 15, U.FADED)
    rl:SetPoint("TOPLEFT", 18, -14)
    rl:SetText("Ready for the next set?")
    Meter(ready, 366, r.known)
    local rt = U.Text(ready, 17, r.ready and U.OK or U.INK)
    rt:SetPoint("TOPLEFT", 18, -72); rt:SetWidth(366)
    if r.ready then
        rt:SetText("Ready for the next set: ask Claude for the next lessons.")
    else
        rt:SetText(("Not yet: %d%% of your deck is well known (goal %d%%), %d %s left."):format(
            math.floor(r.known * 100 + 0.5), math.floor(ns.READY_KNOWN * 100 + 0.5), r.left, Plural(r.left, "contract")))
    end
    local how = U.Text(ready, 14, U.FADED)
    how:SetPoint("BOTTOMLEFT", 18, 16); how:SetWidth(366)
    how:SetText("Well known: right four times in a row.")

    -- the contracts: up next, half done, and the latest fulfilled
    local rows = Rows()
    if #rows > 0 then
        local list = U.Card(h, 976, #rows * 44 + 16)
        list:SetPoint("TOPLEFT", 18, -252)
        for i, row in ipairs(rows) do Row(list, row[1], row[2], 948, 8 + (i - 1) * 44) end
    end
end

B.AddPage("home", "Home", Page, 5)
