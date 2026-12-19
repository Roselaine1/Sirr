-- Sirr — Home, the page the book opens on: a quick round on top (eight cards, about two minutes:
-- the due reviews first, then the next contract's new phrases, then the cards you know least: the
-- same picker as the pop quiz, ns.PickCards), the Speaking drill beside it, the
-- readiness note (ready for the next set of lessons?), and the contracts up next and done lately.
-- A language module that couldn't load is named at the top (as on the Contracts map).
-- Every answer in a quick round counts as it's given, so closing the book partway loses nothing.

local _, ns = ...
local U = ns.UI
local B = ns.Book
local H = {}
ns.Home = H

local XP_RIGHT = 4      -- per right answer, as in the review deck
local EDGE = { 0.71, 0.60, 0.45 }

local function Plural(n, one, many) return n == 1 and one or (many or one .. "s") end

-- What's in a round: due reviews, new items (of the next contract) and the cards you know least,
-- and the line that says so.
local function Plan()
    local ids, how = ns.QuickRound()
    local n = { due = 0, new = 0, weak = 0 }
    for _, id in ipairs(ids) do n[how[id]] = n[how[id]] + 1 end
    local nextL = ns.NextLesson()
    local kind = nextL and nextL.speak and "phrase" or "word"
    local parts = {}
    if n.due > 0 then parts[#parts + 1] = ("%d due %s"):format(n.due, Plural(n.due, "review")) end
    if n.new > 0 then parts[#parts + 1] = ('%d new %s from "%s"'):format(n.new, Plural(n.new, kind), nextL.t) end
    if n.weak > 0 then parts[#parts + 1] = ("%d %s you know least"):format(n.weak, Plural(n.weak, "card")) end
    local line
    if #ids == 0 then
        line = nextL and "Nothing to do in a quick round right now: the next contract brings new words."
            or "Nothing to do in a quick round right now: every card is up to date."
    else
        line = table.concat(parts, " and ")
    end
    return ids, line
end

-- === A QUICK ROUND ===========================================================================
function H.Round(page)
    local ids, how = ns.QuickRound()
    if #ids == 0 then return B.Show("home") end
    if page.holder then page.holder:Hide() end
    local def = ns.Lang()
    local list = {}
    for _, id in ipairs(ids) do
        local it = def.items[id]
        local ex
        if how[id] ~= "new" then
            ex = ns.Practice.Make(it)
        else
            -- a new one: shown as say-it-aloud (Check shows it and plays it), then into the deck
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
            if how[id] == "new" and not ns.P().srs[id] then added = added + 1 end
            ns.Answered(id, right, how[id])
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
    b:SetPoint("TOPLEFT", 14, -y)
    local hl = U.Tex(b, "HIGHLIGHT", 1, 0.9, 0.6, 0.18)
    hl:SetAllPoints()
    local line = U.Tex(b, "ARTWORK", 0.88, 0.81, 0.67, 1)
    line:SetPoint("BOTTOMLEFT"); line:SetPoint("BOTTOMRIGHT"); line:SetHeight(1)
    local c = CHIP[state]
    local chip = CreateFrame("Frame", nil, b)
    chip:SetSize(100, 26)
    chip:SetPoint("RIGHT", -4, 0)
    U.Border(chip, c[2][1], c[2][2], c[2][3], 1)
    local ct = U.Text(chip, 13, c[2], "CENTER")
    ct:SetPoint("LEFT"); ct:SetPoint("RIGHT")
    ct:SetJustifyV("MIDDLE")
    ct:SetText(c[1])
    -- (a lesson's title may hold words of the language: its font; a long one shrinks, then wraps)
    local t = U.TText(b, 17, U.INK)
    t:SetPoint("LEFT", 4, 0); t:SetWidth(w - 130)
    t:SetJustifyV("MIDDLE")
    t:SetText(("Contract %d · %s"):format(L.i, L.t))
    b:SetSize(w, math.max(44, math.ceil(U.Fit(t, w - 130) + 10)))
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

    -- modules that couldn't load, by name and why (above everything: the book opens here)
    local top = 18
    local failed = ns.FailedLines()
    if #failed > 0 then
        local why = U.Text(h, 15, U.BAD)
        why:SetPoint("TOPLEFT", 18, -12); why:SetWidth(976)
        why:SetText(table.concat(failed, "\n"))
        top = 12 + math.ceil(U.Height(why, 976)) + 6
    end

    -- the quick round, first and biggest
    local ids, line = Plan()
    local quick = U.Card(h, 560, 220)
    quick:SetPoint("TOPLEFT", 18, -top)
    -- (both cards as tall as the taller one's text needs: 220 at least)
    local label = U.Text(quick, 15, U.FADED)
    label:SetPoint("TOPLEFT", 18, -14)
    label:SetText("Quick round")
    local big = U.Text(quick, 26, U.INK)
    big:SetPoint("TOPLEFT", 18, -42); big:SetWidth(524)
    local n = #ids
    big:SetText(n > 0 and ("%d %s · about %d %s"):format(n, Plural(n, "card"), math.max(1, math.floor(n / 4 + 0.5)),
        Plural(math.max(1, math.floor(n / 4 + 0.5)), "minute")) or "All caught up")
    local what = U.TText(quick, 15, U.FADED)
    what:SetWidth(524)
    what:SetText(line)
    local y = 42 + U.Fit(big, 524) + 4
    what:SetPoint("TOPLEFT", 18, -y)
    local quickH = y + U.Fit(what, 524) + 14 + 38 + 16
    local go = U.Button(quick, "Go", 130, 38, function() H.Round(page) end, "main", 18)
    go:SetPoint("BOTTOMLEFT", 18, 16)
    go:SetEnabled(n > 0)
    local drill = U.Button(quick, "Speaking drill", 190, 38, function() B.Show("review", "drill") end, "plain", 18)
    drill:SetPoint("LEFT", go, "RIGHT", 10, 0)
    drill:SetEnabled(#ns.Spoken() > 0)

    -- ready for the next set?
    local r = ns.Ready()
    local ready = U.Card(h, 404, 220)
    ready:SetPoint("TOPLEFT", quick, "TOPRIGHT", 12, 0)
    local rl = U.Text(ready, 15, U.FADED)
    rl:SetPoint("TOPLEFT", 18, -14)
    rl:SetText("Ready for the next set?")
    Meter(ready, 366, r.known)
    local rt = U.Text(ready, 17, r.ready and U.OK or U.INK)
    rt:SetPoint("TOPLEFT", 18, -70); rt:SetWidth(366)
    if r.ready then
        rt:SetText("Ready for the next set: ask Claude for the next lessons.")
    else
        rt:SetText(("Not yet: %d%% of your deck is well known (goal %d%%), %d %s left."):format(
            -- rounded down, so it never says 75% while not there yet
            math.floor(r.known * 100 + 1e-6), math.floor(ns.READY_KNOWN * 100 + 0.5), r.left, Plural(r.left, "contract")))
    end
    local how = U.Text(ready, 14, U.FADED)
    how:SetPoint("BOTTOMLEFT", 18, 16); how:SetWidth(366)
    how:SetText("Well known: right four times in a row.")
    local readyH = 70 + U.Height(rt, 366) + 12 + U.Height(how, 366) + 16
    local cardH = math.ceil(math.max(220, quickH, readyH))
    quick:SetHeight(cardH); ready:SetHeight(cardH)

    -- the contracts: up next, half done, and the latest fulfilled
    local rows = Rows()
    if #rows > 0 then
        local list = U.Card(h, 976, 100)
        list:SetPoint("TOPLEFT", quick, "BOTTOMLEFT", 0, -12)
        local ry = 8
        for _, row in ipairs(rows) do ry = ry + Row(list, row[1], row[2], 948, ry):GetHeight() end
        list:SetHeight(ry + 8)
    end
end

B.AddPage("home", "Home", Page, 5)
