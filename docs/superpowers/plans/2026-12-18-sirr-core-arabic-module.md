# Sirr core + Arabic module (plan 1 of 4) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Split Sirr into a core addon and a `Sirr_Arabic` module, and add the language switch, the Home tab (Quick round, readiness note), pop quizzes and the automatic text-fit check.

**Architecture:** The core (repo `/home/claude/Sirr`, addon `Sirr`) owns progress, the deck, practice, the book and all generic pages, and exposes a global `Sirr.RegisterLanguage(def)`. Language addons depend on it and register a validated definition with their course data and optional hooks (extra tabs, exercise kinds, lesson sections, answer comparison). Progress is kept per language in `SirrDB.lang[id]`; the old single-language save migrates once.

**Tech Stack:** Lua 5.1 (WoW: Forever, Interface 16001); Python 3 + lupa (tests), Pillow + fontTools + uharfbuzz (builders, preview, layout check).

**Spec:** `docs/superpowers/specs/2026-12-18-sirr-core-and-language-modules-design.md`

Later plans (separate, each shippable alone): 2 Spanish module, 3 pictures, 4 desktop companion.

## Global Constraints

- Interface 16001; both `X.toc` and `X_Forever.toc` per addon, CRLF; author "Rose Laine"; GPL-3.
- Each addon is its own repo cloned straight into `_forever_\Interface\AddOns\<Name>`; dev files (`tests/`, `tools/`, `docs/`, `.github/`) are `export-ignore`d.
- Nothing runs on its own outside the game, nothing downloads or runs code; no scheduled tasks.
- No feature reachable only by slash command; `/sirr` may exist.
- Every sound has a volume control. UI scales; book fits the screen (4K TV).
- Arabic text only through the baked-font builder; raw Arabic in Lua shows boxes.
- Everything Rose says in a target language is a woman's form; things said to her use the forms for a woman.
- Look: parchment cards as in `docs/superpowers/specs/mockups/home-options.html` options A (book) and C (pop quiz).
- A failing module never breaks the others; handlers never cascade errors.
- `python3 tests/run.py` in each repo: every line `ok`. luacheck: 0 warnings.
- Fetch before push, rebase, never force-push. Commit trailers: `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>` and `Claude-Session: https://claude.ai/code/session_01T5NatEFtCXdddbkqGqH6pZ`.

## Review Focus

