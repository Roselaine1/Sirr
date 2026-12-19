# Sirr: a language-learning core with Arabic and Spanish modules, pop quizzes and a desktop companion

Status: design, awaiting Rose's approval. Date: 2026-12-18.

## Intent and why

Rose plays WoW: Forever and wants to learn languages in the idle moments of play: on flight
paths, waiting for groups, standing in town. Sirr already teaches Arabic (Egyptian for speaking,
the script and standard Arabic for reading). She now wants:

- **Mexican Spanish too**, from zero, mainly so she can talk with her Mexican guild.
- **One engine, several languages**: a core addon that runs everything common, and each
  language as a module addon that plugs into it.
- **To be tested at random** while idle (pop quizzes), not only when she opens the book.
- **To continue on her desktop**, outside the game, with the same progress.
- **A note telling her when she's ready for the next set** of lessons.
- **Pictures** that help meaning: scene pictures for phrases, word pictures for single words.
- Failure checks throughout, only the code that's needed, and **text that always stays inside
  its box** ("triple check that the font stays where it's supposed to").
- Everything she says in the target language is in a **woman's form**; everything said to her is
  the form used for a woman.

Success: she opens Sirr for two minutes at a time and makes progress in either language; pop
quizzes appear only when she's plainly idle and never get in the way; progress follows her to
the desktop and back without loss; nothing ever shows a Lua error or spilled text.

## Goals

1. Split Sirr into a core addon and language modules (Arabic now, Spanish new).
2. A Mexican Spanish module from zero, built on the same research-backed method as the Arabic
   one (whole phrases, spoken recall, shadowing, role-play, spaced and interleaved review).
3. Home screen with a Quick round; pop quizzes with strict "only when idle" rules.
4. "Ready for the next set" note in each language.
5. Scene and word pictures in a 1950s retro American cartoon style, made with Canva's image tool.
6. A desktop companion: a small Python program Rose starts herself, which opens the same course
   as a local page in Firefox and syncs progress with the game's saved file.
7. Automated checks: data, behaviour, and text fitting inside its box on every page.

## Non-goals

