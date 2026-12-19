-- Two made-up languages for the core's tests: English to plain Latin text (no baked glyphs, so each
-- item's shown text `s` is its real text `a`).
-- FAKE ("Fake A", id xx): 2 units, 3 lessons, 8 items, one dialogue.
-- FAKE_B ("Fake B", id yy): 6 lessons of 8 items (the first one spoken), enough for a deck of 40,
-- and a voice hint ("Zira"). Lesson ids are per language, so its lessons are x1 to x6 too.
local function W(a, m, k) return { k = k or "W", id = "W:" .. a, a = a, s = a, t = a, m = m } end

local reply = W("Si, gracias.", "Yes, thanks.", "D")
reply.sp = "a"
reply.ps, reply.pa, reply.pt, reply.pm = "Quieres agua?", "Quieres agua?", "Quieres agua?", "Do you want water?"
local ask = W("Quieres agua?", "Do you want water?", "D")
ask.sp = "b"

local tired = W("cansada", "tired (a woman says)")
tired.note = "A man says: cansado"

local thanks = W("gracias", "thank you", "P")
thanks.task = "You're at the counter. Ask for a coffee, politely."
local hello = W("hola", "hello")
hello.pic = "cup"

FAKE = {
    id = "xx",
    name = "Fake A",
    pictures = { cafe = "Interface\\AddOns\\Sirr\\tests\\pic_scene", cup = "Interface\\AddOns\\Sirr\\tests\\pic_word" },
    units = { "Speak: Fakish", "Read: Fakish" },
    lessons = {
        { id = "x1", u = 1, t = "Hello and goodbye", sub = "the first words", speak = true, scene = "cafe",
          intro = { "Two words to start." },
          items = { hello, W("adios", "goodbye"), thanks, tired } },
        { id = "x2", u = 1, t = "Water, please", sub = "a short talk", speak = true, who = "Ana",
          intro = { "Ana offers you water." },
          items = { W("si", "yes"), W("no", "no"), ask, reply } },
        { id = "x3", u = 2, t = "Reading water", sub = "one word", intro = { "Read it." },
          items = { W("agua", "water") } },
    },
}

local lessons = {}
for l = 1, 6 do
    local items = {}
    for i = 1, 8 do
        local n = (l - 1) * 8 + i
        items[i] = { k = l == 1 and "P" or "W", id = "B:" .. n, a = "bword" .. n, s = "bword" .. n, t = "bword" .. n, m = "meaning " .. n }
    end
    lessons[l] = { id = "x" .. l, u = 1, t = "Fake B lesson " .. l, sub = "eight words", speak = l == 1 or nil,
        intro = { "Lesson " .. l .. "." }, items = items }
end
FAKE_B = { id = "yy", name = "Fake B", voice = { "Zira" }, units = { "Everything" }, lessons = lessons }