1. Old save from today's Sirr (top-level `xp/done/srs/known/streak/traced`) → all of it appears under Arabic after the update, nothing lost, migration runs once. (Task 1 test `migration`.)
2. Core installed with no language module, or Arabic module without core → book opens with a plain "Install a language" message / Arabic addon stays quiet, no Lua error. (Task 2 test `no_language`; Task 3 toc `Dependencies`.)
3. A module with a broken lesson (missing meaning, duplicate id) → that module is skipped with a plain message, the other still works. (Task 1 test `validation`.)
4. Pop quiz while a flight-path game (TidesAloftFrame / StarsAloftFrame) is shown, or the book is open, or a group invite is up → no quiz; it shows later when clear. (Task 5 test `never_cases`.)
5. Long English meaning or long Arabic phrase at the smallest window size → wraps inside its card, never spills. (Task 6 layout check over every lesson's cards.)

---

### Task 1: Core registry, safe handlers, per-language progress

**Files:**
- Create: `Registry.lua`, `tests/fake_lang.lua`
- Modify: `Core.lua`, `Sirr.toc`, `Sirr_Forever.toc`, `tests/run.py`, `tests/tests.lua` (split later in Task 3)

**Interfaces:**
- Produces:
  - global `Sirr = { version = "2.0.0", RegisterLanguage = function(def) -> ok:boolean, err:string|nil }`
  - `ns.Safe(fn) -> fn`: wraps a handler; first error per handler goes to `geterrorhandler()`, later ones are dropped.
  - `ns.Langs` (array of registered defs, in registration order), `ns.LANG[id] = def`, `ns.Failed` (array of `{id, reason}`).
  - `ns.Lang() -> def|nil` (current), `ns.SetLang(id)`, saved in `SirrDB.set.lang`.
  - `ns.P(id?) -> progress table` for current (or given) language: `{ xp, done, srs, known, streak = {d,n}, traced }`.
  - On registration the core fills `def.items` (by id), `def.lesson` (by id), `def.words` (array, non-letter items, first occurrence), sets `lesson.i`, `it.lesson`, `it.speak`.
  - All existing Core functions (`Level, Rank, AddXP, AddToDeck, Reviewed, Due, DeckSize, NextLesson, Touch, Streak, LetterScore`) now act on `ns.P()` and `ns.Lang()`.
- Definition fields: required `id` (string `^[a-z][a-z_]*$`), `name`, `units` (array of strings), `lessons` (array; each `{id, u, t, sub, intro, items}`; each item `{k, id, s, m}` plus `a` for non-letter items). Optional `font`, `voice` (array of name hints), `tabs`, `kinds`, `sections`, `key`, `feedback`, `pictures`.

- [ ] **Step 1: Write failing tests** in `tests/tests.lua` (core part) using `tests/fake_lang.lua` (a tiny English→Latin language `id="xx"`, 2 units, 3 lessons, 8 items, one dialogue with `ps/pa/pt/pm`):
```lua
ok(Sirr and Sirr.RegisterLanguage, "the core offers RegisterLanguage")
local okReg = Sirr.RegisterLanguage(FAKE)               -- from fake_lang.lua
ok(okReg and ns.LANG.xx and ns.LANG.xx.items["W:hola"], "a valid language registers and is indexed")
local bad = CopyDef(FAKE); bad.id = "yy"; bad.lessons[1].items[1].m = nil
local okBad, why = Sirr.RegisterLanguage(bad)
ok(not okBad and why:find("meaning") and ns.Failed[1].id == "yy", "validation: a broken lesson rejects only that module")
local dup = CopyDef(FAKE); dup.id = "zz"; dup.lessons[2].id = dup.lessons[1].id
ok(not Sirr.RegisterLanguage(dup), "validation: duplicate lesson ids")
ok(not Sirr.RegisterLanguage(FAKE), "the same id twice is refused")
-- migration
SirrDB = { xp = 140, done = { s1 = true }, srs = { ["L:ب"] = { b = 2, d = 5 } }, known = { ["ب"] = 3 }, streak = { d = 9, n = 4 }, traced = 2, set = { volume = 55 } }
M.Fire("ADDON_LOADED", "Sirr")
ok(SirrDB.lang.ar.xp == 140 and SirrDB.lang.ar.srs["L:ب"].b == 2 and SirrDB.lang.ar.streak.n == 4 and SirrDB.xp == nil and SirrDB.set.volume == 55 and SirrDB.v == 2, "migration: the old save moves under Arabic, settings stay")
M.Fire("ADDON_LOADED", "Sirr")
ok(SirrDB.lang.ar.xp == 140, "migration runs once")
-- safe handlers
local calls = 0
local f = ns.Safe(function() calls = calls + 1; error("boom") end)
f(); f()
ok(calls == 2 and #M.errors == 1, "a failing handler reports once and keeps running")
```
- [ ] **Step 2: Run** `python3 tests/run.py` — Expected: FAILED lines for each new check (Sirr is nil).
- [ ] **Step 3: Implement** `Registry.lua` (validation returns the first problem as a sentence naming the lesson/item, e.g. `"lesson e2, item 3: no meaning"`), the `Sirr` global, `ns.Safe` (wrap `ns.On` handlers and `U.Button` OnClick with it), per-language progress in `Core.lua` and the migration in the `ADDON_LOADED` handler (only when `SirrDB.v` is nil and any of the old top-level keys exist; unknown keys are left alone). Toc load order: `Core.lua, Registry.lua, Speech.lua, UI.lua, ...`.
- [ ] **Step 4: Run** `python3 tests/run.py` — Expected: every line `ok` (the Arabic checks still run in this task because Arabic data is still in the repo; it registers through `Sirr.RegisterLanguage` from a temporary `Arabic.lua`).
- [ ] **Step 5: Commit** `git commit -m "Core: language registry, safe handlers, per-language progress and migration"`

### Task 2: Move language-specific behaviour behind hooks

**Files:**
- Modify: `Practice.lua`, `Contracts.lua`, `Speech.lua`, `Dictionary.lua`, `UI.lua`, `Settings.lua`, `Review.lua`
- Create: `Arabic.lua` (temporary, moves out in Task 3)

**Interfaces:**
- Consumes: Task 1 (`ns.Lang()`, `ns.P()`, def indices).
- Produces (hook contract a module may supply):
  - `def.kinds[name] = { applies = function(it) -> bool, weight = n, make = function(it, ex) end }` — `make` fills the same `ex` fields core kinds use (`ask, big, size, sub, english, hear, say, opts, build, self, reveal`).
  - `def.feedback(it, right) -> string|nil` (wrong-answer text for module items; core default is `"Answer: s · t · m"`).
  - `def.onAnswer(it, right)` (Arabic: letter score).
  - `def.sections(lesson, parent, y, width) -> newY` drawn before core's phrase/word/dialogue sections (Arabic: letter cards).
  - `def.key(text) -> string` for comparing answers (core default: lowercase, strip punctuation and spaces).
  - `def.voice = { hints... }`; `ns.Speech.Voice()` picks the first installed voice whose name contains a hint of the current language.
  - `def.tabs = { { key, label, fill, order } }` registered as book pages, shown only while that language is current.
  - `ns.TextFont()` (core Latin font, `Fonts/SirrText.ttf`) and `ns.TargetFont()` (`def.font` or `ns.TextFont()`).
- Core kinds stay in `Practice.lua`: `mean, rev, listen, say, shadow, reply, twin, buildW`. Moving to Arabic: `sound, shape, hearL, translit, buildL`, `Contracts.Sounds`, `LetterCard`, the Letters and Trace pages, `ns.Bare`, `ns.Chars`, Arabic `Key`.

- [ ] **Step 1: Write failing tests** (core, fake language only — Arabic not loaded in this run):
```lua
-- run with only fake_lang registered
ok(ns.Lang().id == "xx", "the only language is current")
local kinds = table.concat(ns.Practice.Kinds(ns.LANG.xx.items["W:hola"]), ",")
ok(not kinds:find("sound") and kinds:find("say"), "core kinds only for a language without extra kinds (" .. kinds .. ")")
ns.Book.Show("lesson", "x1")
ok(M.Button(SirrBook, "Start the test") and not M.Button(SirrBook, "Trace it"), "a plain language's lesson page has no letter cards")
ok(not ns.Book.HasPage("letters") and not ns.Book.HasPage("trace"), "no Letters/Trace tabs without Arabic")
-- no_language: fresh start with no module registered
ResetCore(); SirrMinimapButton:Click("LeftButton")
ok(table.concat(M.Texts(SirrBook), "\n"):find("Install a language", 1, true) and #M.errors == 0, "core alone: a plain message, no errors")
```
  and keep the existing Arabic checks (still registered in this task via `Arabic.lua`) passing.
- [ ] **Step 2: Run** `python3 tests/run.py` — Expected: the new lines FAIL.
- [ ] **Step 3: Implement** the hooks, move Arabic-only code into `Arabic.lua`, `Letters.lua`, `Trace.lua` (still in this repo), make `tests/run.py` accept `--langs xx` / `--langs xx,ar` to choose which definitions load, and build `Fonts/SirrText.ttf` with a new `tools/build_text_font.py` (Amiri subset to Latin + the transliteration characters already listed in `build_data.py`'s `latin` set).
- [ ] **Step 4: Run** `python3 tests/run.py --langs xx` and `python3 tests/run.py --langs xx,ar` — Expected: every line `ok` both times.
- [ ] **Step 5: Commit** `git commit -m "Core: language hooks; Arabic-only code behind them"`

### Task 3: The Sirr_Arabic module repo

**Files:**
- Create repo `/home/claude/Sirr_Arabic` with: `Sirr_Arabic.toc`, `Sirr_Arabic_Forever.toc` (`## Dependencies: Sirr`, `## Title: Sirr: Arabic`), `Data.lua` (generated), `Arabic.lua`, `Letters.lua`, `Trace.lua`, `Fonts/SirrNaskh.ttf`, `Fonts/OFL.txt`, `tools/` (`course.py, build_data.py, bake.py, export_phrases.py, preview.py, Amiri-Regular.ttf`), `tests/` (`run.py, tests.lua`), `.github/workflows/tests.yml, release.yml`, `.gitattributes, .gitignore, .luacheckrc, LICENSE.md, README.md, CLAUDE.md`
- Remove from core: those same files; core keeps `tests/mocks.lua` and its own tests.

**Interfaces:**
- Consumes: Task 2 hook contract; core loaded from `$SIRR_CORE` (default `../Sirr`) by `tests/run.py`.
- Produces: `Data.lua` returns its data on the addon's `ns`: `ns.DATA = { units, letters, lessons, alone, extra, uiAr }`; `Arabic.lua` calls `Sirr.RegisterLanguage({ id = "ar", name = "Arabic", font = ..., voice = { "Arabic", "Hoda", "Naayf", "Hamed" }, units = ns.DATA.units, lessons = ns.DATA.lessons, tabs, kinds, sections, key, feedback, onAnswer })` at file load.

- [ ] **Step 1: Write failing test** in `Sirr_Arabic/tests/tests.lua`: the moved Arabic checks (all current Arabic tests: baked text, letter-by-letter, the s1 and e1 contracts, review, letters, tracing, dictionary, role-play, quick checks) plus:
```lua
ok(ns.LANG.ar and ns.LANG.ar.name == "Arabic" and #ns.LANG.ar.lessons == 33, "the Arabic module registers its 33 contracts")
ok(ns.Book.HasPage("letters") and ns.Book.HasPage("trace"), "Arabic brings Letters and Trace")
```
- [ ] **Step 2: Run** `python3 tests/run.py` in `Sirr_Arabic` — Expected: FAIL (files not moved yet).
- [ ] **Step 3: Move** the files (`git mv` within core first, then copy to the new repo and `git rm` from core), point `build_data.py` at `ns.DATA`, set `.toc` files, CI: `tests.yml` checks out `Roselaine1/Sirr` next to the module and runs `SIRR_CORE=../Sirr python3 tests/run.py`.
- [ ] **Step 4: Run** tests in both repos — Expected: every line `ok` in each; `luacheck .` 0 warnings in each.
- [ ] **Step 5: Commit** in each repo (`"Arabic moves to its own module"` / `"Sirr: Arabic module"`).

### Task 4: Language switch, Home tab, Quick round, readiness, combat hide, resume

**Files:**
- Create (core): `Home.lua`
- Modify (core): `UI.lua` (header switch, tabs per language), `Core.lua`, `Contracts.lua` (remove "Today's session", resume), `Review.lua` (remove "today" mode)

**Interfaces:**
- Produces:
  - `ns.QuickRound(n = 8) -> { item ids }`: due cards (shuffled, oldest due first among ties), then new items from `ns.NextLesson()` not yet in the deck, in lesson order; new items are added to the deck when answered.
  - `ns.Ready(id?) -> { ready:boolean, known:number (0..1), left:integer, deck:integer }`: `known` = share of deck cards with `b >= 4`; `left` = contracts not done; `ready = deck > 0 and known >= 0.75 and left <= 3`.
  - `ns.P().resume[lessonId] = { ids = {...}, kinds = {...}, at = n }` while a contract test is half done; cleared when it finishes.
  - Header: language switch buttons (one per registered language), current one highlighted; switching re-shows the current page for the new language.
  - `PLAYER_REGEN_DISABLED` hides `SirrBook`; `PLAYER_REGEN_ENABLED` does not reopen it.
- Home (layout A, mockup option A): Quick round card (`"Quick round"`, `"8 cards · about 2 minutes"`, line naming how many reviews/new, buttons `Go` and `Speaking drill`), readiness card (meter + `"Not yet: 61% of your deck is well known (goal 75%), 9 contracts left."` / `"Ready for the next set: ask Claude for the next lessons."`), and the next/recent contracts list. Home is the first tab (order 5).

- [ ] **Step 1: Write failing tests** (core, fake language plus a second fake `id="yy"` so the switch has two):
```lua
ok(M.Button(SirrBook, "Fake A") and M.Button(SirrBook, "Fake B"), "the header switch lists every language")
M.Button(SirrBook, "Fake B"):Click()
ok(ns.Lang().id == "yy" and SirrDB.set.lang == "yy", "switching language is remembered")
local q = ns.QuickRound()
ok(#q == 8 or #q == ns.DeckSize() + NewLeft(), "a quick round is 8 cards when there are enough")
-- due first
SeedDeck({ due = 3 })
q = ns.QuickRound()
ok(ns.P().srs[q[1]] and ns.P().srs[q[3]] and not ns.P().srs[q[4]], "due cards come first, then new ones")
-- readiness
SeedDeck({ known = 30, unsure = 10 }); MarkDone(all_but = 3)
local r = ns.Ready()
ok(r.ready and math.abs(r.known - 0.75) < 0.001 and r.left == 3, "ready at 75% known and 3 contracts left")
MarkDone(all_but = 4)
ok(not ns.Ready().ready, "not ready with 4 contracts left")
-- resume
StartContractTest("x2"); AnswerRight(2); ns.Book.Show("home")
ns.Book.Show("lesson", "x2"); M.Button(SirrBook, "Continue the test"):Click()
ok(ns.Practice.Progress() == 3, "a half-done contract continues where it stopped")
-- combat
ns.Book.Show("home"); M.Fire("PLAYER_REGEN_DISABLED")
ok(not SirrBook:IsShown(), "the book hides in combat")
```
- [ ] **Step 2: Run** — Expected: FAIL.
- [ ] **Step 3: Implement** as specified; the Speaking drill button opens the existing drill.
- [ ] **Step 4: Run** tests in core and in `Sirr_Arabic` — Expected: all `ok` (Arabic's old "Today's session" checks are replaced by Quick round checks on Arabic data).
- [ ] **Step 5: Commit** `"Home tab: quick round, readiness, language switch; hide in combat; resume contracts"`

### Task 5: Pop quiz

**Files:**
- Create (core): `PopQuiz.lua`, `Sounds/pageturn.ogg`, `tools/make_pageturn.py`
- Modify (core): `Settings.lua`, `Core.lua` (defaults), toc

**Interfaces:**
- Consumes: `ns.QuickRound`, `ns.Practice` (the pop quiz reuses practice exercises in a small frame `SirrPopQuiz`, 340 wide, parchment card C).
- Produces:
  - Settings defaults: `set.quiz = { mode = "sometimes", lang = "both", volume = 0, pausedUntil = 0, point = nil }`; modes `off` / `sometimes` (20 min) / `often` (10 min).
  - `ns.Quiz.Blocked() -> reason:string|nil` (nil means a quiz may show). Reasons, checked in this order: `"off"`, `"paused"`, `"too soon"`, `"combat"` (`UnitAffectingCombat("player")`), `"instance"` (`IsInInstance()` true), `"casting"` (`UnitCastingInfo` / `UnitChannelInfo`), `"invite"` (`StaticPopup_Visible("PARTY_INVITE")` or `LFGDungeonReadyPopup` / `ReadyCheckFrame` shown), `"book"` (`SirrBook` shown), `"cinematic"` (`CinematicFrame` / `MovieFrame` shown), `"flight game"` (`TidesAloftFrame` or `StarsAloftFrame` shown), `"not idle"` (not `UnitOnTaxi("player")` and not (`IsResting()` and player position unchanged for 60 s)).
  - `ns.Quiz.Tick()` every 5 s (one `C_Timer.NewTicker`): when `Blocked()` is nil, shows 3 cards: due first, else the lowest-box known cards; language per `set.quiz.lang` (`both` alternates among installed languages).
  - Card buttons: `✕` (close), `Not now` (pause 30 min), `Open the book`; draggable, position saved in `set.quiz.point`; hides on `PLAYER_REGEN_DISABLED` and keeps answers already given.
  - Sound: `PlaySoundFile` of `pageturn.ogg` on the SFX channel only when `set.quiz.volume > 0`, scaled by temporarily setting nothing global: the file is pre-rendered at three loudness levels (`pageturn_1/2/3.ogg`) and the slider (0–3) picks one, so no game volume is changed.
- Settings page: "Pop quizzes: Off / Sometimes / Often", "Quiz language", "Pop-quiz sound" slider.

- [ ] **Step 1: Write failing tests**:
```lua
-- never_cases: each condition alone blocks the quiz
for _, case in ipairs({ "combat", "instance", "casting", "invite", "book", "cinematic", "flight game" }) do
    SetIdleOnTaxi(); SetCondition(case, true)
    ok(ns.Quiz.Blocked() == case, "no pop quiz: " .. case)
    SetCondition(case, false)
end
SetIdleOnTaxi()
ok(ns.Quiz.Blocked() == nil, "on a flight path with nothing else going on, a quiz may show")
ns.Quiz.Tick()
ok(SirrPopQuiz:IsShown() and ns.Quiz.Count() == 3, "it shows three cards")
M.Button(SirrPopQuiz, "Not now"):Click()
ok(not SirrPopQuiz:IsShown() and ns.Quiz.Blocked() == "paused", "Not now pauses quizzes")
M.now = M.now + 30 * 60 + 1
ok(ns.Quiz.Blocked() == "too soon" or ns.Quiz.Blocked() == nil, "after 30 minutes the pause ends")
SetResting(true); StandStill(59)
ok(ns.Quiz.Blocked() == "not idle", "in town, not before a minute standing still")
StandStill(1)
ok(ns.Quiz.Blocked() == nil or ns.Quiz.Blocked() == "too soon", "in town after a minute: allowed")
SirrDB.set.quiz.mode = "off"
ok(ns.Quiz.Blocked() == "off", "Off means off")
SirrDB.set.quiz.volume = 0; ShowQuiz()
ok(#M.sounds == 0, "silent by default")
SirrDB.set.quiz.volume = 2; ShowQuiz()
ok(M.sounds[#M.sounds]:find("pageturn_2"), "the slider picks the sound's loudness")
```
- [ ] **Step 2: Run** — Expected: FAIL.
- [ ] **Step 3: Implement** `PopQuiz.lua`; make the three OGG files with `tools/make_pageturn.py` (synthesised paper rustle: filtered noise bursts, 0.35 s, mono 44.1 kHz; levels −24/−16/−9 dBFS; needs `pip install numpy soundfile`). Mocks gain the conditions used above.
- [ ] **Step 4: Run** core and Arabic tests — Expected: all `ok`.
- [ ] **Step 5: Commit** `"Pop quizzes: only when idle, three cards, Not now, own sound volume"`

### Task 6: Text-fit check and parchment polish

**Files:**
- Create (core): `tools/render.py` (the renderer from today's `preview.py`, as a module), `tools/check_layout.py`
- Modify: `Sirr_Arabic/tools/preview.py` (uses core's `render.py`), any page whose text fails the check
- Modify: both repos' `tests.yml` to run the layout check

**Interfaces:**
- Produces: `python3 tools/check_layout.py [--langs xx|ar] [--sizes small,default,4k]` → exit 0 when clean, else prints one line per problem: `<page> <size>: "<text start>" spills right by 14px` / `overlaps "<other text>"` and exits 1. Sizes: book scale at 1280×720, 1920×1080, 3840×2160 with the Window size slider at its min, default and max.
- Rules: a FontString's drawn extent (measured with the real font file at its size, wrapped at its set width; Amiri line height 1.76× size) must stay inside its own set box and inside its nearest framed ancestor (card, button, page); two visible FontStrings in the same frame must not intersect. Pages covered: every tab, every lesson page, every exercise kind (one of each per language), the pop quiz, the end cards.
- Fix rule when something fails: give the text room or let it wrap; shrink a font only down to 14 px (UI) / 26 px (Arabic); never clip silently.

- [ ] **Step 1: Write failing test**: run `python3 tools/check_layout.py --langs ar` against today's pages (the e6 lesson's written-twin lines and the 33 lesson pages are known tight spots).
- [ ] **Step 2: Run** — Expected: exit 1 with at least one problem listed (if it exits 0 on the first run, seed a deliberately overlong meaning in a test fixture to prove the check fails, then remove it).
- [ ] **Step 3: Fix** each reported page per the fix rule; match mockup A/C spacing (18 px outer margin, 12 px gaps between cards).
- [ ] **Step 4: Run** the check for `xx` and `ar` at all three sizes — Expected: exit 0; tests still all `ok`.
- [ ] **Step 5: Commit** `"Layout check: no text leaves its box, every page, three sizes"`

### Task 7: Docs, CI and handover

**Files:**
- Modify: both repos' `README.md`, `CLAUDE.md`, `.gitattributes` (export-ignore `docs/`), workflows.

- [ ] **Step 1:** README for core (install core + a language, Home, pop quizzes, settings) and Arabic (what it teaches); CLAUDE.md in each with the registry contract, the hook list, the layout check, and the "woman's forms" rule.
- [ ] **Step 2: Run** both test suites, both layout checks, luacheck in both — Expected: all clean.
- [ ] **Step 3:** When Rose has created `Roselaine1/Sirr` and `Roselaine1/Sirr_Arabic`: `add_repo` each with push access, add remotes, fetch, rebase, push; confirm GitHub checks pass.
- [ ] **Step 4: Commit** `"Docs for the core/module split"` (before pushing).
