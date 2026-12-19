-- A tiny made-up language for the core's tests: English to plain Latin text (no baked glyphs,
-- so each item's shown text `s` is its real text `a`). 2 units, 3 lessons, 8 items, one dialogue.
local function W(a, m, k) return { k = k or "W", id = "W:" .. a, a = a, s = a, t = a, m = m } end

local reply = W("Si, gracias.", "Yes, thanks.", "D")
reply.sp = "a"
reply.ps, reply.pa, reply.pt, reply.pm = "Quieres agua?", "Quieres agua?", "Quieres agua?", "Do you want water?"
local ask = W("Quieres agua?", "Do you want water?", "D")
ask.sp = "b"

FAKE = {
    id = "xx",
    name = "Fakish",
    units = { "Speak: Fakish", "Read: Fakish" },
    lessons = {
        { id = "x1", u = 1, t = "Hello and goodbye", sub = "the first words", speak = true,
          intro = { "Two words to start." },
          items = { W("hola", "hello"), W("adios", "goodbye"), W("gracias", "thank you", "P") } },
        { id = "x2", u = 1, t = "Water, please", sub = "a short talk", speak = true, who = "Ana",
          intro = { "Ana offers you water." },
          items = { W("si", "yes"), W("no", "no"), ask, reply } },
        { id = "x3", u = 2, t = "Reading water", sub = "one word", intro = { "Read it." },
          items = { W("agua", "water") } },
    },
}
