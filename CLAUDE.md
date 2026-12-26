# Spoken: Playlist — agent intro

## What this is

A World of Warcraft add-on, **Spoken: Playlist** (folder `Spoken_Playlist`), that extends the
**Spoken** add-on. Spoken plays pre-recorded AI voice-over for quest dialogue, NPC gossip, zone
lore and books. Spoken: Playlist keeps every line Spoken plays in a list the player can replay,
reorder, trim and remove from.

- **Target game:** WoW: Forever, Interface `16001`. Classic Era `11509` and TBC Anniversary `20506`
  are also listed in the TOC because Spoken supports them, but Forever is the one that matters.
- **Owner:** Aajax (the user), who plays WoW: Forever with Spoken installed.
- **Status:** v1.1.1 written (lines from before Spoken 3.16's pack rebuild play again), not released. v1.1.0 is on CurseForge (zone playlists, No limit by default, optional tooltips); the user tested it in game before release. v1.0.0 was the first public version (see Releasing; in development these were: 1.3.1 made the Spoken-matching look the default, 1.3.2 the gold logo, 1.4.0 background opacity and a more distinct player strip; the user has seen the Spoken look and the logo in game and likes them). 1.1.0 added the minimap button and the button in Spoken's player; 1.2.0 the
  looks and the subtitle-row button; 1.3.0 the settings tab on Spoken's page. The user has loaded
  it in game (recording works, and the 1.1.0 button did not show because their Spoken uses the
  subtitle style). **The looks, the subtitle button and the settings tab have only been checked by
  `tests/`, not seen in game.** The first job is likely fixing whatever happens on the first real load.

Forever runs on the modern WoW client/UI API (closer to retail than to Classic Era), with
retail-style add-on restrictions. Prefer modern APIs, and guard anything that may be missing.

## Product requirements (from the user)

1. Automatically record every line Spoken plays, adding it to a playlist one by one.
2. Click any line to replay it.
3. Configurable number of lines to keep, with an option for no limit.
4. Remove lines, reorder lines, play, pause.
5. "Simplistic but nice" design.

## Files

```
Spoken_Playlist/
  Spoken_Playlist.toc   ## Interface: 16001, 11509, 20506; Dependencies: Spoken; SavedVariables: SpokenPlaylistDB
  Core.lua              data, recording, trimming, reordering, playback, Spoken integration, slash command
  UI.lua                the window: title bar, now-playing strip, virtualized list, settings, footer
  Options.lua           the Playlist tab on Spoken's page in the game's settings
  tests/                Lua 5.1 checks with stub frames (see Testing)
  Bindings.xml          key bindings: toggle window, pause/resume, replay last line
  Media/Icons.tga       512x128 icon atlas, 8x2 cells of 64px, white on transparent (tinted in code)
  Media/Logo.tga        64x64 add-on icon (also the minimap button's icon): a gold octagon on navy,
                        in the style of Spoken's own icon.tga, with list lines beside the play mark
  Media/Button.tga      64x64 white list glyph, the icon of the button in Spoken's player
  README.md             user-facing docs
  tools/dev-install.ps1 links (junction) or copies the add-on into the game's AddOns folder
```

**Dev install:** `.\tools\dev-install.cmd` (a launcher for `dev-install.ps1` that gets past the
default PowerShell execution policy; same arguments) junctions `<WoW>\_forever_\Interface\AddOns\Spoken_Playlist`
to this repo, so edits are live after `/reload`. `-Copy` mirrors the files instead, `-Remove` undoes
either. The repo root is the add-on folder; non-add-on files (`tools/`, `tests/`, `CLAUDE.md`) are
excluded from `-Copy` by the lists at the top of the script.

**Icon atlas order** (index = row * 8 + column), from `ICONS` in UI.lua: `play 0, pause 1, stop 2,
close 3, gear 4, up 5, down 6, grip 7, wave 8, resize 9, trash 10, playall 11, right 12, folder 13, left 14`
(12 is the down chevron turned a quarter; 13 a folder outline; 14 the right chevron turned round,
the back arrow; 15 is free). The TGAs are 32-bit
uncompressed with a bottom-left origin (descriptor `0x08`). They were generated with a PIL script.
If you add icons, keep the atlas size a power of two and the same TGA format.

## How Spoken works (what matters here)

Source code: https://github.com/rusty-key/spoken-wow (MIT). The player add-on is `addons/Spoken`. The
API reference is `docs/spoken/API.md`, and the code is `addons/Spoken/API.lua`. **Clone it and read
it before changing any integration code.**

- Spoken has one global, `Spoken`, and one queue for every line. Lines are **clips**.
- **Public API:** stable and covered by a contract test. This includes `IsCompatible(1)`,
  `RegisterCallback(event, fn)`, `GetNowPlaying()`, `IsPaused()`, `Pause()`, `Resume()`,
  `StopAll()`, `GetCaption()` (has `.progress` 0..1), `CreatePortrait(parent, size)` (returns an
  object with `:SetClip(clip)`), and the events `CLIP_STARTED(clip)`, `CLIP_STOPPED(clip, finished)`,
  `AUDIO_CHANGED`, `QUEUE_EMPTY`.
- **Public clip fields:** `key`, `source.key`, `source.title`, `length`, `textOnly`,
  `present.header` (NPC name / place / book title), `present.label` (quest title / subzone / page),
  `present.transcript`, `present.portrait.creatureID`.
- **Module tier, which we also use and which may change in any Spoken release:**
  - `Spoken:RegisterSource(key, info)` returns a source object with `PlayNow(clip)`,
    `Enqueue(clip, asked)`, `StopAll()` and `Remove(clip)`.
  - `Spoken:GetSource(key)`, `Spoken:IterateSources()` and `Spoken:GetQueue()`.
  - `Spoken.Minimap:AddEntry(sourceKey, {id, text, order, onClick})`.
  - Clip fields `path`, `pieces`, `present.timings/bullet/tint/font/portrait`.
- **Pause does not resume mid-line.** The client cannot seek, so Spoken's Pause stops the line and
  Resume replays it from the start. If the pack stores the line as sentence "pieces", it resumes from
  the current sentence. This is a game limitation, not a bug.
- **Pieces:** a line can be a folder of `01.ogg, 02.ogg…`, with lengths in `clip.pieces`, played back
  to back. Spoken derives the piece paths from `clip.path`.
- **No end-of-sound event:** Spoken times the end of a line from `clip.length`, so a clip must carry
  its `length`.
- **Spoken's sources:** `quests`, `gossip`, `chatter` (Spoken Quests), `places`, `readables`,
  `bosses`.
- **Duplicate keys:** `SoundQueue:Add` refuses a clip whose `key` is already queued, and `PlayNow`
  handles a re-click.

## Design decisions (keep these unless the user says otherwise)

1. **Recording** hooks `CLIP_STARTED`.
   - A weak-keyed set skips a clip table it has already seen. Spoken's Replay, Previous and resume
     restart the same table.
   - Text-only clips and clips with no `path` or `length` are skipped.
   - Our own replays are skipped: they have `clip.playlistId`, or `source.key == "playlist"`.
2. **Replays go through Spoken's queue** as our own registered source, `"playlist"`.
   - We do not call `PlaySoundFile` directly. Going through the queue keeps Spoken's narrator,
     captions, portrait and music ducking, and replays never talk over a live line.
   - A registered source also shows up as a "Playlist" card on Spoken's settings page, and lets us
     add the minimap entry.
   - A fallback (`PL.Fallback`) plays files directly with `PlaySoundFile` on the `"Dialog"` channel,
     only if `RegisterSource` is missing.
3. **Saved entries** are a plain-data copy of the clip.
   - `Copy()` drops functions and limits depth. Clip `actions` hold functions and are not saved.
   - On replay, `PL:MakeClip(entry)` rebuilds a fresh clip with key `"playlist:<id>"`.
4. **Storage** is account-wide in `SpokenPlaylistDB`: `{ version, entries[], nextId, settings, window }`.
   - Entry ids only increase, so "oldest" means the smallest id, regardless of how the list was
     reordered.
   - Trimming removes the oldest first.
5. **Settings** (`PL.settings`): `unlimited` (**default true** since 1.1.0: with zone playlists a
   global limit only deletes the oldest zones; the user agreed; `InitDB` moves a version-1 save still
   on 100/limited to unlimited, `DB_VERSION` 2), `maxLines` (10–1000, 100), `newestOnTop`
   (default false: new lines go to the bottom), `replaceRepeats` (default true: same key + source +
   path keeps only the newest copy), `followNew`, and `ignore[sourceKey]`.
6. **Window layout and behavior:**
   - How it is drawn depends on the look (decision 11). The default look copies Spoken's own
     small window. The purple `#b48cff` is only the colour of Spoken's *name* in titles and chat;
     the user pointed out Spoken's UI is not purple, so do not treat it as Spoken's UI colour.
   - The list is virtualized: a fixed pool of 44px rows, a mouse-wheel offset, and a thin custom
     slider. It has to stay fast with an unlimited list.
   - Drag to reorder is done by hand: `OnDragStart`, then an `OnUpdate` on the list that tracks the
     cursor, scrolls near the edges, and shows a drop line and a ghost row. The drop happens on mouse
     release.
   - Settings use a plain `ScrollFrame`, with a custom checkbox and slider (no Blizzard templates, for
     portability).
7. **Row interactions:**
   - ▶ button: plays the line, or pauses/resumes if it is the line playing.
   - Click: select. Double-click: play. Shift-click: play from here. Right-click: remove.
   - Hover: shows up/down/remove buttons. **No tooltip by default**: the user found the tooltip in
     the way twice. Setting `tooltips` (off) turns on a two-line one (title; zone · length · when),
     and `fullTooltips` (off) the old full text. Button tooltips are unaffected.
   - The line playing is highlighted, including a live Spoken line that has just been recorded
     (`liveEntry` map).
8. **Commands:** `/spl` (`show`, `play`, `last`, `pause`, `stop`, `clear`, `options`, `minimap`,
   `reset`), key bindings, and the Spoken minimap menu entry.
9. **Minimap button** (`PL:SetupMinimapButton`, setting `minimapButton`): our own button, made with
   the LibDataBroker-1.1 and LibDBIcon-1.0 that Spoken embeds (fetched through `LibStub`, not
   bundled). LibDBIcon keeps its position and `hide` in `SpokenPlaylistDB.minimap`. Left-click
   toggles the window, right-click opens settings. No libraries: no button, no error.
10. **Button in Spoken's player** (`PL:OfferButton`, setting `spokenButton`): Spoken has no call for
    adding a button to its player. Its player draws whatever is in `clip.present.actions`, and each
    part of Spoken shares one actions list between its clips. On the public `CLIP_QUEUED` event we
    append `PL.OPEN_ACTION` to that list once (or set a list on a clip that has none). The action's
    `visible` reads the setting. It has no `anchor`. This covers Spoken's window styles (minimal,
    classic, dialogueui). It edits tables owned by other add-ons, so keep it guarded and re-check
    `UI/Actions.lua` in Spoken when it updates.
    - **The subtitle style is Spoken's default, and the user's.** It does not draw clip actions: it
      has a fixed row of round buttons and shows a single action, the first anchored `topright`
      (Report). So `PL:HookSubtitle` post-hooks `SpokenEnv.Subtitle.LayOutControls` (Spoken's code
      lives in the global `SpokenEnv`) and `PL:PlaceSubtitleButton` appends a button made with
      `SpokenEnv.Actions.RoundButton` to the end of the row, widens `Subtitle.controls` and calls
      `Subtitle:Fit()`. This is Spoken's private internals, the most fragile integration here:
      everything is type-checked and pcall'd, and an error lands in `PL.subtitleError`. The row
      only shows while the pointer is over the subtitle.
