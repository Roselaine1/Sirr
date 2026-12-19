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

- **Core and languages**: this repository is the core: progress, the deck, practice, the book and every generic page. It knows no language. A language is its own addon and repository (**Sirr: Arabic** is `Roselaine1/Sirr_Arabic`, cloned into `AddOns\Sirr_Arabic`, `## Dependencies: Sirr`). It registers with `Sirr.RegisterLanguage(def)` and adds its own behaviour through hooks (`kinds`, `feedback`, `onAnswer`, `sections`, `key`, `glyph`, `spell`, `tabs`, `text`, `voice`, `font`), reaching the core only through the global `Sirr` (`Sirr.UI`, `Sirr.Book`, `Sirr.Speech`, `Sirr.Practice`, `Sirr.P` ...). Both lists are at the top of `Registry.lua`: keep them current when the surface changes, since modules in other repositories rely on it. A module kind can't reuse a core kind's name, and a tab can't reuse a core page's.
- Progress is kept per language (`SirrDB.lang[id]`); today's old single-language save moves under Arabic once.
- **Fonts**: Sirr's own text uses `Fonts/SirrText.ttf` (`ns.TextFont()`, built by `tools/build_text_font.py` from the core's own copy of `tools/Amiri-Regular.ttf`; its `LATIN` set matches Sirr: Arabic's `build_data.py`). Any text that may hold words of the language (items, and lesson titles, subtitles and notes) uses `ns.TargetFont()` (`U.TText`, `U.Target`). If a module's font file won't load, `U.Target` falls back to the text font.
- **Arabic text** is the Arabic module's business: it bakes every word into its own font (see its CLAUDE.md). Raw Arabic in Lua shows boxes.
- **Speech**: `C_VoiceChat.GetTtsVoices()` / `C_VoiceChat.SpeakText(voiceID, text, rate, volume, overlap)` (exist in Forever, see Blizzard's VoiceChatDocumentation). The language's `voice` hints pick a Windows voice; without one, listening questions are skipped.
- Course design follows the research (whole phrases, spoken recall, shadowing, spaced and interleaved review): keep new exercises in that spirit. Rose studies about 20 minutes a day.
- Tests: `python3 tests/run.py` (needs `pip install lupa`); every line must be `ok`. It loads the core with two made-up languages (`tests/fake_lang.lua`: Fake A and Fake B) against the fake game (`tests/mocks.lua`, which modules' tests load too: its `SetFont` refuses a font file that isn't on disk, through `MOCK.addonDirs`). `luacheck .`: 0 warnings. `python3 tools/preview.py` draws the core's pages with the fake language to `/tmp/sirr_preview`; Sirr: Arabic's own `tools/preview.py` draws them with Arabic.
- **Pop quizzes** (`PopQuiz.lua`, frame `SirrPopQuiz`): one 5-second `C_Timer` ticker; `ns.Quiz.Blocked()` says why not now. Cards come from `ns.PickCards` (shared with Home's quick round), asked through `ns.WithLang` so a quiz in one language never switches the book's. The page-turn sounds `Sounds/pageturn_1-3.ogg` are made by `tools/make_pageturn.py` (three loudness levels, so no game volume is changed).
- The font's line height is tall; regions on a parent draw *under* child frames, so text goes on the frame that owns the background, not under a child card.
