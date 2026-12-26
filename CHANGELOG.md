# Spoken: Playlist

## 1.1.1

- **Fixed: some lines did not play when clicked.** Spoken 3.16 rebuilt its voice packs: zone lore
  and books are now stored as sentence pieces, and some quest givers got a voice of their own.
  Lines kept before that pointed at files that no longer exist. Each line now finds its recording
  in the packs you have installed when you play it, and remembers where it found it.
- A line whose recording is no longer installed at all now says so in chat.

## 1.1.0

- **Zone playlists**, an option (off by default; turn on "Folders by zone" in the settings). Each
  line goes under the zone you heard it in, and each zone is a playlist of its own, so you can
  replay a zone's lines from anywhere. Zone lore from Spoken Places goes under the zone it is about.
- The list shows your zones, each with its icon (the same one Spoken's Compendium uses). Click a
  zone to open its playlist; a bar on top says which one you are in, with a back arrow to the
  zones. A zone's play button (or Shift-click) plays it; right-click removes its lines, after asking.
- The player says which playlist is playing, and the zone playing is marked in the list.
- When a new line is added, the list switches to its zone's playlist, with a "Back to ..." button
  to the zone you had open. ("Scroll to new lines" is now "Follow new lines".)
- Moving a line up, down or by dragging keeps it within its zone.
- **Every line is kept by default** ("No limit"). The old default of 100 lines would have deleted
  your oldest zones' lines. If you never changed it, you are moved to No limit; a limit you chose
  is kept.
- Lines kept before this version are given zones too, the first time you log in: zone lore by its
  map, lines an NPC spoke by where that NPC is (if you have Questie), quest lines by the quest's
  zone, and anything else by the line heard nearest in time. Every line ends up in a zone.
- **Tooltips are optional, and off by default.** Turn on "Tooltips on lines" in the settings to
  see a short one (title, zone, length, when you heard it) on hovering a line or zone, and
  "Full text on hover" for the whole line.

## 1.0.0

First release.

- Every line Spoken reads aloud is kept in a playlist: quest dialogue, gossip, zone lore, books.
- Replay any line, or play the list from a line onward. Replays go through Spoken's own queue,
  so they keep its subtitles, portrait and music ducking.
- Reorder by dragging, remove lines, and choose how many to keep (10–1000, or no limit).
- Open it from `/spl`, a minimap button, a key of your choice, or a Playlist button on Spoken's
  own player.
- Four looks: Spoken (parchment and bronze, like Spoken's own window), Blizzard, Slate and Violet,
  with adjustable background opacity.
- Settings are a Playlist tab on Spoken's page in the game's options.
