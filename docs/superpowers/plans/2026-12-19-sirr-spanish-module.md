# Sirr Mexican Spanish module (plan 2 of 4) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A `Sirr_Spanish` module that teaches Rose Mexican Spanish from zero, built on the core from plan 1, with a guild-chat track for talking to her Mexican guild.

**Architecture:** A new repo `/home/claude/Sirr_Spanish` (addon `Sirr_Spanish`, `## Dependencies: Sirr`) registers `id = "es"` through `Sirr.RegisterLanguage`. Its course lives in `tools/course.py` and is generated into `Data.lua` by `tools/build_data.py` (no baked font: the core's text font already has ñ, ¿, ¡ and accented vowels). The core gains two small generic features Spanish needs: a per-language label for the twin line, and an optional small-print `note` on items (used for "A man says: cansado").

**Tech Stack:** Lua 5.1 (WoW: Forever, Interface 16001); Python 3 + lupa (tests), Pillow + fontTools (preview, layout check from core `tools/render.py`).

**Spec:** `docs/superpowers/specs/2026-12-18-sirr-core-and-language-modules-design.md` (section 3, with sections 1, 5 and 7)

## Global Constraints

- Interface 16001; `Sirr_Spanish.toc` and `Sirr_Spanish_Forever.toc`, CRLF, `## Dependencies: Sirr`, `## Title: Sirr: Spanish`; author "Rose Laine"; GPL-3.
- The repo is the addon folder, cloned straight into `_forever_\Interface\AddOns\Sirr_Spanish`; `tests/`, `tools/`, `docs/`, `.github/`, dotfiles, README.md, CLAUDE.md are `export-ignore`d.
- Module files reach the core only through the global `Sirr` table (documented in core `Registry.lua`'s header).
- Everything Rose says is a woman's form (*estoy cansada, encantada, lista, nueva*); what's said to her uses the forms for a woman (*¿estás lista?*). Where a man would say it differently, the item's `note` says so: `"A man says: cansado"`.
- Mexican usage (Mexico City), informal *tú* by default; *usted* only where a stranger/service context calls for it, and then noted.
- Same method as Arabic speaking contracts: whole phrases, say-it-aloud, shadowing, role-play, interleaving.
- No feature reachable only by slash command. Nothing runs on its own outside the game.
- `python3 tests/run.py`: every line `ok`. luacheck: 0 warnings. `python3 tools/check_layout.py`: exit 0 at all 9 sizes — run before every commit.
- Commits carry `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>` and `Claude-Session: https://claude.ai/code/session_01T5NatEFtCXdddbkqGqH6pZ`. Do not push.

## Review Focus

1. A phrase whose woman's form differs from the man's (*cansada / cansado*) → the card shows Rose's form big and `A man says: …` in small print; no line Rose says uses a masculine adjective. (Task 3 test `womans_forms` scans every Rose line and phrase against a list of known gendered endings.)
2. No Mexican/Spanish voice installed, or only a Spain voice → speech uses any Spanish voice, else stays silent and listening questions are skipped; nothing errors. (Task 2 test `voice_fallback`.)
3. Answers with ¿ ¡ and accents → sentence-building tiles and comparisons treat `¿Qué onda?` and `que onda` alike; shown text keeps its accents. (Task 2 test `key`.)
4. Switching between Arabic and Spanish in the book and a pop quiz in "Both" mode → each shows its own course, font and voice; progress stays separate. (Task 4 test `two_languages`, loading core + Arabic + Spanish.)
5. Every Spanish character renders (ñ á é í ó ú ü ¿ ¡ and any slang spelling) → the layout check's missing-glyph rule passes for the whole course. (Task 4 layout run.)

---

### Task 1: Core: twin label per language, small-print note on items

**Files:**
- Modify (core `/home/claude/Sirr`, branch `core-split`): `Registry.lua` (validate `it.note`, document `text.twin`, `text.twinAsk`), `Contracts.lua` (phrase/word card line), `Practice.lua` (reveal line, twin ask, feedback), `PopQuiz.lua` (reveal line), `tests/tests.lua`, `tests/fake_lang.lua`
- Modify (module `/home/claude/Sirr_Arabic`): `Arabic.lua` (sets `text.twin = "Written:"` and its twin ask), tests if wording assertions move

**Interfaces:**
- Produces:
  - item field `note` (optional string, plain Latin text): shown in small print under the meaning on phrase/word cards, in the reveal after "Check", and in wrong-answer feedback.
  - `def.text.twin` (label before the twin line; core default `"Written:"`) and `def.text.twinAsk` (the twin question; core default today's Arabic wording). The twin kind is offered only for items with `fa`, as today.
- Validation: `note`, when present, must be text; `text.twin` / `text.twinAsk` must be text.

- [ ] **Step 1: Write failing tests** (core, fake languages):
```lua
-- fake_lang: give one Fake A phrase note = "A man says: cansado"
ns.Book.Show("lesson", "x1")
ok(table.concat(M.Texts(SirrBook), "\n"):find("A man says: cansado", 1, true), "a phrase card shows its note in small print")
local ex = ns.Practice.Make(ns.LANG.xx.items["W:cansada"], "say"); StartOne(ex); ns.Practice.Reveal()
ok(ShownSub():find("A man says: cansado", 1, true), "the note shows after Check too")
ok(not table.concat(M.Texts(SirrBook), "\n"):find("Written:", 1, true) or ns.LANG.xx.text.twin == nil, "no 'Written:' line for an item without a twin")
local bad = CopyDef(FAKE); bad.id = "nn"; bad.lessons[1].items[1].note = 5
ok(not Sirr.RegisterLanguage(bad), "a note must be text")
```
  and in `Sirr_Arabic`: the existing "Written:" card and twin-question checks still pass (now from Arabic's `text`).
- [ ] **Step 2: Run** both repos' tests — Expected: the new core lines FAIL.
- [ ] **Step 3: Implement**; the note uses the existing small faded text style and `U.Fit` like the other card lines.
- [ ] **Step 4: Run** both repos' `tests/run.py`, `luacheck .`, `tools/check_layout.py` — Expected: all `ok`, 0 warnings, exit 0.
- [ ] **Step 5: Commit** in each repo: `"Notes in small print; the twin line's label comes from the language"`

### Task 2: The Sirr_Spanish repo and its registration

**Files:**
- Create repo `/home/claude/Sirr_Spanish` (`git init -b main`): `Sirr_Spanish.toc`, `Sirr_Spanish_Forever.toc`, `Data.lua` (generated), `Spanish.lua`, `tools/course.py` (a starter course: contract `m1` only, enough to register), `tools/build_data.py`, `tools/export_phrases.py`, `tools/preview.py`, `tools/check_layout.py` (shim over core's, like Sirr_Arabic's), `tests/run.py`, `tests/tests.lua`, `.github/workflows/tests.yml`, `release.yml` (ADDON: Sirr_Spanish), `.gitattributes`, `.gitignore`, `.luacheckrc` (read_globals Sirr), `LICENSE.md`, `README.md`, `CLAUDE.md`

**Interfaces:**
- Consumes: Task 1 (`note`, `text.twin`); core's `tests/mocks.lua` and `tools/render.py` via `$SIRR_CORE` (default `../Sirr`); the Sirr_Arabic repo is the pattern to copy for run.py, preview, check shim and CI.
- Produces:
  - `tools/course.py`: `UNITS` (list of strings) and `LESSONS` — each `dict(id, u, t, sub, who=None, intro=[...], p=[[es, say, meaning, note_or_None], ...], d=[[sp, es, say, meaning], ...])`. `say` is an English-reader respelling with the stressed syllable in capitals (`"es-TOY kahn-SAH-dah"`).
  - `tools/build_data.py` writes `Data.lua` with `ns.DATA = { units, lessons }`; item ids `"W:" .. es`; `k = "P"` for phrases, `"D"` for dialogue lines (with `sp`, and `ps/pa/pt/pm` for a reply to the line before, as Arabic's builder does); `s = a = es`; `t = say`; `m = meaning`; `note` when given; lessons get `speak = true`, `who`, and `plain = t`.
  - `Spanish.lua` registers `{ id = "es", name = "Español", voice = { "Mexico", "Sabina", "Raul", "Spanish", "Español" }, units = ns.DATA.units, lessons = ns.DATA.lessons, key = Key, text = { mark = "¡Hola!", tagline = "Mexican Spanish", spoken = "Spanish", ... } }`; no `font`, no tabs, no extra kinds.
  - `Key(text)`: lowercase (including Á→á etc.), strip accents (á→a … ü→u, ñ stays ñ), remove ¿ ¡ and other punctuation and spaces.

- [ ] **Step 1: Write failing tests** in `Sirr_Spanish/tests/tests.lua`:
```lua
ok(ns.LANG.es and ns.LANG.es.name == "Español", "the Spanish module registers")
ok(not ns.LANG.es.font, "Spanish uses the core's text font")
local key = ns.LANG.es.key
ok(key("¿Qué onda?") == key("que onda") and key("Mañana") ~= key("manana"), "key: accents and ¿¡ ignored, ñ kept")
-- voice_fallback
SetVoices({ "Microsoft Helena - Spanish (Spain)" }); ns.SetLang("es")
ok(ns.Speech.Voice() and ns.Speech.Voice().name:find("Spain"), "with only a Spain voice, Spanish uses it")
SetVoices({ "Microsoft Hoda - Arabic (Egypt)" })
ok(not ns.Speech.Voice() and #M.errors == 0, "no Spanish voice: silent, no errors")
ok(not ns.Speech.CanSpeak() and not Contains(ns.Practice.Kinds(AnyPhrase()), "listen"), "no Spanish voice: no listening questions")
```
- [ ] **Step 2: Run** `python3 tests/run.py` in `Sirr_Spanish` — Expected: FAIL (no module yet).
- [ ] **Step 3: Implement** the repo by copying Sirr_Arabic's structure (minus fonts, Letters, Trace, baking), with a starter `m1` of three phrases so registration validates.
- [ ] **Step 4: Run** tests, `luacheck .`, `python3 tools/check_layout.py`, `python3 tools/preview.py` — Expected: all `ok`, 0 warnings, exit 0, pictures written.
- [ ] **Step 5: Commit** `"Sirr: Spanish module"`

### Task 3: The course

**Files:**
- Modify: `Sirr_Spanish/tools/course.py`, regenerate `Data.lua`; add tests to `tests/tests.lua`

**Interfaces:**
- Consumes: Task 2's course format.
- Produces: 16 contracts in this order (ids, titles; `u` 0 = "Speak: Mexican Spanish", 1 = "Guild chat"):
  1. `m1` Sounds of Spanish (read as written: a e i o u always the same; ñ, rr, j, ll and y, silent h, c/z said as s in Mexico; 8–10 short words that show each sound)
  2. `m2` Hello, how are you? (conversation with Lupita)
  3. `m3` Who you are (name, where from, *encantada*, *mucho gusto*, learning Spanish, *tengo hijos*; conversation with Lupita)
  4. `m4` Keep the talk going (*no entiendo*, *¿me lo repites?*, *más despacio, por favor*, *¿qué significa…?* as *¿qué significa eso?*, *¿cómo se dice…?* as *¿cómo se dice esto en español?*, *no sé*, *sí / no*, *ok / sale*, *poco a poco*)
  5. `g1` Guild chat: everyday Mexican words (*¿qué onda?*, *órale*, *ahorita*, *chido*, *sale*, *neta*, *¡qué padre!*, *no manches*; *güey* taught as "what friends call each other — don't use it with strangers")
  6. `m5` Please, thanks, sorry (*por favor*, *gracias*, *de nada*, *perdón*, *disculpa*, *con permiso*, *no pasa nada*)
  7. `m6` Numbers 1 to 10 (digits in the meaning, as Arabic's numbers contract)
  8. `m7` At the taquería (*quiero unos tacos, por favor*, *para llevar / para aquí*, *agua*, *¿cuánto es?*, *la cuenta, por favor*, *sin cebolla*; conversation with Toño the waiter, *usted* from him noted)
  9. `m8` Want, like, have (*quiero…*, *me gusta…*, *no me gusta…*, *tengo…*, *no tengo tiempo*, *¿hay…?*, *no hay problema*)
  10. `m9` Asking questions (*¿qué?*, *¿quién?*, *¿dónde?*, *¿cuándo?*, *¿cómo?*, *¿por qué?*, *¿cuánto?*, *¿dónde está el baño?*)
  11. `g2` Guild chat: shorthand and play (chat shorthand as items: *xq* = *porque/por qué*, *ntp* = *no te preocupes*, *tqm* = *te quiero mucho*, *k* = *que/qué*, *q onda*, *gg*; play phrases: *¡vamos!*, *espérame*, *ya casi*, *¿me ayudas?*, *¡ya voy!*, *¿quién tanquea?*; conversation with guildmate Beto)
  12. `m10` Finding your way (*a la derecha*, *a la izquierda*, *derecho*, *cerca*, *lejos*, *aquí*, *allá*, *¿dónde está el metro?*; conversation with a passer-by)
  13. `m11` Today, tomorrow, now (*hoy*, *mañana*, *ayer*, *ahora*, *ahorita* (Mexican "in a bit / right now"), *luego*, *¿qué hora es?*)
  14. `m12` I play, I'll play (*juego todos los días*, *¿a qué juegas?*, *hablo un poco de español*, *trabajo*, *voy a jugar mañana*, *no juego*)
  15. `m13` What did you do? (*fui*, *vi*, *comí*, *jugué*, *¿qué hiciste hoy?*, *no fui*)
  16. `m14` How you feel (*estoy cansada*, *estoy contenta*, *tengo hambre*, *estoy aburrida*, *¡qué bonito!*, *te extrañé*; each gendered one with its `note`)
  Every contract: 6–10 phrases; intros of 1–2 short plain paragraphs (how it's said in Mexico, the one rule that matters); conversations 4–6 lines. Names are made up.

- [ ] **Step 1: Write failing tests**:
```lua
ok(#ns.LANG.es.lessons == 16 and #ns.LANG.es.units == 2, "16 contracts in 2 units")
for _, L in ipairs(ns.LANG.es.lessons) do
    local n = 0; for _, it in ipairs(L.items) do if it.k == "P" then n = n + 1 end end
    ok(n >= 6 and n <= 10, L.id .. ": 6-10 phrases")
end
-- womans_forms: no line Rose says ends a gendered adjective in -o where -a exists in the course
for _, it in ipairs(RoseLines()) do  -- phrases + dialogue lines with sp == "a"
    ok(not MasculineAdjective(it.a), "woman's form: " .. it.a)
end
ok(ns.LANG.es.items["W:estoy cansada"].note == "A man says: cansado", "the man's form is noted")
ok(AllRespelled(), "every item has a pronunciation respelling with a capitalised stressed syllable")
```
  (`MasculineAdjective` checks the course's gendered words list kept in tests: cansado, contento, aburrido, listo, nuevo, encantado, mexicano, preocupado, ocupado, enojado.)
- [ ] **Step 2: Run** — Expected: FAIL (starter course only).
- [ ] **Step 3: Write the course.** Check phrases against published Mexican Spanish learning material (search the web; note sources in a comment block at the top of `course.py`, like Arabic's). Regenerate `Data.lua`; write `tools/export_phrases.py` output to `/tmp/sirr_spanish_phrases_to_check.csv`.
- [ ] **Step 4: Run** tests, `luacheck .`, `python3 tools/check_layout.py` (all sizes), `python3 tools/preview.py`; look at a lesson page and a conversation picture — Expected: all clean.
- [ ] **Step 5: Commit** `"Spanish course: 16 contracts, guild chat"`

### Task 4: Both languages together, docs, CI

**Files:**
- Modify: `Sirr_Spanish/tests/run.py` (an option or a second run that also loads Sirr_Arabic from `$SIRR_ARABIC`, default `../Sirr_Arabic`), `tests/tests.lua`, `.github/workflows/tests.yml`, `README.md`, `CLAUDE.md`; core `README.md` (mentions the Spanish module)

- [ ] **Step 1: Write failing tests** (`two_languages`, run with core + Arabic + Spanish):
```lua
ok(ns.LANG.ar and ns.LANG.es, "both languages load together")
M.Button(SirrBook, "Español"):Click(); ns.Book.Show("home")
ok(ns.Lang().id == "es" and not ns.Book.HasPage("letters"), "Spanish shows no Letters tab")
M.Button(SirrBook, "Arabic"):Click()
ok(ns.Lang().id == "ar" and ns.Book.HasPage("letters"), "Arabic brings its tabs back")
AnswerQuickRound("es", 3); AnswerQuickRound("ar", 2)
ok(ns.P("es").xp > 0 and ns.P("ar").xp > 0 and ns.P("es").srs ~= ns.P("ar").srs, "progress stays separate")
SirrDB.set.quiz.lang = "both"; ShowQuiz(); local first = ns.Quiz.Lang(); ShowQuiz()
ok(ns.Quiz.Lang() ~= first, "pop quizzes take turns between the languages")
```
- [ ] **Step 2: Run** — Expected: FAIL until run.py can load Arabic too.
- [ ] **Step 3: Implement**; CI checks out `Roselaine1/Sirr` and `Roselaine1/Sirr_Arabic` next to the module and runs both the Spanish-only and the together runs, the layout check and luacheck. README for Rose (install: clone into `_forever_\Interface\AddOns\Sirr_Spanish`, full restart; what it teaches; the guild-chat track); CLAUDE.md (course format, woman's forms + notes, Mexican usage, layout check before commits, export for a native speaker).
- [ ] **Step 4: Run** everything in all three repos — Expected: all `ok`, 0 warnings, layout exit 0.
- [ ] **Step 5: Commit** each changed repo `"Spanish alongside Arabic; docs"`.
