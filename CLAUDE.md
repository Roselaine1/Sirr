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
- **Speech**: `C_VoiceChat.GetTtsVoices()` / `C_VoiceChat.SpeakText(voiceID, text, rate, volume, overlap)` (exist in Forever, see Blizzard's VoiceChatDocumentation). An Arabic Windows voice is needed; without one, listening questions are skipped.
- Course content: `tools/course.py` (from Rose's web course "Arabic letters quest"). Then `python3 tools/build_data.py`.
- Tests: `python3 tests/run.py` (needs `pip install lupa`); every line must be `ok`. `python3 tools/preview.py` draws every page to `/tmp/sirr_preview` to check layouts (Amiri's lines are 1.76x the font size: give big Arabic text room).
- The font's line height is tall; regions on a parent draw *under* child frames, so text goes on the frame that owns the background, not under a child card.
