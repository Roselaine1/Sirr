# Sirr Pictures Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Scene pictures (one per situation contract, with an English task on phrase cards) and word pictures (single words) in the 1950s retro American cartoon style, for Sirr: Arabic and Sirr: Spanish.

**Architecture:** The core learns three optional data fields (`def.pictures`, `lesson.scene`, `item.pic`, plus `item.task`), validates them, and draws a framed picture on the cards where a picture can't give the answer away. Each module keeps its picture prompts, word list and tasks in `tools/pictures.py`; its `build_data.py` merges them into `Data.lua`, listing only pictures whose texture file exists. Pictures are made with Canva (generate → place on a page → export 1024 px PNG → download), then turned into power-of-two TGA textures by a core script.

**Tech Stack:** Lua 5.1 (WoW: Forever, Interface 16001), Python 3 + Pillow (tools), lupa tests, Canva MCP tools (generation task only).

**Spec:** /home/claude/Sirr/docs/superpowers/specs/2026-12-18-sirr-core-and-language-modules-design.md (section 4 Pictures; also 1, 5, 7)

## Global Constraints

- Style: "1950s retro American cartoon, limited palette, no text in the image."
- Scene pictures set the situation and the card gives the task in English ("You're at the counter. Ask for a coffee, politely."); single words get their own picture.
- "A missing picture shows nothing; the card still works."
- Prompts live in each module's `tools/pictures.py` "so the set stays consistent"; textures are "processed into power-of-two textures by a script".
- "The finished textures are part of each module repo and its release (they're made for Rose, not game files)."
- Text fits, always: `check_layout.py` passes at all 9 sizes in every repo; nothing clipped.
- Parchment look kept; "pictures framed on the cards".
- Everything Rose says in the target language is a woman's form; the woman in every scene is the same learner (see Task 3's HEROINE).
- No slash-command-only features; nothing runs on its own; author Rose Laine; never push without the controller.
- Commit trailers: `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>` and `Claude-Session: https://claude.ai/code/session_01T5NatEFtCXdddbkqGqH6pZ`.

## Decisions made here (controller)

- Pictures show only on kinds where the English meaning is already the question: `say`, `rev`, `buildW` (book and pop quiz). Never on `mean`, `listen`, `reply`, `twin`, `shadow` or module kinds: there the picture would give the answer away.
- On a `say` card an item with a `task` asks with the task instead of the plain meaning; Check still reveals the phrase and its meaning. `rev` and `buildW` keep the meaning and add the picture.
- Which picture: `item.pic` if set, else the lesson's `scene` for phrase items (`k == "P"`), else none.
- Texture paths: `Interface\AddOns\<Module>\Pictures\<key>` (no extension). Scenes 512×512, words 256×256, 24-bit uncompressed TGA. Source PNGs go in `art-src/` (gitignored, not committed: the prompts regenerate them); textures in `Pictures/` are committed and released.
- All scenes and words are made in this build (Rose: her Canva allowance is very large), not only a first batch.

## Review Focus

