# Notes for Claude (from Rose)

These apply to every chat that works on this repository.

- **Rose updates her addons with GitHub Desktop** (Fetch origin, then Pull origin, then a game restart or `/reload`). There is no automatic updater, and she doesn't want one.
- **Never add anything that runs on its own or runs downloaded code**: no scheduled tasks, no background updaters, no hidden PowerShell, no `-ExecutionPolicy Bypass` installers. Windows Defender flagged one as a Trojan in 2026.
- **The repository IS the addon folder**, cloned straight into `_forever_\Interface\AddOns\Sirr`. Dev files (`tests/`, `tools/`, docs) are `export-ignore`d.
- **Other chats push here too.** Fetch before you push, rebase your commits on top, never force-push. The release workflow may add "Version x.y.z [skip ci]" commits.
- **No slash commands for Rose**: everything is reachable by buttons (minimap button, the book's tabs). `/sirr` exists but is never the only way.
- She plays on a 4K TV: the book fits the screen and has a Window size slider. Every sound has a volume control (the voice: volume, speed, mute).
- Author: **Rose Laine**. She's a woman: Arabic addressed to her uses feminine forms (anti, -ki, ṭāliba).

## How it works

- **Arabic text**: WoW can't shape Arabic, so `tools/build_data.py` typesets every Arabic word with HarfBuzz + Amiri and bakes it into `Fonts/SirrNaskh.ttf` as one glyph at a Private Use Area code point (`tools/bake.py`). `Data.lua` (generated: never edit by hand) holds each text twice: the real spelling (`a`, for speech/search) and the shown form (`s`, words right to left). **Any new Arabic text must go through the builder**; raw Arabic in Lua strings shows as boxes. The tests check every shown text is baked.
- **Core and languages**: the core (`Core.lua` ... `Minimap.lua`) knows no Arabic. A language registers with `Sirr.RegisterLanguage(def)` and adds its own behaviour through hooks (`kinds`, `feedback`, `onAnswer`, `sections`, `key`, `glyph`, `spell`, `tabs`, `text`, `voice`, `font`; listed at the top of `Registry.lua`), reaching the core only through the global `Sirr`. Arabic (`Data.lua`, `Letters.lua`, `Trace.lua`, `Arabic.lua`) still sits in this folder until it moves to `Sirr_Arabic`. `python3 tests/run.py --langs xx` runs the core without the Arabic files.
- **Fonts**: Sirr's own text uses `Fonts/SirrText.ttf` (`ns.TextFont()`, built by `tools/build_text_font.py`); any text that may hold words of the language (items, and lesson titles, subtitles and notes, which carry baked words) uses `ns.TargetFont()` (`U.TText`, `U.Target`). A test checks every baked text on every page is drawn in Arabic's font.
- **Speech**: `C_VoiceChat.GetTtsVoices()` / `C_VoiceChat.SpeakText(voiceID, text, rate, volume, overlap)` (exist in Forever, see Blizzard's VoiceChatDocumentation). An Arabic Windows voice is needed; without one, listening questions are skipped.
- Course content: `tools/course.py`. Rose chose **both, side by side**: speaking contracts teach Egyptian Arabic (unit 1, `SPEAK`, phrases with their formal written twin), reading contracts teach the script and standard Arabic (units 2-3, `READ`, from her web course); `_ORDER` alternates them. She studies about 20 minutes a day. The course design follows the research (whole phrases, spoken recall, shadowing, spaced and interleaved review): keep new exercises in that spirit. Then `python3 tools/build_data.py`.
- The Egyptian phrases haven't been checked by a native speaker yet; `tools/export_phrases.py` makes the list for that. Egyptian ق words carry a voice spelling with ء (`v`), since Windows' Arabic voices read the formal way.
- Tests: `python3 tests/run.py` (needs `pip install lupa`); every line must be `ok`. `python3 tools/preview.py` draws every page to `/tmp/sirr_preview` to check layouts (Amiri's lines are 1.76x the font size: give big Arabic text room).
- The font's line height is tall; regions on a parent draw *under* child frames, so text goes on the frame that owns the background, not under a child card.
