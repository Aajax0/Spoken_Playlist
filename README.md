# Spoken: Playlist

An add-on for **Spoken** on WoW: Forever (it also runs on Classic Era and TBC Anniversary).
Every line Spoken reads aloud (quest dialogue, gossip, zone lore, books) is added to a
playlist, one by one, so you can hear any of them again.

## Install

Copy the `Spoken_Playlist` folder into `World of Warcraft/_forever_/Interface/AddOns/`
(next to the `Spoken` folder), then restart the game. Spoken must be installed and enabled.

## Development

Clone the repo anywhere, then link it into the game:

```powershell
.\tools\dev-install.cmd
```

(The `.cmd` runs `dev-install.ps1` for you. Windows blocks `.ps1` files by default, so calling
the script directly only works if your PowerShell execution policy allows it.)

This creates a junction `Interface/AddOns/Spoken_Playlist` that points at the repo, so the
game reads the files you edit. Use `/reload` after a Lua change, and restart the client
after adding files or changing the TOC.

- Tests run outside the game on Lua 5.1 with stubbed game frames: `pip install lupa`, then
  `python tests/test_core.py` and `python tests/test_ui.py`.
- `-Copy` copies the add-on files instead of linking (use it if a game update removes the link).
- `-Remove` takes the add-on out of the game again.
- `-Flavor _classic_era_` picks another game version; `-WowPath` sets the install folder if
  it isn't found automatically.

## Use

Open the window any of these ways:

- **/spl** in chat.
- The **Playlist minimap button** (left-click shows or hides the window, right-click opens settings).
- The **Playlist button on Spoken's player**: in the row of buttons under the subtitles (move the
  pointer over the subtitle to see them), or beside the line in Spoken's windows.
- **Playlist** in the menu of Spoken's own minimap button.
- A **key** of your choice: set it under **Keys** on the Playlist settings tab (click the field,
  press the key; right-click clears it), or in the game's Key Bindings under Spoken: Playlist.
  Pause/resume and "replay the last line" can have keys too.

| Action | How |
|---|---|
| Play one line | Click its ▶ button, or double-click the row |
| Play from a line to the end | Select it and press the list-play button at the top, or Shift-click the row |
| Pause / resume | The pause button at the top, or the ▶ on the line that is playing |
| Stop | The stop button at the top |
| Reorder | Drag a row, or use the ˄ ˅ buttons that show when you hover over it |
| Remove | The ✕ on hover, or right-click the row |
| Read the whole line | Hover over the row, with **Tooltips on lines** and **Full text on hover** on |
| Clear everything | **Clear** at the bottom |

### Zone playlists

Turn on **Folders by zone** in the settings (it is off by default) and each zone becomes a
playlist of its own: every line goes under the zone you heard it in, so you can replay a zone's
lines while you are somewhere else. Zone lore from Spoken Places goes under the zone it describes.

The list then shows your zones, each with its icon. A bar above the list always says where you
are: **Zones**, or the zone you opened, with a back arrow to the zones.

| Action | How |
|---|---|
| Open a zone's playlist | Click the zone |
| Back to the zones | The back arrow in the bar |
| Play a whole zone | The zone's play button, Shift-click it, or the play-all button inside it |
| Play every zone | The play-all button on the zone list |
| Remove a zone's lines | Right-click the zone (it asks first) |

The player names the playlist that is playing, and the zone playing is marked in the list. When
a new line is added, the list switches to its zone (with **Follow new lines** on); if that took
you away from another zone, a **Back to ...** button in the bar takes you back. Moving a line
keeps it inside its zone.

Lines kept before version 1.1.0 didn't note a zone, so the playlist works one out when you log
in, from the most certain source it has:

1. Zone lore from Spoken Places names its map.
2. A line an NPC spoke goes where that NPC is, if you have Questie (it reads QuestieDB).
3. A quest line goes under the quest's zone, from Spoken Quests.
4. Anything else takes the zone of the line heard nearest in time.

With **Tooltips on lines** and **Full text on hover** on, a line's tooltip says which of these placed it.

Replays go through Spoken's own queue, so they keep Spoken's subtitles, portrait and music
ducking, and they never talk over a line Spoken is reading. A replayed line is not added to
the list a second time.

**About pause:** the game cannot pause a sound partway through, so pausing stops the line and
resuming starts it again from the beginning. (If the voice pack stores the line as sentences,
it resumes from the current sentence.) Spoken has the same limitation.

## Settings

The settings are a **Playlist** tab on Spoken's own page: Game Menu → Options → AddOns → Spoken →
Playlist. The gear icon on the playlist window, right-clicking the minimap button and
`/spl options` all open it. (With a version of Spoken that cannot take the tab, the gear opens the
same settings inside the playlist window instead.)

- **Look:** how the window is drawn. **Spoken** (the default: parchment in a bronze border, like
  Spoken's own small window), **Blizzard** (the default UI's gold and dialog border), **Slate**
  (neutral grey, to sit beside ElvUI or EllesmereUI) or **Violet** (dark and flat, in the purple
  of Spoken's name). It changes at once.
- **Background opacity:** 20–100%. Lower lets the game show through the window; the text and
  buttons stay solid.
- **Lines to keep:** **No limit** by default, or 10–1000. With a limit, the oldest lines are removed
  first once the list is full, whichever zone they are in.
- **Add new lines at the top:** off by default, so new lines go to the bottom like a playlist.
- **Keep one copy of a repeated line:** hearing a line again moves it to the newest place instead of adding a duplicate.
- **Follow new lines:** show each new line as it is added; with folders on, switch to its zone.
- **Folders by zone:** off by default; on makes each zone a playlist of its own.
- **Tooltips on lines:** off by default. On, hovering a line or folder shows a short tooltip: title, zone, length.
- **Full text on hover:** with tooltips on, the tooltip shows the line's whole text too.
- **Minimap button:** show or hide the Playlist minimap button (also `/spl minimap`).
- **Button on Spoken's player:** show or hide the Playlist button on Spoken's subtitles and windows.
- **Keep lines from:** choose which parts of Spoken (Quests, Gossip, Places, Books, Bosses…) are recorded.

The playlist is saved for your whole account in `WTF/Account/<name>/SavedVariables/SpokenPlaylistDB.lua`.

## Commands

`/spl` show or hide · `/spl play` · `/spl last` · `/spl pause` · `/spl stop` · `/spl clear` · `/spl options` · `/spl minimap` · `/spl reset` (moves the window back to its default position and size)

## License

[MIT](LICENSE)