- No online services from inside the addon (addons can't), no account or server.
- No automatic updater, no scheduled tasks, nothing that starts with Windows (Rose's rule for
  all her repos). The desktop program runs only when she starts it.
- No new Arabic lesson content in this project beyond what already exists (the "next set" note
  says when; the next set itself is a later project).
- No speech recognition: speaking is self-graded.

## Anti-goals (would be a failure even if it works)

- A pop quiz appearing in combat, in a dungeon, raid, battleground or arena, while casting, or
  while a group invite is up. Or appearing so often it's annoying.
- Text spilling outside its frame or overlapping other text, at any window size, in any language.
- Losing progress when syncing with the desktop, or the desktop overwriting the game's file
  while the game is running.
- A generic look: the UI keeps the parchment-card look Rose chose (see "Look"), and the pictures
  carry the character.
- Masculine forms in anything Rose says.

## Constraints

- WoW: Forever client: modern API, Interface 16001, Lua 5.1, secret values in combat/instances.
  Addons can't go online; SavedVariables are written only on logout or /reload.
- Each addon must be its own folder at the top of `Interface\AddOns`, cloned straight there with
  GitHub Desktop; dev files are `export-ignore`d.
- Arabic must keep going through the baked-font pipeline (`tools/build_data.py`): WoW can't shape
  Arabic, so raw Arabic in Lua shows boxes.
- Every sound has a volume control. The UI scales on a 4K TV. No slash-command-only features.
- Canva's free plan gives a limited monthly allowance of AI images: pictures are optional data;
  a card with no picture still works.
- Author: Rose Laine. GPL-3 like the current Sirr.

## Approaches considered

### Structure
- **Core addon + one addon per language (chosen, Rose's call).** Install only the languages
  wanted; each language owns its content, font and special tabs.
- One addon with all languages inside. Simpler install, but every language's data loads always
  and Arabic's font and tools sit in Spanish's way. Rejected by Rose.

### Repositories (Claude's call)
Three repos, each cloned straight into AddOns: `Sirr` (core), `Sirr_Arabic`, `Sirr_Spanish`.
A single repo with three folders can't be cloned straight into AddOns. Rose creates the three
empty repos under her GitHub account (Claude can't create repos); the current local Sirr history
stays with the core repo, and the Arabic files move to `Sirr_Arabic` without their history (they
were written in the last two days; nothing is lost that matters).

### Desktop companion (Rose picked option 1)
1. **Python program that opens the course as a local page in Firefox (chosen).** Firefox shapes
   Arabic and can use the Windows voices; Python is already on her PC (GuildLingo); local-only.
2. Python program with its own window (tkinter): draws Arabic badly, needs extra speech
   libraries. Rejected.
3. Packaged .exe: heavy, and unsigned home-made .exe files get flagged by Windows Defender.
   Rejected.

### Pictures
- Pictures as the main explanation: rejected after testing. A picture of "I'd like a coffee,
  please" just reads "coffee".
- **Scene pictures set the situation, the card gives the task in English; single words get their
  own picture (chosen, Rose: "do both").**
- Style tests: Persian miniature and lotería (too foreign to read quickly), comic strip and
  1950s diner. **Rose picked the 1950s retro American cartoon style.**

### Look
Tried: parchment (Sirr today), lantern lattice, cipher dossier, field notebook, per-language
skins, 1950s diner UI, comic book UI. Rose found the alternatives too generic or too loud and
**chose the parchment card look** of the first mockups: the full book (layout A) and the small
card (C) for pop quizzes. The mockup is in `docs/superpowers/specs/mockups/home-options.html`
(options A and C; option B is not used). Its fonts and colours match Sirr today
(Cormorant-style serif, Amiri, ink on parchment, wine accents, dark header bar).

## The design

### 1. Core and modules

**`Sirr` (core)** owns: saved progress, the review deck (spaced intervals), XP/level/streak,
events, the book window and its tabs, Home, Contracts map and lesson pages, the practice
exercises that work for any language (meaning, say-it-aloud, shadow, listen, role-play reply,
build-the-sentence, formal twin where a module provides one), Review, Dictionary, Settings,
the minimap button, speech, pop quizzes, the readiness note, and the export/import of progress
for the desktop.

**A language module** registers itself with the core when it loads:

```lua
Sirr.RegisterLanguage({
  id = "ar",                 -- short id, also the saved-progress key
  name = "Arabic",           -- shown in the language switch
  font = "...ttf",           -- optional: a font for target-language text
  voice = { "Arabic", "Hoda", "Naayf" },   -- name hints for picking a Windows voice
  units, lessons, words,     -- the course data (generated)
  tabs = { ... },            -- optional extra tabs (Arabic: Letters, Trace)
  kinds = { ... },           -- optional extra exercise kinds (Arabic: letter sound/shape, spelling)
  key = function(text) end,  -- optional: how answers are compared (Arabic strips vowel marks)
  pictures = { ... },        -- optional: picture textures by scene / word id
})
```

The core **validates** every registration (required fields, every lesson item has an id, text,
meaning; ids unique; pictures point at textures that exist in the module's table). A module that
fails validation is not loaded; the book shows a plain message "Sirr: the Spanish module couldn't
load (reason)". The other languages keep working. Every event handler and button runs through a
protected call that reports once and keeps the addon alive.

**Saved progress** (`SirrDB`, owned by the core): settings shared across languages, plus
`SirrDB.lang[id] = { xp, done, srs, known, streak, ... }` per language. Rose's current Sirr
progress moves into `lang.ar` automatically on first load (a one-time migration with a check).

**`Sirr_Arabic`**: today's Arabic course and baked font, Letters and Trace tabs, letter exercises.
**`Sirr_Spanish`**: new (section 3). Both `## Dependencies: Sirr`.

### 2. Using it in idle moments

**Language switch** in the book's header; it remembers the last language.

**Home tab (layout A)**: a Quick round card on top (8 cards, about 2 minutes: due reviews first,
then the next new phrases, mixed from every lesson), with a Speaking drill button; the
readiness note; recent and next contracts.

**Nothing is lost when closing partway**: each answer counts when given; a half-done contract
remembers where it stopped.

**Combat**: the book and any pop quiz hide when combat starts and the book can reopen after.

**Pop quiz (card C)**, a small parchment card, draggable, position remembered:
- Appears only when idle: on a flight path, or standing still in a city/inn (resting) for about a
  minute. Never: in combat, in a dungeon/raid/battleground/arena, while casting or channelling,
  with a group/LFG invite or ready check up, with the book open, or when a cinematic plays.
- At most once every 10 minutes (Settings: Off / Sometimes = 20 min / Often = 10 min).
- Also never while one of Rose's flight-path game addons (Tides Aloft, Stars Aloft) has its game
  window open: the quiz waits until it closes (Claude's call, from "never get in the way").
- Language: Settings choice Arabic / Spanish / Both (taking turns), among installed modules.
- Three cards; due ones first, else learned-but-unsure ones. Mostly say-it-aloud.
- ✕ closes; "Not now" pauses quizzes for 30 minutes; "Open the book" opens the full book.
- Sound: a quiet page-turn with its own volume slider, off by default.
- Answers count for the deck and XP as in the book.

**Ready for the next set** (per language): ready when at least 75% of the deck's cards have been
right four or more times in a row (box 4+) **and** at most three contracts are left. Home shows
the meter and, once ready, "Ready for the next set: ask Claude for the next lessons".

### 3. The Spanish module (from zero)

Same method as Arabic speaking contracts: situations taught as whole phrases; say-it-aloud,
shadowing, role-play, interleaving. Mexican usage (Mexico City), the `es-MX` voice (Windows
"Sabina") preferred. Rose's lines use feminine forms (*estoy cansada, encantada, lista, nueva*);
lines to her use the forms for a woman (*¿estás lista?*); where a man would say it differently the
card notes it in small print, because guildmates use both.

About 14 contracts, roughly: sounds and spelling (Spanish is read as written; a short one),
hello and how are you, who you are, rescue phrases, please/thanks/sorry, numbers, at the café
and food, wants/likes/has, questions, directions, time, verbs now and future, the past,
feelings, plus a **guild chat** track: Mexican everyday words (*órale, ¿qué onda?, ahorita,
chido, sale*) and chat shorthand (*xq, ntp, tqm, k*), and play phrases (*¡vamos!, espérame, ya
casi, ¿me ayudas?*). Phrases are checked against published Mexican Spanish course material and
exported for a native speaker to check, as with Arabic.

### 4. Pictures

- **Scene pictures** (about 15 per language: a café counter, a street corner, guild chat in an
  inn...) on phrase cards, with the task in English: "You're at the counter. Ask for a coffee,
  politely."
- **Word pictures** on single-word cards (coffee, water, left, tired, numbers).
- Style: 1950s retro American cartoon, limited palette, no text in the image.
- Made by Claude with Canva's image tool (Rose has connected it), each prompt kept in the module's
  `tools/pictures.py` so the set stays consistent; processed into power-of-two textures by a
  script. A missing picture shows nothing; the card still works.
- How many Rose's Canva account allows isn't known yet (the allowance may be monthly or a fixed
  number). This build makes a first batch: the scene pictures for the first three speaking
  contracts of each language, then stops and reports what's left; the rest follow later from the
  same prompts (Claude's call).
- The finished textures are part of each module repo and its release (they're made for Rose, not
  game files).

### 5. Look

Parchment cards (Sirr's current palette and fonts), as in the first mockups: the full book
(layout A) and the small card for pop quizzes. Polished, not replaced: consistent spacing,
everything aligned, pictures framed on the cards.

**Text fits, always**: the preview tool draws every page, card and pop quiz in both languages at
three window sizes (smallest, default, 4K) and the tests fail if any text's measured extent goes
outside its box or overlaps another text. Long strings wrap or shrink to a set minimum size;
nothing is clipped silently.

### 6. Desktop companion

`desktop/` folder in the core repo (export-ignored). `Sirr Desktop.bat` (plain CMD) starts
`sirr_desktop.py`, which:

1. Finds the WoW: Forever folder (asks once, remembers it in a settings file next to itself) and
   the account's `SavedVariables\Sirr.lua`.
2. Reads progress (a small Lua-table reader, no running of Lua).
3. Serves a local page on `127.0.0.1` only, with a random key in the URL, and opens it in
   **Firefox**. The page is the same course (generated from the same course files as the
   addons), with speech through the browser's voices. Rose chose **speaking plus reading**:
   Home, Quick round, the speaking contracts (phrases, say-it-aloud, shadowing, role-play), the
   review deck and speaking drill, the Arabic reading contracts with their letter exercises, and
   the Letters tab, for every installed language. Not on the desktop: Trace, Dictionary, pop
   quizzes, and settings beyond voice volume, speed and language. The practice engine is written
   once more in JavaScript for the page; the exercise rules (kinds, intervals, grading) are shared
   as data so the two engines can't drift, and tests run the same cases against both.
4. Writes progress back **only when the game isn't running** (checks for the game's process);
   while it runs, the page says "Close the game to save to it" and keeps progress in its own file.
5. Before writing, makes a dated backup of `Sirr.lua` (keeps the last 10).
6. Merges card by card: the newest answer wins (each card keeps a "last answered" time); XP,
   streak and done contracts take the larger/union. Never deletes.
7. If the saved file can't be read (corrupt, unknown version), it doesn't write; it shows why.

Nothing downloads or runs other code; it only checks that Python is installed and says how to
install it if not.

### 7. Failure checks (summary)

- Module registration validated; a bad module is skipped with a plain message.
- Protected event and button handlers; errors reported once, never a cascade.
- Saved-progress migration and loading check types and fill defaults; unknown data is kept,
  not deleted.
- Speech: no voice → silent, listening exercises skipped.
- Pictures: missing texture → card without picture.
- Desktop: no write while the game runs; backup first; refuse to write on a parse error.
- Tests: data checks, every page and exercise in every language, the pop-quiz rules (each
  "never" case), migration, merge, and text fit.

## Left to the builder

- Exact file layout inside each addon and the module registration internals.
- How the desktop page is generated from the course data (one exporter shared with the addon
  data builder is expected).
- Exact contract list and wording for Spanish within section 3's outline.
- Picture prompts and which words get pictures first.
