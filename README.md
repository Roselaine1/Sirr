# Sirr

Learn a language inside **World of Warcraft: Forever**. *Sirr* means "secret": a new language is a
secret you crack one contract at a time.

Sirr is the core: the book, the contracts, practice, the review deck, the dictionary and the
settings. The languages are separate addons that plug into it:

- **Sirr: Arabic** ([Sirr_Arabic](https://github.com/Roselaine1/Sirr_Arabic)): Egyptian Arabic to
  speak and the script and standard Arabic to read, the 28 letters and a tracing pad.
- **Sirr: Spanish** ([Sirr_Spanish](https://github.com/Roselaine1/Sirr_Spanish)): Mexican Spanish
  from zero, spoken and read, with a guild-chat track (slang and shorthand) for talking to a
  Mexican guild.

With more than one installed, the header's language switch changes language; each keeps its own
progress, and pop quizzes can ask in one or take turns ("Both").

Install Sirr and at least one language. With no language installed, the book says so.

## What it does

- **Contracts**, short lessons from a character of each language (in Arabic, Zahra, a fence who
  trades in secrets). Speaking comes first, so you talk from day one.
- **Built on how languages are learned fastest.** Whole phrases you can use straight away. Most
  practice is recall, not recognition: you see the English, **say it out loud**, then check and
  grade yourself. You **shadow** the voice, **role-play** conversations by picking your replies,
  and older phrases are mixed into every new test.
- **Home** is where the book opens: a **quick round** (8 cards, about 2 minutes: your due reviews
  first, then the next contract's new phrases, then the cards you know least) and a **speaking drill**, a note that says when you're
  ready for the next set of lessons, and your next and latest contracts. A **language switch** in
  the header changes language. Each answer counts as you give it, a contract test closed halfway
  carries on where it stopped, and the book gets out of the way when combat starts.
- **Pop quizzes.** When you're plainly idle (on a flight path, or standing still in town for a
  minute) a small card asks three cards from your deck, mostly say-it-aloud. Never in combat, in a
  dungeon, while casting, with an invite up, with the book open, in a cinematic or while Tides
  Aloft or Stars Aloft is on screen. Settings: Off / Sometimes (every 20 minutes at most) / Often
  (10), which language, and a page-turn sound (off unless you pick Soft, Medium or Loud). "Not now"
  pauses them for 30 minutes; drag the card wherever you like.
- **The voice.** The game reads the language aloud with its own text-to-speech, through a Windows
  voice for that language. Volume, speed, mute and the voice (picked for each language) are in Settings. Without a voice the
  course still works; listening questions just don't come up.
- **Review deck.** Cards you get right come back later and later (1, 1, 2, 4, 8, 16, 32 days);
  cards you miss come back the next day.
- **Dictionary.** Every word in the course; search by meaning or by how it's read.
- XP, levels and a daily streak, kept separately for each language.

Everything is on the **minimap button** (click: the book; right-click: settings; drag it around
the minimap) or the game's AddOns menu by the minimap. The book fits any screen, a 4K TV
included, and **Window size** in Settings makes it bigger or smaller.

## Install and update (GitHub Desktop)

1. In GitHub Desktop, clone this repository straight into
   `World of Warcraft\_forever_\Interface\AddOns\Sirr` (the repository *is* the addon folder).
2. Clone each language the same way, next to it: `AddOns\Sirr_Arabic`, `AddOns\Sirr_Spanish`.
3. Restart the game. New files need a full restart, not just `/reload`.

Your old progress moves over by itself the first time you log in: it appears under Arabic and
nothing is lost. Everything is reachable with buttons: the minimap button, the book's tabs and
Settings.

To update: **Fetch origin**, then **Pull origin** (in each repository), then restart the game (or
`/reload` if only `.lua` files changed).

## For developers

`python3 tests/run.py` (needs `pip install lupa`) tests the core with a made-up language.
`python3 tools/preview.py` draws its pages as pictures in `/tmp/sirr_preview`.
`python3 tools/check_layout.py` checks that no text spills, overlaps or is cut short, at nine
window sizes. `luacheck .` must show 0 warnings. Pictures: a language can show a framed scene or
word picture on its say, rev and build cards (never where the picture would give the answer away);
`python3 tools/make_textures.py SRC OUT --scenes key,...` turns its PNGs into the 512x512 (scene)
and 256x256 (word) TGA textures it ships. A language
registers with `Sirr.RegisterLanguage(def)`; what a definition holds and what the core offers
modules are listed at the top of `Registry.lua`.

## Credits

- Sirr's text font is made from **Amiri** (Copyright 2010-2022 The Amiri Project Authors), under
  the SIL Open Font License 1.1, renamed "Sirr Text": see `Fonts/OFL.txt`.
- Written for Rose with Claude.

Author: Rose Laine. Licence: GPL-3.0 (the font: OFL 1.1).