11. **Looks** (setting `theme`, `UI.THEMES` / `UI.THEME_ORDER` at the top of UI.lua): `spoken`
    (default), `blizzard`, `slate`, `violet` (the original dark purple look). `spoken` copies
    Spoken's small window from `UI/MinimalPlayer.lua` in Spoken: `UI-DialogBox-Border` at edge
    size 24 / inset 7 tinted bronze `{.95,.68,.35}`, ink `{.19,.17,.13}`, tail `{.50,.36,.24}`,
    highlight `#9c1a1a`, and Spoken's own `Textures\MinimalParchment` read from Spoken's folder
    (a plain paper colour shows if that file goes). A saved look that no longer exists is replaced
    by the default in `UI:Init`. A look is a table of colours plus `frame`
    (`"dialog"` draws the default UI's dialog border on a backdrop frame that reaches 11px past the
    window; otherwise a flat 1px border) and `light` (flips the white hover/separator washes to
    black through `Ink()` and drops text shadows). `UI:UseTheme` copies the look into the shared
    colour tables `A`, `TEXT`, `DIM`, `FAINT`, `STRONG`, `HI` in place. Frames are coloured when
    built, so picking a look calls `UI:Rebuild`, which hides and abandons the old window and builds
    a new `SpokenPlaylistFrame`. Do not hard-code a colour in UI.lua: use those tables, `Ink(alpha)`
    or `Hex(colour)`. Tooltip text uses the fixed `TIP_*` colours because the game tooltip is
    always dark.
    - **Opacity** (setting `opacity`, `PL.OPACITY_MIN`..1, `UI:ApplyOpacity`): fades only what is
      behind the words (the fill or paper, and a solid player strip), live, without a rebuild.
    - **The player strip must read as separate from the list** (the user asked: they blended). Each
      look has a `panel` colour clearly off its `bg`, a `divider` line along the strip's foot (the
      progress bar runs over it) and a short shadow cast onto the list (`shade`). Keep that
      contrast when adding a look.