1. A picture listed but its file absent (a partial clone, a typo) → WoW would draw a blank or green square: `build_data.py` lists only files that exist, and a test fails if any `pictures` entry has no file (Tasks 3, 4).
2. Long tasks, one-per-row `rev` options and a picture on the same card, at 720p/4K and Window size 160% → the card grows and scales to the page, never spills (Task 2 layout stress case).
3. A picture on a kind that gives the answer away → test that `mean`, `listen`, `reply`, `twin`, `shadow` never get `ex.pic` (Task 1).
4. Both modules loaded, book switched and pop quiz on "Both" → each card's picture comes from its own module's folder (Task 3's `--with-arabic` test).
5. A module with no `pictures` at all, an old save, and items with a `task` but no picture → everything works as before; a task alone still changes the `say` card (Task 1).

---

### Task 1: Core picture data and exercise wiring

**Files:**
- Modify: `Registry.lua`, `Practice.lua`, `Core.lua` (only if `ns.Picture` lives there)
- Test: `tests/tests.lua`, `tests/fake_lang.lua`

**Interfaces:**
- Produces:
  - `def.pictures`: optional table, key (text) → texture path (text).
  - `lesson.scene`: optional key into `def.pictures`. `item.pic`: optional key into `def.pictures`. `item.task`: optional text.
  - `ns.Picture(it) -> path or nil` (uses the current language: `it.pic`, else lesson scene for `it.k == "P"`).
  - `ex.pic` (path or nil) set by `P.Make` only for kinds `say`, `rev`, `buildW`; `P.PIC_KINDS = { say = true, rev = true, buildW = true }`.

- [ ] **Step 1: Write failing tests** in `tests/tests.lua`, using Fake A with `pictures = { cafe = "Interface\\AddOns\\Sirr\\tests\\pic_scene", cup = "Interface\\AddOns\\Sirr\\tests\\pic_word" }`, one lesson with `scene = "cafe"`, one phrase item with `task = "You're at the counter. Ask for a coffee, politely."`, one word item with `pic = "cup"`:
  - `pictures_validated`: registration fails with a reason containing `"picture"` for: `pictures` not a table; a value not text; `lesson.scene` naming a missing key; `item.pic` naming a missing key; `item.task` not text.
  - `picture_lookup`: `ns.Picture(phrase) == pictures.cafe`; `ns.Picture(word) == pictures.cup`; an item in a lesson without scene and without pic → nil.
  - `picture_kinds`: for each of `say`, `rev`, `buildW` (where the item fits it) `P.Make(it, kind).pic` equals `ns.Picture(it)`; for each of `mean`, `listen`, `reply`, `twin`, `shadow` `.pic == nil`.
  - `task_on_say`: `P.Make(phrase, "say").ask` contains the task text and `.english == nil`; for an item without task, `say` is unchanged (ask as before, `.english == it.m`).
  - `no_pictures_module`: Fake B (no `pictures`) registers and plays every kind as before.
- [ ] **Step 2: Run** `python3 tests/run.py` — Expected: the new tests FAIL, all others ok.
- [ ] **Step 3: Implement** validation in `Registry.lua` (inside the existing lesson/item loop; plain reasons like `"lesson m2: scene \"cafe\" isn't in pictures"`), `ns.Picture`, `P.PIC_KINDS`, `ex.pic` in `P.Make`, and the task branch in `KINDS.say` (ask = task followed by " Say it out loud, then check.").
- [ ] **Step 4: Run** `python3 tests/run.py` (every line ok) and `luacheck .` (0 warnings).
- [ ] **Step 5: Commit** "Pictures and tasks in the data".

### Task 2: Drawing pictures on cards, and the layout check

**Files:**
- Modify: `Practice.lua`, `PopQuiz.lua`, `UI.lua` (a `U.Picture(parent, size)` helper if useful), `tests/mocks.lua`, `tools/render.py`, `tools/check_layout.py`, `tools/preview.py`
- Create: `tools/make_textures.py`, `tests/pic_scene.tga` (512×512), `tests/pic_word.tga` (256×256)
- Test: `tests/tests.lua`

**Interfaces:**
- Consumes: `ex.pic` (Task 1).
- Produces: `python3 tools/make_textures.py SRC_DIR OUT_DIR --scenes KEY,KEY,... ` → for every `SRC_DIR/<key>.png`: centre-crop to square, Lanczos resize to 512 (keys listed in `--scenes`) or 256 (all others), save `OUT_DIR/<key>.tga` 24-bit uncompressed; prints one line per file; non-zero exit if a PNG can't be read. Modules call it with `$SIRR_CORE`.

- [ ] **Step 1: Write failing tests:**
  - `card_picture_shown`: rendering a `say` exercise with `ex.pic` shows the picture texture with that path, framed (an ink border), centred, above the ask's following rows, 180×180 in the book; rendering one without `ex.pic` hides it.
  - `popquiz_picture`: the pop-quiz card shows the picture at 96×96 when `ex.pic`, hidden otherwise; the card's height still follows its content.
  - `card_fits_with_picture`: with the picture, the longest task, and four one-per-row `rev` options, the book card's bottom stays within the page (`ROOM`) — it grows, then scales, as `Finish` already does.
  - In `check_layout.py`: pictures are measured as `picture` regions (overlap with text fails), and the stress pass adds a `say` card with a picture and a 3-line task, and a `rev` card with a picture and long one-per-row options.
- [ ] **Step 2: Run** `python3 tests/run.py` and `python3 tools/check_layout.py` — Expected: the new tests FAIL.
- [ ] **Step 3: Implement.** The picture is the first row `Flow` places after the ask; at the end of `Flow` (book) the card height becomes `max(UH, flowEnd + 80)` and scales down to `ROOM` if larger (same rule as `Finish`), and `HideAll` resets it. `render.py` draws a picture from its file when it exists (Pillow opens TGA) and a grey box otherwise. `make_textures.py` as in Interfaces. Make the two test TGAs with it from simple generated PNGs.
- [ ] **Step 4: Run** `python3 tests/run.py`, `luacheck .`, `python3 tools/check_layout.py` (exit 0 at 9 sizes), and `python3 tools/preview.py`; look at the say-with-picture and pop-quiz previews.
- [ ] **Step 5: Commit** "Pictures on the cards" (README: a line on pictures).

### Task 3: Spanish picture data

**Files:**
- Create: `/home/claude/Sirr_Spanish/tools/pictures.py`, `Pictures/.gitkeep`
- Modify: `tools/build_data.py`, `.gitignore` (`art-src/`), `.gitattributes` (Pictures shipped; `art-src` export-ignore), `tests/tests.lua`, `README.md`, `CLAUDE.md`

**Interfaces:**
- Consumes: the core fields (Task 1), `make_textures.py` (Task 2).
- Produces (`tools/pictures.py`, plain data, no Canva code):
  - `STYLE`: the shared style sentence: 1950s retro American cartoon illustration, mid-century magazine-ad look, bold clean ink outlines, flat colours with light halftone texture, limited palette of mustard yellow, teal, cream and tomato red, "No text, no letters, no signs with writing, no logos, no watermark."
  - `HEROINE`: the same learner in every scene: "a friendly woman in her thirties with short dark curled hair, a red short-sleeved blouse and a mustard-yellow skirt".
  - `SCENES = { lesson_id: "situation sentence" }` — every speaking/guild contract that is a situation (not the sounds contract m1): m2–m14, g1, g2. Guild scenes show the heroine at a computer or in a fantasy inn, never WoW's own art or logos.
  - `WORDS = { item_id: "subject sentence" }` — 20–30 single-word items that can be drawn plainly (objects, animals, food, simple feelings), drawn alone on a plain cream background.
  - `TASKS = { item_id: "English situation + what to say" }` — for every phrase item in a SCENES lesson: says the situation and the intent without quoting the English meaning word for word ("You bump into someone on the street. Say sorry." not "Say: excuse me").
  - `prompt(key) -> str` = STYLE + scene/word sentence (+ HEROINE in scenes).
  - `build_data.py` writes `pictures` (only for `Pictures/<key>.tga` files that exist), `scene` on lessons and `pic` on items accordingly, and `task` on items always.
  - `python3 tools/pictures.py --missing` prints JSON `[{"key", "kind": "scene"|"word", "prompt"}]` for keys without a texture.

- [ ] **Step 1: Write failing tests** (`tests/tests.lua`, reading the generated data):
  - every `SCENES` key is a lesson id, every `WORDS`/`TASKS` key an item id (checked in Python at build time: `build_data.py` exits non-zero with the bad key);
  - every phrase item in a SCENES lesson has a `task`; no task contains the item's English meaning (lower-cased, without the " · …" explanation) as a whole phrase when the meaning is 3+ words;
  - every `pictures` entry's file exists under `Pictures/` with a power-of-two size (scene 512, word 256) — checked in `tests/run.py` with Pillow;
  - `--with-arabic`: a Spanish card's `ex.pic` starts `Interface\AddOns\Sirr_Spanish\Pictures\` (once Task 5 has made textures; with none, the test checks `ns.Picture` is nil and passes).
- [ ] **Step 2: Run** `python3 tests/run.py` — Expected: FAIL.
- [ ] **Step 3: Write** `tools/pictures.py` content and the `build_data.py` merge; regenerate `Data.lua`.
- [ ] **Step 4: Run** `python3 tests/run.py`, `--with-arabic`, `luacheck .`, `python3 tools/check_layout.py` (9 sizes; tasks are now on say cards).
- [ ] **Step 5: Commit** "Picture prompts and tasks".

### Task 4: Arabic picture data

Same as Task 3 in `/home/claude/Sirr_Arabic`, with these differences:
- `SCENES`: every Egyptian speaking contract that is a situation (e2–e14, and e1 only if it is one; reading/script contracts get none). Settings are Cairo everyday life (a coffee house, a market, a taxi, a home) drawn in the same 1950s American cartoon style, with modest everyday clothes; no Arabic writing in the picture either.
- `WORDS`: 20–30 picturable single words from the course.
- `TASKS`: for every phrase item in a SCENES lesson; the Arabic course's woman's-forms rule is unchanged.
- Tests as Task 3 (paths start `Interface\AddOns\Sirr_Arabic\Pictures\`), plus the old-save test still passes.
- Commit "Picture prompts and tasks".

### Task 5: Make the pictures (needs the Canva tools)

**Files:** `Pictures/*.tga` in both modules; regenerated `Data.lua`; no code changes expected.

- [ ] **Step 1:** In each module run `python3 tools/pictures.py --missing`.
- [ ] **Step 2:** For each entry: Canva `generate-image` (prompt from the list; `SQUARE_1_1`) → poll `get-generate-image-job` → `create-design` with the media id as reference, brief "A single square page that shows only the supplied image, filling the whole page edge to edge. No text, no titles, no shapes, no other elements.", format "Instagram Post (Square)" → poll → `export-design` PNG 1024×1024 → `curl` to `art-src/<key>.png`.
- [ ] **Step 3:** Look at each PNG (a 256 px copy is enough). Regenerate (at most twice) any with text or letters, a logo, extra people in a word picture, a heroine who doesn't match HEROINE, or anything that reads as a man's Rose. Record keys still bad after two retries; they ship without a picture.
- [ ] **Step 4:** `python3 $SIRR_CORE/tools/make_textures.py art-src Pictures --scenes <scene keys>`; `python3 tools/build_data.py`.
- [ ] **Step 5:** All tests (`--with-arabic` too), luacheck, `check_layout.py` at 9 sizes in both modules and the core; write a contact sheet `/tmp/sirr_pictures_<module>.png` (every picture, its key underneath) for Rose.
- [ ] **Step 6:** Commit "Pictures" in each module, listing any keys left without a picture in the message.