12. **Settings live on Spoken's page** (Options.lua; the user asked for this): a "Playlist" tab
    under Options → AddOns → Spoken, built with the global `SpokenLayout` (`Scroll`, `New`, then
    `layout:Intro/Section/Checkbox/Slider/Dropdown/Button/Requires/Defaults/Refresh/Height`) and
    added with `Spoken:AddSettingsPage(panel, name, order, layout, scroller)`, the same way
    `Spoken_Readables/UI/Options.lua` does it. Order 5.7 puts it after Bosses and before Developer.
    It is built at `PLAYER_LOGIN`, when every part of Spoken has registered, so "Keep lines from"
    is complete. `PL:OpenSettings()` (gear, minimap right-click, `/spl options`) opens the tab;
    if there is no page or the game will not open it, it falls back to the settings panel inside
    the window (`UI:BuildSettings`), which is kept for that reason. **Add any new setting in both
    places**, plus `DEFAULTS` in Core.lua.

13. **Folders by zone** (setting `folders`, **default off**: the user asked for it in 1.1.0 to replay a
    zone's lines from elsewhere, then asked for it to be an option, off by default. The first build
    called it `byZone`, default on; `InitDB` drops `byZone` so the new default applies). Each entry stores `zone` (`GetRealZoneText()` when heard;
    for source `places`, `present.header`, the zone the lore is about) and `subzone`. Entries from
    before 1.1.0 have no zone until the backfill gives them one. **The user does not want an
    "Earlier lines" folder**: the backfill places every line. `PL.NO_ZONE` ("", shown as "Earlier
    lines") is only a fallback for a line nothing at all could place.
    - Each entry also stores `mapID` (Places: the clip's map; else `C_Map.GetBestMapForUnit`).
      Folder icons: `PL:ZoneIcon(name, mapID)` -> `Spoken:ZoneIcon(map)` (public in Spoken's
      API.lua; walks up to a parent map), finding the map by the folder's name among
      `Spoken.ZONE_ICONS`' maps first. No icon: the atlas `folder` outline.
    - Folders are not stored: `PL:Folders()` groups `PL.entries` by `PL:FolderKey(entry)`, ordered
      by each folder's newest id (newest last, or first with `newestOnTop`). `PL.entries` stays one
      flat list, so trimming, ids and saved data are unchanged.
    - **Each zone is a playlist of its own, a page** (the user found folders that expand in place
      unclear: no way to tell where you are, no way back). `UI.folder` is the zone shown, nil for
      the zone list. `PL:View(folderKey)`: nil -> `{kind="folder"}` rows only; a key -> that
      zone's lines only. Zone rows: icon, name, facts ("8 lines · you are here · playing"),
      play button, a right arrow; click opens (`UI:OpenFolder`), Shift-click plays, right-click
      removes. The bar under the player (`UI:BuildCrumb`/`UpdateCrumb`, shown whenever folders
      are on) says "Zones" or the zone, with a back arrow (`UI:ShowZones`). The view is cached in
      `UI.view`, cleared by `UI:Dirty()` on every non-playback change.
    - **New lines switch the list to their zone** (with `followNew`, labelled "Follow new lines";
      the user asked for this so a new line is always playable). If that leaves another open zone,
      `UI.returnTo` keeps it and the bar shows "Back to <zone>" (`UI:Return`). Navigating by hand
      clears it. A double-click guard (`UI.openedAt`) stops the second click of opening a zone
      from playing the line that lands under the pointer.
    - **What is playing is named** (the user asked): `PL.playing` is set by every play (a zone's
      key, `PL.ALL_ZONES`, or nil with folders off); `PL:PlayingPlaylist()` returns it while a
      replay is on. The player strip prefixes the playlist's name; the zone row is highlighted.
      The play-all button plays what is shown (`UI:PlayAll`): the selected line onward, the open
      zone, or every zone on the zone list.
    - Lines move only within their folder: `PL:Neighbour` for up/down, and drag clamps the drop to
      the folder's view range and maps it back to a global `PL:Move`.
    - `PL:PlayFolder(key)`, and `PL:PlayFrom(id)` stops at the end of the line's folder when
      grouped. Both go through `PL:PlayList(entries)` (fallback: `Fallback:PlayList`).
    - Places lines: the zone comes from the clip's `mapID` (or its key, `z:<map>` / `s:<map>:<area>`)
      via `C_Map.GetMapInfo`, never `present.header`: for a zone's own lore the header names the
      continent.
    - **Backfill** (`PL:BackfillZones`, run at `PLAYER_LOGIN`, idempotent) gives zoneless entries a
      zone and `zoneFrom`, most certain first: `map` (Places key), `npc` (`portrait.creatureID` ->
      `LibQuestieDB.Npc.Get(id, "zoneID")`, an AreaTable id -> `C_Map.GetAreaInfo`; the public
      global of QuestieDB, optional), `quest` (`SpokenQuestsCompendium.quests[id].zones[1]`, a
      global Spoken Quests loads), then `nearby` (zone of the entry heard nearest in time, no limit), then `here` (the
      current zone; for a line with no time). It also runs on `ZONE_CHANGED_NEW_AREA` and when a
      line is recorded without a zone (a loading screen). On the user's own 131 old lines (no Questie in the dry run):
      23 map, 58 quest, 50 nearby, 0 left. Nearby guesses get city visits wrong (city NPCs
      between field lines), which is why npc ranks above it. The line tooltip names `zoneFrom`.

14. **Recordings are looked up again on play** (`PL:UpdateRecording(entry)`, called by
    `PL:MakeClip` and `Fallback:PlayEntry`; 1.1.1). Saved `path`s go stale when Spoken's packs
    change: Spoken 3.16 turned Places/Readables single `.mp3`s into sentence-piece folders, and
    Spoken Quests renamed some files per giver voice (`6522-complete` -> `6522-complete-nathrezim`).
    That broke 124 of the user's 727 saved lines. Per source (all guarded, module internals):
    `places` -> `SpokenPlaces:GetAudioClip(map, area)` from the key `z:<map>` / `s:<map>:<area>`;
    `readables` -> `SpokenReadables:ClipFor(page)` from `b:<page>`; `quests/gossip/chatter` ->
    keep the saved file if its pack (`VoiceOver.DataModules.registeredModulesOrdered`, by
    `METADATA.AddonName`) still lists it in `SoundLengthLookupByFileName`; else the giver's file from
    `QuestFileLookupByNPCID[line][npc]` (npc = `portrait.creatureID`); else the stem in another pack;
    else the single file named `<stem>-*` (never a guess between two). The found path, pieces,
    length and word times are written back into the entry. A `missing` refusal prints a plain
    message. Spoken's own API (`RegisterSource` etc.) did not change in 3.16.

## Naming, compared with Spoken's own add-ons

- Folder `Spoken_<Name>` for code add-ons (`Spoken_Quests`, `Spoken_Places`…); audio packs are
  `Spoken<Name>Audio`. We match.
- TOC title `|cffb48cffSpoken|r |cff6cb8ff<Name>|r`, `## Group: Spoken`, `## Dependencies: Spoken`,
  `## X-License`. We match.
- `## X-Part-Of: Spoken` marks Spoken's official parts. We are third-party, so we leave it out.
- Their saved variables are `Spoken<Name>Settings`; ours is `SpokenPlaylistDB` (it holds the list,
  not just settings). Renaming it would lose saved lists, so it stays.

## Code layout notes

- `ns.PL` (also `_G.SpokenPlaylist`) is the data/playback layer. `ns.UI` is the window.
- UI updates go through `PL:Changed(what, arg)` → `UI:OnChange`. `what` is one of `added`, `removed`,
  `moved`, `cleared`, `trimmed`, `settings`, `playback`. `playback` only repaints the visible rows and
  the now-playing strip.
- Initialization happens in `ADDON_LOADED` for our own add-on: `InitDB` → `Connect` (Spoken
  callbacks, source, minimap entry) → `UI:Init`.

## Testing

- **Syntax:** WoW uses Lua 5.1. `pip install --break-system-packages lupa`, then
  `from lupa import lua51` to `loadstring` each file.
- **Tests in the repo:** `python tests/test_core.py` (minimap button, the clip action, recording
  stays plain data) and `python tests/test_ui.py` (builds the window with stub frames in every
  look, hover/drag/settings paths, look switching, the subtitle-row button, the settings tab
  against a recording `SpokenLayout`). Both exit 1 on a
  failure. They do not cover what the original harness below did.
- **Original headless test (not in the repo):** the first session used a mock harness. It stubs `CreateFrame` with generic frame
  objects, plus `GameTooltip`, `C_Timer`, `GetCursorPosition`, `IsMouseButtonDown` and so on. It mocks
  `Spoken` with callbacks, `RegisterSource` sources that record `PlayNow`/`Enqueue`, and a queue table.
  It covers recording, dedupe, ignore, trim/unlimited, newest-on-top, move/moveBy, remove, Play,
  PlayFrom, pause, stop, live highlight, rendering, settings widgets, drag-drop, slash commands and the
  fallback. Rebuild something like it in `tests/` if it isn't in the repo.
- **In-game** (the real test):
  - Install to `World of Warcraft/_forever_/Interface/AddOns/Spoken_Playlist`.
  - Fully restart the client; `/reload` doesn't pick up new add-ons or TOC changes.
  - Turn on Lua errors with `/console scriptErrors 1`, or use BugSack.
  - Run `/spoken diagnostics` to see whether `source playlist (Spoken_Playlist)` is registered.

## Things to check first in the real client

1. The window renders correctly: `SetColorTexture`, the custom sliders (`SetThumbTexture` with
   WHITE8X8), and the TGA icons (not flipped vertically, alpha correct).
2. `SetResizeBounds` vs `SetMinResize` (guarded), and `SetClipsChildren` on the list.
3. Drag-to-reorder: whether `OnClick` also fires after a drag, the cursor math with UI scale, and
   auto-scroll.
4. Replays show Spoken's subtitle/portrait, and a replay doesn't create a new entry.
5. Lines made of sentence pieces (some packs) replay fully.
6. Books: each page is its own clip, so it gets its own entry. The user may prefer one entry per book
   (clip `group`).
7. SavedVariables size with "No limit" plus long book transcripts.

## Ideas the user may ask for next (not built)

- Group book pages or quest parts into one entry.
- Search/filter box, filter by part, export or share.
- Pin/lock entries so trimming skips them.
- Per-character lists.
- A narrator-style integration via `Spoken:RegisterNarrator`.
- Publish to CurseForge, which needs a `.pkgmeta` and a packager workflow.

## Releasing

- **The public version is 1.0.0.** Development used 1.0.0 to 1.4.0 before anything was published;
  the user reset it to 1.0.0 for the first CurseForge release. Bump from there.
- Release = bump `## Version` in the TOC, add a section to `CHANGELOG.md`, commit, then push a tag
  `v<version>`. `.github/workflows/release.yml` checks the tag against the TOC and runs the BigWigs
  packager (`.pkgmeta`), which makes a GitHub release and uploads to CurseForge.
- The CurseForge upload needs the repo secret `CF_API_KEY` and `## X-Curse-Project-ID` in the TOC.
  The packager knows Interface 16001 as game type `forever`.
## Conventions

- Lua 5.1, no globals except `SpokenPlaylist`, `SpokenPlaylistDB`, `SpokenPlaylistFrame`, the slash
  and binding globals.
- Guard every module-tier Spoken call; Spoken updates often (3.13.x as of Nov 2026).
- Keep user-facing text short and plain. Keep the design minimal and use the accent color sparingly.
- Bump `## Version` in the TOC and keep README.md in sync with any behavior change.
