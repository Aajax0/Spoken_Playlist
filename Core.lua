-- Spoken: Playlist
-- Every line Spoken reads is kept here, in order, so it can be heard again. Replays go back through
-- Spoken's own queue as a source of their own, so they get Spoken's narrator, portrait, captions
-- and music ducking, and never talk over a line Spoken is reading.

local ADDON, ns = ...

local PL = {}
ns.PL = PL
_G.SpokenPlaylist = PL

PL.SOURCE_KEY = "playlist"
PL.ACCENT = { 0.706, 0.549, 1.0 }
PL.MEDIA = [[Interface\AddOns\]] .. ADDON .. [[\Media\]]

local SOURCE_KEY = PL.SOURCE_KEY
local DB_VERSION = 2
local MAX_MIN, MAX_MAX = 10, 1000

local DEFAULTS = {
    maxLines = 100,
    -- Every line is kept unless the player sets a limit: with zone playlists a limit only takes
    -- the oldest zones' lines, which are the ones worth replaying (1.1.0; it was 100 lines before).
    unlimited = true,
    newestOnTop = false,
    replaceRepeats = true,
    followNew = true,
    minimapButton = true,   -- our own button on the minimap (Spoken's menu entry is always there)
    spokenButton = true,    -- a Playlist button beside the line in Spoken's own player
    theme = "spoken",       -- the window's look: a key of UI.THEMES
    opacity = 1,            -- of the window's background, OPACITY_MIN..1; the text never fades
    -- A folder for each zone. Off by default (the user's choice). Named `folders`, not the
    -- first build's `byZone`, which saved as on: a new name lets the new default apply.
    folders = false,
    tooltips = false,       -- a tooltip on hovering a line or folder (the user found it in the way)
    fullTooltips = false,   -- with tooltips on: a line's whole text; off: a two-line tooltip
    ignore = {},            -- [sourceKey] = true: lines from that part of Spoken are not kept
}

PL.MAX_MIN, PL.MAX_MAX = MAX_MIN, MAX_MAX
PL.OPACITY_MIN = 0.2

local function Say(msg, ...)
    if select("#", ...) > 0 then msg = msg:format(...) end
    print("|cffb48cffSpoken|r |cff6cb8ffPlaylist:|r " .. msg)
end
PL.Say = Say

--------------------------------------------------------------------------------
-- Saved data
--------------------------------------------------------------------------------

-- Plain data only, so a clip's tables can be saved: no functions, no frames, nothing deep.
local function Copy(value, depth)
    local kind = type(value)
    if kind == "string" or kind == "number" or kind == "boolean" then return value end
    if kind ~= "table" or (depth or 0) > 4 then return nil end
    local out = {}
    for k, v in pairs(value) do
        local kk = type(k)
        if kk == "string" or kk == "number" then
            local copied = Copy(v, (depth or 0) + 1)
            if copied ~= nil then out[k] = copied end
        end
    end
    return out
end
PL.Copy = Copy

function PL:InitDB()
    local db = _G.SpokenPlaylistDB
    if type(db) ~= "table" then db = {} end
    if type(db.entries) ~= "table" then db.entries = {} end
    if type(db.settings) ~= "table" then db.settings = {} end
    for k, v in pairs(DEFAULTS) do
        if db.settings[k] == nil then db.settings[k] = Copy(v) end
    end
    if type(db.settings.ignore) ~= "table" then db.settings.ignore = {} end
    -- LibDBIcon's own table: it keeps the button's place (minimapPos) and `hide` here.
    if type(db.minimap) ~= "table" then db.minimap = {} end
    -- Folders used to open and close in place (the first 1.1 build); they are pages now.
    db.open = nil
    db.settings.byZone = nil
    db.nextId = tonumber(db.nextId) or 1
    -- Drop anything a broken save left that cannot be played.
    for i = #db.entries, 1, -1 do
        local e = db.entries[i]
        if type(e) ~= "table" or type(e.path) ~= "string" or type(e.id) ~= "number" then
            table.remove(db.entries, i)
        elseif e.id >= db.nextId then
            db.nextId = e.id + 1
        end
    end
    -- 1.1.0 made No limit the default. A save still on the old default (a limit of 100, never
    -- changed) moves to it; a limit the player chose is kept.
    if db.version and db.version < 2 and db.settings.unlimited == false and db.settings.maxLines == 100 then
        db.settings.unlimited = true
    end
    db.version = DB_VERSION
    _G.SpokenPlaylistDB = db
    self.db = db
    self.settings = db.settings
    self.entries = db.entries
end

function PL:Count() return #self.entries end

function PL:Limit()
    if self.settings.unlimited then return nil end
    local n = tonumber(self.settings.maxLines) or DEFAULTS.maxLines
    return math.max(MAX_MIN, math.min(MAX_MAX, math.floor(n)))
end

function PL:IndexOf(id)
    for i, e in ipairs(self.entries) do
        if e.id == id then return i end
    end
end

function PL:Get(id)
    local i = self:IndexOf(id)
    return i and self.entries[i], i
end

--------------------------------------------------------------------------------
-- Change notifications, for the window
--------------------------------------------------------------------------------

local listeners = {}
function PL:OnChange(fn) listeners[#listeners + 1] = fn end
function PL:Changed(what, arg)
    for _, fn in ipairs(listeners) do
        local ok, err = pcall(fn, what, arg)
        if not ok then geterrorhandler()(err) end
    end
end

--------------------------------------------------------------------------------
-- Recording
--------------------------------------------------------------------------------

-- A line Spoken resumes or replays (its Replay, Previous, a pause) starts again as the same clip
-- table: it is kept once. Weak, so finished clips are not held on to.
local recorded = setmetatable({}, { __mode = "k" })
-- Spoken's clip -> the entry kept for it, so the window can mark a live line as playing.
local liveEntry = setmetatable({}, { __mode = "k" })

local function IsOurs(clip)
    return clip.playlistId ~= nil or (type(clip.source) == "table" and clip.source.key == SOURCE_KEY)
end

local function Named(text)
    if type(text) == "string" and text ~= "" then return text end
end

--- The zone the player is in: its name as the game shows it ("Elwynn Forest", or a dungeon's).
function PL:CurrentZone()
    return Named(GetRealZoneText and GetRealZoneText()) or Named(GetZoneText and GetZoneText())
end

--- A map's name, from its uiMapID ("The Barrens" for 1413).
function PL:MapName(mapID)
    mapID = tonumber(mapID)
    if not mapID or not (C_Map and C_Map.GetMapInfo) then return nil end
    local ok, info = pcall(C_Map.GetMapInfo, mapID)
    return ok and type(info) == "table" and Named(info.name) or nil
end

--- The map a Spoken Places line is about. Its key says: "z:1442" is the zone 1442's own lore,
--- "s:1413:honors stand" an area of zone 1413. (Its header is no guide: for a zone's own lore it
--- names the place above the zone, the continent.)
local function PlacesMap(key)
    if type(key) ~= "string" then return nil end
    return tonumber(key:match("^z:(%d+)$") or key:match("^s:(%d+):"))
end

--- The map a line belongs to, for its folder's icon: a Places line's own map, otherwise the map
--- the player is on.
function PL:MapOf(clip)
    if type(clip.source) == "table" and clip.source.key == "places" then
        local map = tonumber(clip.mapID) or PlacesMap(clip.key)
        if map then return map end
    end
    if C_Map and C_Map.GetBestMapForUnit then
        local ok, map = pcall(C_Map.GetBestMapForUnit, "player")
        if ok then return tonumber(map) end
    end
end

-- Zone name -> uiMapID, for every map Spoken has an icon for (Spoken.ZONE_ICONS). Built once.
local iconMaps
--- A zone's icon as Spoken draws it in its Compendium (Spoken:ZoneIcon, which falls back to a
--- parent map's icon), and its texture crop. By the zone's name, else by a map one of its lines
--- was on. Nil where Spoken has none to give.
function PL:ZoneIcon(name, mapID)
    if not (_G.Spoken and type(Spoken.ZoneIcon) == "function") then return nil end
    if not iconMaps and type(Spoken.ZONE_ICONS) == "table" then
        iconMaps = {}
        for map in pairs(Spoken.ZONE_ICONS) do
            local mapName = self:MapName(map)
            if mapName and not iconMaps[mapName] then iconMaps[mapName] = map end
        end
    end
    local map = (iconMaps and name and iconMaps[name]) or tonumber(mapID)
    if not map then return nil end
    local ok, texture, crop = pcall(Spoken.ZoneIcon, Spoken, map)
    if ok and type(texture) == "string" then return texture, type(crop) == "table" and crop or nil end
end

--- Which zone a line belongs to. Spoken Places reads a place's lore, which can be of a zone the
--- player is not in (it plays from the world map), so its line goes under that zone; every
--- other line belongs where the player heard it.
function PL:ZoneOf(clip, present)
    if type(clip.source) == "table" and clip.source.key == "places" then
        local zone = self:MapName(clip.mapID) or self:MapName(PlacesMap(clip.key))
        if zone then return zone end
    end
    return self:CurrentZone()
end

--------------------------------------------------------------------------------
-- Zones for lines kept before 1.1.0, worked out once they can be
--------------------------------------------------------------------------------

--- An area's name, from its AreaTable id (what QuestieDB files NPCs under).
function PL:AreaName(areaID)
    areaID = tonumber(areaID)
    if not areaID or areaID <= 0 or not (C_Map and C_Map.GetAreaInfo) then return nil end
    local ok, name = pcall(C_Map.GetAreaInfo, areaID)
    return ok and Named(name) or nil
end

--- Where an NPC stands, from QuestieDB's public library (LibQuestieDB, with Questie), if it is
--- installed: its zone, where the NPC is most often found.
function PL:NpcZone(creatureID)
    creatureID = tonumber(creatureID)
    local lib = rawget(_G, "LibQuestieDB")
    if not creatureID or type(lib) ~= "table" or type(lib.Npc) ~= "table" or type(lib.Npc.Get) ~= "function" then
        return nil
    end
    local ok, areaID = pcall(lib.Npc.Get, creatureID, "zoneID")
    return ok and self:AreaName(areaID) or nil
end

--- A line's zone from what the line itself says, or nil, most certain first: a Places line names
--- its map; a line an NPC spoke has the NPC, whose place QuestieDB knows; a quest line has its
--- quest, which Spoken Quests' compendium files under a zone (where the quest is, which is
--- nearly always where it was heard). Returns the zone, how it was found, and its map if known.
function PL:KnownZone(entry)
    local key = entry.key
    if entry.source == "places" then
        local map = PlacesMap(key)
        local zone = self:MapName(map)
        if zone then return zone, "map", map end
    end
    local portrait = type(entry.portrait) == "table" and entry.portrait
    local npcZone = portrait and self:NpcZone(portrait.creatureID)
    if npcZone then return npcZone, "npc" end
    local quest = type(key) == "string" and tonumber(key:match("^(%d+)%-"))
    local compendium = rawget(_G, "SpokenQuestsCompendium")
    if quest and type(compendium) == "table" and type(compendium.quests) == "table" then
        local info = compendium.quests[quest]
        local zones = type(info) == "table" and info.zones
        local map = type(zones) == "table" and tonumber(zones[1])
        local zone = map and self:MapName(map)
        if zone then return zone, "quest", map end
    end
end

--- Gives every line without a zone the zone it most likely belongs to, so no line is left out of
--- the folders. First what a line says itself (PL:KnownZone). Then, for the rest (books,
--- objects, NPCs and quests no data has), the zone of the line heard nearest in time, however
--- long ago: lines are heard one after another where the player is. Last, with nothing to go
--- by at all, the zone the player is in now. Lines placed by time or by the player's zone are
--- marked `zoneFrom = "nearby"` / `"here"`, and the full tooltip says so. Returns how many it
--- placed. Runs again whenever a line could not be placed yet (no zone on a loading screen).
function PL:BackfillZones()
    local missing = {}
    for _, entry in ipairs(self.entries) do
        if not entry.zone then missing[#missing + 1] = entry end
    end
    if #missing == 0 then return 0 end
    local placed = 0
    for _, entry in ipairs(missing) do
        local zone, from, map = self:KnownZone(entry)
        if zone then
            entry.zone, entry.zoneFrom = zone, from
            if map and not entry.mapID then entry.mapID = map end
            placed = placed + 1
        end
    end

    -- Every line with a zone of its own, by the time it was heard.
    local timeline = {}
    for _, entry in ipairs(self.entries) do
        if entry.zone and entry.zoneFrom ~= "nearby" and entry.zoneFrom ~= "here" and tonumber(entry.addedAt) then
            timeline[#timeline + 1] = entry
        end
    end
    table.sort(timeline, function(a, b) return a.addedAt < b.addedAt end)
    local here = self:CurrentZone()
    for _, entry in ipairs(missing) do
        local at = tonumber(entry.addedAt)
        if not entry.zone and at and #timeline > 0 then
            -- The last line before it, and the first at or after it (binary search).
            local lo, hi = 1, #timeline
            while lo < hi do
                local mid = math.floor((lo + hi) / 2)
                if timeline[mid].addedAt < at then lo = mid + 1 else hi = mid end
            end
            local best, bestGap
            for _, i in ipairs({ lo - 1, lo }) do
                local other = timeline[i]
                if other then
                    local gap = math.abs(other.addedAt - at)
                    if not bestGap or gap < bestGap then best, bestGap = other, gap end
                end
            end
            if best then
                entry.zone, entry.zoneFrom, entry.mapID = best.zone, "nearby", entry.mapID or best.mapID
                placed = placed + 1
            end
        end
        if not entry.zone and here then
            entry.zone, entry.zoneFrom = here, "here"
            placed = placed + 1
        end
    end
    if placed > 0 then self:Changed("folders") end
    return placed
end

function PL:Record(clip)
    if type(clip) ~= "table" or IsOurs(clip) or recorded[clip] then return end
    recorded[clip] = true

    -- A line of words alone has no recording to play back.
    if clip.textOnly or type(clip.path) ~= "string" or clip.path == "" then return end
    local length = tonumber(clip.length)
    if not length or length <= 0 then return end

    local source = type(clip.source) == "table" and clip.source or {}
    if source.key and self.settings.ignore[source.key] then return end

    local present = type(clip.present) == "table" and clip.present or {}
    local entry = {
        id = self.db.nextId,
        key = type(clip.key) == "string" and clip.key or nil,
        source = source.key,
        sourceTitle = type(source.title) == "string" and source.title or nil,
        path = clip.path,
        pieces = Copy(clip.pieces),
        length = length,
        header = type(present.header) == "string" and present.header ~= "" and present.header or nil,
        label = type(present.label) == "string" and present.label ~= "" and present.label or nil,
        transcript = type(present.transcript) == "string" and present.transcript
            or (type(clip.text) == "string" and clip.text) or nil,
        timings = Copy(present.timings),
        bullet = type(present.bullet) == "string" and present.bullet or nil,
        tint = Copy(present.tint),
        font = type(present.font) == "string" and present.font or nil,
        portrait = Copy(present.portrait),
        addedAt = time(),
        zone = self:ZoneOf(clip, present),
        mapID = self:MapOf(clip),
        subzone = Named(GetSubZoneText and GetSubZoneText()),
    }
    self.db.nextId = self.db.nextId + 1

    -- The same line heard again: keep one copy, the newest, in the newest place.
    if self.settings.replaceRepeats and entry.key then
        for i = #self.entries, 1, -1 do
            local e = self.entries[i]
            if e.key == entry.key and e.source == entry.source and e.path == entry.path then
                table.remove(self.entries, i)
            end
        end
    end

    if self.settings.newestOnTop then
        table.insert(self.entries, 1, entry)
    else
        table.insert(self.entries, entry)
    end
    liveEntry[clip] = entry.id
    if not entry.zone then self:BackfillZones() end
    self:Trim()
    self:Changed("added", entry)
end

-- Over the limit, the oldest lines go first, wherever they were moved to.
function PL:Trim()
    local limit = self:Limit()
    if not limit then return false end
    local trimmed = false
    while #self.entries > limit do
        local oldest, oldestIndex
        for i, e in ipairs(self.entries) do
            if not oldest or e.id < oldest.id then oldest, oldestIndex = e, i end
        end
        table.remove(self.entries, oldestIndex)
        trimmed = true
    end
    return trimmed
end

function PL:Remove(id)
    local entry, index = self:Get(id)
    if not entry then return end
    if self:NowPlayingId() == id and self:IsReplaying() then self:Stop() end
    table.remove(self.entries, index)
    if self.selected == id then self.selected = nil end
    self:Changed("removed", entry)
end

--- Moves the line at `from` so it lands before what is now at `to` (1..count+1).
function PL:Move(from, to)
    local n = #self.entries
    if not from or from < 1 or from > n then return end
    to = math.max(1, math.min(n + 1, to))
    if to == from or to == from + 1 then return end
    local entry = table.remove(self.entries, from)
    if to > from then to = to - 1 end
    table.insert(self.entries, to, entry)
    self:Changed("moved", entry)
end

--- The index of the next line (delta 1) or the previous one (-1) that shares the line's folder;
--- with folders off, simply the next or previous line.
function PL:Neighbour(index, delta)
    local entry = self.entries[index]
    if not entry then return nil end
    local folder = self:FolderKey(entry)
    local i = index + delta
    while self.entries[i] do
        if not self:Grouped() or self:FolderKey(self.entries[i]) == folder then return i end
        i = i + delta
    end
end

--- One step up or down. With folders on, a line moves among its own folder's lines.
function PL:MoveBy(id, delta)
    local index = self:IndexOf(id)
    if not index then return end
    local target = self:Neighbour(index, delta)
    if not target then return end
    self:Move(index, delta > 0 and target + 1 or target)
end

--------------------------------------------------------------------------------
-- Folders: the lines grouped by the zone they were heard in
--------------------------------------------------------------------------------

-- Lines kept before zones were recorded (before 1.1.0) have none.
PL.NO_ZONE = ""
PL.NO_ZONE_NAME = "Earlier lines"

function PL:Grouped() return self.settings.folders == true end

function PL:FolderKey(entry) return entry.zone or self.NO_ZONE end

function PL:FolderName(key)
    if key == self.NO_ZONE then return self.NO_ZONE_NAME end
    return key
end

--- The folders, each { key, name, entries = { ... } } with its lines in list order. Ordered by
--- their newest line, the way the lines are: newest last, or newest first with "Add new lines
--- at the top".
function PL:Folders()
    local byKey, folders = {}, {}
    for _, entry in ipairs(self.entries) do
        local key = self:FolderKey(entry)
        local folder = byKey[key]
        if not folder then
            folder = { key = key, name = self:FolderName(key), entries = {}, newest = 0 }
            byKey[key] = folder
            folders[#folders + 1] = folder
        end
        folder.entries[#folder.entries + 1] = entry
        if entry.id > folder.newest then folder.newest = entry.id end
        -- A map one of its lines was on, for its icon.
        if not folder.mapID and entry.mapID then folder.mapID = entry.mapID end
    end
    local top = self.settings.newestOnTop
    table.sort(folders, function(a, b)
        -- "Earlier lines" stays at the far end from new lines.
        if (a.key == self.NO_ZONE) ~= (b.key == self.NO_ZONE) then
            if top then return b.key == self.NO_ZONE end
            return a.key == self.NO_ZONE
        end
        if top then return a.newest > b.newest end
        return a.newest < b.newest
    end)
    return folders
end

-- The playlist that is every zone's lines together, as the zone list's play button plays them.
PL.ALL_ZONES = "*"
PL.ALL_ZONES_NAME = "All zones"

--- What the window lists, top to bottom. With folders off: every line, { kind = "line", entry,
--- index }. With folders on, each zone is a playlist of its own: with no `folderKey`, the list of
--- zones, { kind = "folder", folder }; with one, that zone's lines only.
function PL:View(folderKey)
    local view = {}
    if not self:Grouped() then
        for i, entry in ipairs(self.entries) do
            view[#view + 1] = { kind = "line", entry = entry, index = i }
        end
        return view
    end
    if folderKey == nil then
        for _, folder in ipairs(self:Folders()) do
            view[#view + 1] = { kind = "folder", folder = folder }
        end
        return view
    end
    for i, entry in ipairs(self.entries) do
        if self:FolderKey(entry) == folderKey then
            view[#view + 1] = { kind = "line", entry = entry, index = i, folder = folderKey }
        end
    end
    return view
end

--- The folder `key`, as PL:Folders gives it, or nil once it has no lines.
function PL:Folder(key)
    for _, folder in ipairs(self:Folders()) do
        if folder.key == key then return folder end
    end
end

function PL:FolderEntries(key)
    local list = {}
    for _, entry in ipairs(self.entries) do
        if self:FolderKey(entry) == key then list[#list + 1] = entry end
    end
    return list
end

--- Removes every line in a folder.
function PL:RemoveFolder(key)
    local nowId = self:IsReplaying() and self:NowPlayingId()
    local removed = 0
    for i = #self.entries, 1, -1 do
        local entry = self.entries[i]
        if self:FolderKey(entry) == key then
            if entry.id == nowId then self:Stop() end
            if self.selected == entry.id then self.selected = nil end
            table.remove(self.entries, i)
            removed = removed + 1
        end
    end
    if removed > 0 then self:Changed("removed") end
    return removed
end

function PL:Clear()
    if self:IsReplaying() then self:Stop() end
    wipe(self.entries)
    self.selected = nil
    self:Changed("cleared")
end

function PL:SetSetting(key, value)
    self.settings[key] = value
    if key == "maxLines" or key == "unlimited" then
        if self:Trim() then self:Changed("trimmed") end
    end
    if key == "minimapButton" then self:UpdateMinimapButton() end
    if key == "spokenButton" then self:RefreshSubtitleButton() end
    self:Changed("settings", key)
end

--- Every setting back to its default. The lines are kept (fewer, if the limit is now lower).
function PL:ResetSettings()
    for key, value in pairs(DEFAULTS) do
        self.settings[key] = Copy(value)
    end
    if self:Trim() then self:Changed("trimmed") end
    self:UpdateMinimapButton()
    self:RefreshSubtitleButton()
    self:Changed("settings", "theme")
    self:Changed("settings", "opacity")
    self:Changed("settings")
end

--- The settings: the Playlist tab on Spoken's page in the game's options where there is one,
--- the panel inside the playlist window otherwise.
function PL:OpenSettings()
    if ns.Options and ns.Options:Open() then return end
    self:Show()
    if ns.UI then ns.UI:ShowSettings(true) end
end

--------------------------------------------------------------------------------
-- Playback
--------------------------------------------------------------------------------

--------------------------------------------------------------------------------
-- Finding a line's recording in the packs installed now
--------------------------------------------------------------------------------

-- A line keeps the file it was heard from, but Spoken's packs change under it: Spoken 3.16
-- rebuilt Places and Readables as folders of sentence pieces (one .mp3 became 01.ogg, 02.ogg...),
-- and Spoken Quests gave some givers a voice of their own (6522-complete became
-- 6522-complete-nathrezim). A saved path then names a file that is gone, and the line does not
-- play. So before a line is played, the part of Spoken it came from is asked where it is now.
-- Each lookup is guarded: these are the parts' own functions and tables, not Spoken's API.

--- Places: the key is z:<map> (a zone's own lore) or s:<map>:<area> (an area of it), what
--- Spoken Places' own GetAudioClip(map, area) takes.
local function PlacesRecording(entry)
    local places = rawget(_G, "SpokenPlaces")
    if type(places) ~= "table" or type(places.GetAudioClip) ~= "function" or type(entry.key) ~= "string" then return end
    local map, area = entry.key:match("^s:(%d+):(.+)$")
    map = tonumber(map or entry.key:match("^z:(%d+)$"))
    if not map then return end
    local ok, path, length, _, _, times, _, pieces = pcall(places.GetAudioClip, places, map, area)
    if ok and type(path) == "string" then
        return { path = path, length = tonumber(length), pieces = pieces, timings = times }
    end
end

--- Readables: the key is b:<page>, what Spoken Readables' own ClipFor(page) takes.
local function ReadablesRecording(entry)
    local readables = rawget(_G, "SpokenReadables")
    if type(readables) ~= "table" or type(readables.ClipFor) ~= "function" or type(entry.key) ~= "string" then return end
    local page = entry.key:match("^b:(.+)$")
    if not page then return end
    local ok, clip = pcall(readables.ClipFor, readables, tonumber(page) or page)
    if ok and type(clip) == "table" and type(clip.path) == "string" then
        local present = type(clip.present) == "table" and clip.present or {}
        return { path = clip.path, length = tonumber(clip.length), pieces = clip.pieces, timings = present.timings }
    end
end

-- Spoken Quests' packs: each registers a table of its files and their lengths.
local function QuestPacks()
    local vo = rawget(_G, "VoiceOver")
    local modules = type(vo) == "table" and type(vo.DataModules) == "table" and vo.DataModules.registeredModulesOrdered
    return type(modules) == "table" and modules or {}
end

local function PackName(module)
    return type(module.METADATA) == "table" and module.METADATA.AddonName or nil
end

local function HasFile(module, file)
    local lengths = type(module) == "table" and module.SoundLengthLookupByFileName
    return type(lengths) == "table" and lengths[file] ~= nil
end

--- Quests, gossip and chatter: the saved file if its pack still has it; else the file a pack now
--- has for that line in its speaker's voice; else the line under its own name in another pack;
--- else the only file named for the line with a voice after it. The folder within the pack is the
--- one the line was saved from.
local function QuestRecording(entry)
    if type(entry.path) ~= "string" then return end
    local addon, folder, stem = entry.path:match("^[Ii]nterface\\[Aa]dd[Oo]ns\\([^\\]+)\\(.-)([^\\]+)%.%w+$")
    if not stem then return end
    local packs = QuestPacks()
    if #packs == 0 then return end
    for _, module in ipairs(packs) do
        if PackName(module) == addon and HasFile(module, stem) then return nil end  -- still there
    end
    local function From(module, file)
        local name = PackName(module)
        if not name then return end
        local pieces = type(module.SoundPiecesByFileName) == "table" and module.SoundPiecesByFileName[file] or nil
        local times = type(module.WordTimesByFileName) == "table" and module.WordTimesByFileName[file] or nil
        return { path = "Interface\\AddOns\\" .. name .. "\\" .. folder .. file .. ".ogg",
            length = tonumber(module.SoundLengthLookupByFileName[file]), pieces = pieces, timings = times }
    end
    -- The speaker's own voice for the line: quest tables are [line][npc], gossip tables [npc][line].
    local npc = type(entry.portrait) == "table" and tonumber(entry.portrait.creatureID)
    if npc then
        for _, module in ipairs(packs) do
            local quests, gossip = module.QuestFileLookupByNPCID, module.GossipFileLookupByNPCID
            local file = type(quests) == "table" and type(quests[stem]) == "table" and quests[stem][npc]
            file = file or (type(gossip) == "table" and type(gossip[npc]) == "table" and gossip[npc][stem])
            if type(file) == "string" then
                for _, holder in ipairs(packs) do
                    if HasFile(holder, file) then return From(holder, file) end
                end
            end
        end
    end
    for _, module in ipairs(packs) do
        if HasFile(module, stem) then return From(module, stem) end
    end
    local found, holder
    local prefix = stem .. "-"
    for _, module in ipairs(packs) do
        local lengths = type(module.SoundLengthLookupByFileName) == "table" and module.SoundLengthLookupByFileName or {}
        for file in pairs(lengths) do
            if type(file) == "string" and file:sub(1, #prefix) == prefix then
                if found and found ~= file then return end  -- more than one voice: no guess
                found, holder = file, module
            end
        end
    end
    if found then return From(holder, found) end
end

local FINDERS = { places = PlacesRecording, readables = ReadablesRecording,
    quests = QuestRecording, gossip = QuestRecording, chatter = QuestRecording }

--- Where a line's recording is now, written back into the line: its path, its pieces, its length
--- and its word times. Nothing changes when the part that made it is not installed or no longer
--- has the line (it then plays, or fails, as saved). True when the path moved.
function PL:UpdateRecording(entry)
    local find = entry and FINDERS[entry.source]
    if not find then return false end
    local ok, now = pcall(find, entry)
    if not ok or type(now) ~= "table" or type(now.path) ~= "string" then return false end
    local moved = now.path ~= entry.path
    entry.path = now.path
    entry.pieces = Copy(now.pieces)
    if now.length and now.length > 0 then entry.length = now.length end
    entry.timings = Copy(now.timings)
    return moved
end

-- The clip Spoken's queue plays for an entry: the recording and how Spoken showed it.
function PL:MakeClip(entry)
    self:UpdateRecording(entry)
    return {
        key = "playlist:" .. entry.id,
        playlistId = entry.id,
        path = entry.path,
        pieces = Copy(entry.pieces),
        length = entry.length,
        priority = "normal",
        present = {
            header = entry.header,
            label = entry.label,
            transcript = entry.transcript,
            timings = Copy(entry.timings),
            bullet = entry.bullet,
            tint = Copy(entry.tint),
            font = entry.font,
            portrait = Copy(entry.portrait),
        },
    }
end

local function Refused(why)
    if why == "missing" then
        Say("that line's recording is not installed any more. Its Spoken voice pack may have changed or been removed.")
    elseif why and why ~= "duplicate" then
        Say("Spoken would not play that line (%s).", tostring(why))
    end
end

--- The playlist a replay was started from: a zone's key, PL.ALL_ZONES, or nil for the one list
--- (folders off). Set by every play; PL:PlayingPlaylist reads it while a replay is on.
PL.playing = nil

function PL:Play(id)
    local entry = self:Get(id)
    if not entry then return end
    self.selected = id
    self.playing = self:Grouped() and self:FolderKey(entry) or nil
    if not self.source then return self.Fallback:Play(entry) end
    -- A line of ours waiting to resume is taken away, so the click plays what was clicked.
    self.source:StopAll()
    local ok, why = self.source:PlayNow(self:MakeClip(entry))
    if not ok then Refused(why) end
    self:Changed("playback")
end

--- Plays `list` (entries) in order: the first now, the rest queued behind it. `playlist` names
--- what is being played (PL.playing).
function PL:PlayList(list, playlist)
    local first = list[1]
    if not first then return end
    self.playing = playlist
    if not self.source then return self.Fallback:PlayList(list) end
    self.source:StopAll()
    local ok, why = self.source:PlayNow(self:MakeClip(first))
    if not ok then return Refused(why) end
    for i = 2, #list do
        self.source:Enqueue(self:MakeClip(list[i]), true)
    end
    self:Changed("playback")
end

--- Plays from `id` (the selected line, or the first) to the end. With folders on, that is to
--- the end of the line's folder; with no line given, every folder in the order shown.
function PL:PlayFrom(id)
    local list, playlist = {}, nil
    if self:Grouped() then
        local entry = id and self:Get(id)
        if entry then
            local key, started = self:FolderKey(entry), false
            playlist = key
            for _, e in ipairs(self:FolderEntries(key)) do
                if e == entry then started = true end
                if started then list[#list + 1] = e end
            end
        else
            for _, folder in ipairs(self:Folders()) do
                for _, e in ipairs(folder.entries) do list[#list + 1] = e end
            end
            playlist = self.ALL_ZONES
        end
    else
        local start = (id and self:IndexOf(id)) or 1
        for i = start, #self.entries do list[#list + 1] = self.entries[i] end
    end
    self:PlayList(list, playlist)
end

--- Plays every line in a folder, in order.
function PL:PlayFolder(key)
    self.selected = nil
    self:PlayList(self:FolderEntries(key), key)
end

--- The playlist being played, while a replay of ours is on: its key (a zone's, or PL.ALL_ZONES)
--- and its name. Nil when nothing of ours plays, or with folders off (there is one list).
function PL:PlayingPlaylist()
    if not self:Grouped() or not self.playing or not self:IsReplaying() then return nil end
    if self.playing == self.ALL_ZONES then return self.ALL_ZONES, self.ALL_ZONES_NAME end
    return self.playing, self:FolderName(self.playing)
end

function PL:Stop()
    if self.source then
        local wasPaused = Spoken:IsPaused()
        local head = Spoken:GetNowPlaying()
        self.source:StopAll()
        -- A pause of our own line is ours to lift; Spoken's other lines go on.
        if wasPaused and head and head.playlistId and Spoken:IsPaused() then Spoken:Resume() end
    else
        self.Fallback:Stop()
    end
    self:Changed("playback")
end

--- Pause or resume whatever Spoken is reading. The game cannot seek, so a resumed line starts
--- again from its beginning (or its sentence, where the pack keeps sentences).
function PL:TogglePause()
    if not self.source then return self.Fallback:Stop() end
    if Spoken:IsPaused() then Spoken:Resume() elseif Spoken:GetNowPlaying() then Spoken:Pause() end
    self:Changed("playback")
end

function PL:CanPause()
    if not self.source then return false end
    return Spoken:GetNowPlaying() ~= nil
end

function PL:IsPaused()
    return self.source ~= nil and Spoken:IsPaused() and Spoken:GetNowPlaying() ~= nil
end

--- The entry being heard: a replay of ours, or a line Spoken is reading live that was just kept.
function PL:NowPlayingId()
    if not self.source then return self.Fallback.playingId end
    local clip = Spoken:GetNowPlaying()
    if not clip then return nil end
    return clip.playlistId or liveEntry[clip]
end

function PL:IsReplaying()
    if not self.source then return self.Fallback.playingId ~= nil end
    local clip = Spoken:GetNowPlaying()
    if clip and clip.playlistId then return true end
    for _, queued in ipairs(Spoken.GetQueue and Spoken:GetQueue() or {}) do
        if queued.playlistId then return true end
    end
    return false
end

function PL:NowPlayingClip()
    if not self.source then
        local e = self.Fallback.playingId and self:Get(self.Fallback.playingId)
        return e and self:MakeClip(e)
    end
    return Spoken:GetNowPlaying()
end

--------------------------------------------------------------------------------
-- Fallback: a Spoken too old to take a source. Plays the files directly, one at a time.
--------------------------------------------------------------------------------

local Fallback = { queue = {} }
PL.Fallback = Fallback

function Fallback:StopSound()
    if self.timer then self.timer:Cancel(); self.timer = nil end
    if self.handle then StopSound(self.handle, 300); self.handle = nil end
end

function Fallback:Stop()
    self:StopSound()
    wipe(self.queue)
    self.playingId = nil
    PL:Changed("playback")
end

local function PieceList(pieces)
    if type(pieces) == "string" then
        local list = {}
        for n in pieces:gmatch("%S+") do list[#list + 1] = tonumber(n) end
        pieces = list
    end
    if type(pieces) == "table" and #pieces >= 2 then return pieces end
end

function Fallback:PlayEntry(entry)
    PL:UpdateRecording(entry)
    self:StopSound()
    self.playingId = entry.id
    local pieces = PieceList(entry.pieces)
    local function Done()
        self.timer, self.handle = nil, nil
        local nextEntry = table.remove(self.queue, 1)
        if nextEntry then
            C_Timer.After(0.5, function() if self.playingId == entry.id then self:PlayEntry(nextEntry) end end)
        else
            self.playingId = nil
        end
        PL:Changed("playback")
    end
    if pieces then
        local base, ext = entry.path:match("^(.*)%.(%w+)$")
        local function Piece(i)
            if i > #pieces then return Done() end
            local ok, handle = PlaySoundFile(("%s\\%02d.%s"):format(base or entry.path, i, ext or "ogg"), "Dialog")
            if not ok then return Done() end
            self.handle = handle
            self.timer = C_Timer.NewTimer(pieces[i], function() Piece(i + 1) end)
        end
        Piece(1)
    else
        local ok, handle = PlaySoundFile(entry.path, "Dialog")
        if not ok then Say("The game could not play that file."); return Done() end
        self.handle = handle
        self.timer = C_Timer.NewTimer(entry.length or 5, Done)
    end
    PL:Changed("playback")
end

function Fallback:Play(entry)
    wipe(self.queue)
    self:PlayEntry(entry)
end

function Fallback:PlayList(list)
    wipe(self.queue)
    for i = 2, #list do self.queue[#self.queue + 1] = list[i] end
    self:PlayEntry(list[1])
end

--------------------------------------------------------------------------------
-- Joining Spoken
--------------------------------------------------------------------------------

function PL:Connect()
    if not (_G.Spoken and Spoken.IsCompatible and Spoken:IsCompatible(1) and Spoken.RegisterCallback) then
        Say("needs Spoken (3.x or later) to be installed and enabled.")
        return
    end

    if Spoken.RegisterSource then
        local existing = Spoken.GetSource and Spoken:GetSource(SOURCE_KEY)
        if existing then
            self.source = existing
        else
            local ok, source = pcall(Spoken.RegisterSource, Spoken, SOURCE_KEY, {
                title = "Playlist",
                addon = ADDON,
                icon = self.MEDIA .. "Logo",
                about = "Replays the lines you have heard, from the Playlist window (/spl).",
                order = 90,
                queueLimit = nil,
            })
            if ok then self.source = source end
        end
    end

    Spoken:RegisterCallback("CLIP_STARTED", function(clip) PL:Record(clip) ; PL:Changed("playback") end)
    Spoken:RegisterCallback("CLIP_STOPPED", function() PL:Changed("playback") end)
    Spoken:RegisterCallback("AUDIO_CHANGED", function() PL:Changed("playback") end)
    Spoken:RegisterCallback("QUEUE_EMPTY", function() PL:Changed("playback") end)
    -- Before the line starts and before Spoken's player lays out its buttons for it.
    pcall(Spoken.RegisterCallback, Spoken, "CLIP_QUEUED", function(clip) PL:OfferButton(clip) end)
    pcall(self.HookSubtitle, self)

    if Spoken.Minimap and Spoken.Minimap.AddEntry and self.source then
        pcall(Spoken.Minimap.AddEntry, Spoken.Minimap, SOURCE_KEY, {
            id = "window", text = "Playlist", order = 1,
            onClick = function() PL:Toggle() end,
        })
    end
end

--------------------------------------------------------------------------------
-- A Playlist button in Spoken's own player
--------------------------------------------------------------------------------

-- Spoken's player shows, beside its Stop and Skip, the buttons the speaking clip brings in
-- `clip.present.actions` (module tier: Spoken's UI/Actions.lua). Every part of Spoken gives its
-- clips one shared list (its Report button), so ours is added to that list the first time a clip
-- of the part is queued. There is no call for this, so it is all guarded: if a Spoken update
-- changes the shape, the button is simply not there.
local OPEN_ACTION = {
    id = "playlist",
    icon = PL.MEDIA .. "Button",
    label = "Playlist",
    -- No `anchor`: the windows put it in their row of buttons. The subtitle style shows only one
    -- action, the first anchored "topright" (Report), so it gets a button of its own below.
    visible = function() return PL.settings ~= nil and PL.settings.spokenButton ~= false end,
    tooltip = function(tooltip)
        tooltip:SetText("Playlist")
        tooltip:AddLine("Show or hide the lines you have heard.", 0.8, 0.8, 0.8)
    end,
    onClick = function() PL:Toggle() end,
}
PL.OPEN_ACTION = OPEN_ACTION
local SOLO_ACTIONS = { OPEN_ACTION }

function PL:OfferButton(clip)
    if type(clip) ~= "table" or clip.textOnly then return end
    local present = clip.present
    if type(present) ~= "table" then return end
    local actions = present.actions
    if actions == nil then
        present.actions = SOLO_ACTIONS
    elseif type(actions) == "table" then
        for _, action in ipairs(actions) do
            if action == OPEN_ACTION then return end
        end
        actions[#actions + 1] = OPEN_ACTION
    end
end

-- The subtitle style (Spoken's default) is not a window and does not draw a clip's actions: it
-- has a fixed row of round buttons under the words -- move, previous, pause, stop, skip, stop
-- all, Report -- laid out by Subtitle:LayOutControls. Spoken keeps its code in the global table
-- SpokenEnv, so that one function is hooked (after it runs, never instead of it) and a button of
-- Spoken's own make is added to the end of the row. This is Spoken's internals, the least stable
-- thing this add-on touches: every step is checked, and on any surprise there is just no button.
function PL:HookSubtitle()
    if self.subtitleHooked then return end
    local env = rawget(_G, "SpokenEnv")
    local subtitle = type(env) == "table" and env.Subtitle
    local actions = type(env) == "table" and env.Actions
    if type(subtitle) ~= "table" or type(subtitle.LayOutControls) ~= "function"
        or type(actions) ~= "table" or type(actions.RoundButton) ~= "function"
        or type(hooksecurefunc) ~= "function" then
        return
    end
    self.subtitleHooked = true
    self.subtitle = subtitle
    hooksecurefunc(subtitle, "LayOutControls", function(sub)
        local ok, err = pcall(PL.PlaceSubtitleButton, PL, sub, actions)
        if not ok then PL.subtitleError = err end
    end)
end

function PL:PlaceSubtitleButton(sub, actions)
    local controls = sub.controls
    if type(controls) ~= "table" or not controls.GetWidth then return end
    local button = self.subtitleButton
    if not button or button:GetParent() ~= controls then
        button = actions.RoundButton(controls)
        if not button or not button.glyph then return end
        button.glyph:SetTexture(OPEN_ACTION.icon)
        button:SetScript("OnClick", function() PL:Toggle() end)
        -- Hooked, not set: the round button's own hover (it brightens the glyph) stays.
        button:HookScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            OPEN_ACTION.tooltip(GameTooltip)
            GameTooltip:Show()
        end)
        button:HookScript("OnLeave", function() GameTooltip:Hide() end)
        self.subtitleButton = button
    end
    -- Not on the sample the settings show while the subtitle is being placed: Spoken leaves the
    -- playback buttons off it too.
    if not OPEN_ACTION.visible() or sub.sample then
        button:Hide()
        return
    end
    -- The row has just been laid out left to right and sized to its buttons: ours goes after
    -- the last, and the row grows by one. Fit then widens the subtitle to the row if it must.
    local gap = tonumber(actions.ROUND_GAP) or 4
    local width = controls:GetWidth() or 0
    button:ClearAllPoints()
    button:SetPoint("LEFT", controls, "LEFT", width + gap, 0)
    button:Show()
    controls:SetWidth(width + gap + button:GetWidth())
    if type(sub.Fit) == "function" then sub:Fit() end
end

--- Lay Spoken's subtitle row out again, after the button's setting changes.
function PL:RefreshSubtitleButton()
    local sub = self.subtitle
    if sub and sub.controls then pcall(sub.LayOutControls, sub) end
end

--------------------------------------------------------------------------------
-- Minimap button
--------------------------------------------------------------------------------

local MINIMAP_NAME = "SpokenPlaylist"

--- Our own minimap button, made with the LibDataBroker and LibDBIcon that Spoken embeds (the same
--- two Spoken's button uses), so it behaves like every other add-on's button: it can be dragged
--- round the minimap, shows in the add-on compartment, and button collectors pick it up.
function PL:SetupMinimapButton()
    if self.minimapObject then return end
    local LibStub = _G.LibStub
    if type(LibStub) ~= "table" then return end
    local ok, broker, icon = pcall(function()
        return LibStub("LibDataBroker-1.1", true), LibStub("LibDBIcon-1.0", true)
    end)
    if not ok or not broker or not icon then return end

    local db = self.db.minimap
    -- Seeded once, so the button does not start underneath Spoken's own (at 204).
    if db.minimapPos == nil then db.minimapPos = 228 end
    db.hide = not self.settings.minimapButton

    local made, object = pcall(broker.NewDataObject, broker, MINIMAP_NAME, {
        type = "launcher",
        text = "Spoken: Playlist",
        icon = self.MEDIA .. "Logo",
        OnClick = function(_, mouseButton)
            if mouseButton == "RightButton" then
                PL:OpenSettings()
            else
                PL:Toggle()
            end
        end,
        OnTooltipShow = function(tooltip)
            tooltip:SetText("|cffb48cffSpoken|r |cff6cb8ffPlaylist|r")
            local n = PL:Count()
            tooltip:AddLine(n == 1 and "1 line" or (n .. " lines"), 1, 1, 1)
            tooltip:AddLine("Left-click: show or hide", 0.7, 0.7, 0.7)
            tooltip:AddLine("Right-click: settings", 0.7, 0.7, 0.7)
        end,
    })
    if not made or not object then return end
    if not pcall(icon.Register, icon, MINIMAP_NAME, object, db) then return end
    self.minimapObject = object
    self.minimapIcon = icon
end

--- Shows or hides the button to match the "Minimap button" setting.
function PL:UpdateMinimapButton()
    if not self.minimapObject then self:SetupMinimapButton() end
    local icon = self.minimapIcon
    if not icon then return end
    self.db.minimap.hide = not self.settings.minimapButton
    if self.settings.minimapButton then
        pcall(icon.Show, icon, MINIMAP_NAME)
    else
        pcall(icon.Hide, icon, MINIMAP_NAME)
    end
end

--- The parts of Spoken that read lines, for the window's "Keep lines from" settings.
function PL:SpokenParts()
    local parts = {}
    if _G.Spoken and Spoken.IterateSources then
        for key, source in Spoken:IterateSources() do
            if key ~= SOURCE_KEY then
                parts[#parts + 1] = { key = key, title = (type(source.title) == "string" and source.title) or key }
            end
        end
    end
    return parts
end

--------------------------------------------------------------------------------
-- Window hooks (UI.lua fills these in), slash command and key bindings
--------------------------------------------------------------------------------

function PL:Toggle() if ns.UI then ns.UI:Toggle() end end
function PL:Show() if ns.UI then ns.UI:Show() end end

_G.BINDING_HEADER_SPOKENPLAYLIST = "Spoken: Playlist"
_G.BINDING_NAME_SPOKENPLAYLIST_TOGGLE = "Show/hide the playlist"
_G.BINDING_NAME_SPOKENPLAYLIST_PAUSE = "Pause/resume"
_G.BINDING_NAME_SPOKENPLAYLIST_LAST = "Replay the last line"
-- The same three, for the settings page: the binding (Bindings.xml) and what to call it.
PL.BINDINGS = {
    { "SPOKENPLAYLIST_TOGGLE", _G.BINDING_NAME_SPOKENPLAYLIST_TOGGLE },
    { "SPOKENPLAYLIST_PAUSE", _G.BINDING_NAME_SPOKENPLAYLIST_PAUSE },
    { "SPOKENPLAYLIST_LAST", _G.BINDING_NAME_SPOKENPLAYLIST_LAST },
}

function PL:ReplayLast()
    local newest
    for _, e in ipairs(self.entries) do
        if not newest or e.id > newest.id then newest = e end
    end
    if newest then self:Play(newest.id) end
end

SLASH_SPOKENPLAYLIST1 = "/spl"
SLASH_SPOKENPLAYLIST2 = "/spokenplaylist"
SlashCmdList.SPOKENPLAYLIST = function(msg)
    local cmd = (msg or ""):lower():match("^%s*(%S*)")
    if cmd == "" or cmd == "show" or cmd == "toggle" then
        PL:Toggle()
    elseif cmd == "play" then
        PL:PlayFrom(PL.selected)
    elseif cmd == "last" then
        PL:ReplayLast()
    elseif cmd == "pause" then
        PL:TogglePause()
    elseif cmd == "stop" then
        PL:Stop()
    elseif cmd == "clear" then
        PL:Clear(); Say("cleared.")
    elseif cmd == "options" or cmd == "settings" then
        PL:OpenSettings()
    elseif cmd == "reset" then
        if ns.UI then ns.UI:ResetPosition() end
    elseif cmd == "minimap" then
        PL:SetSetting("minimapButton", not PL.settings.minimapButton)
        Say(PL.settings.minimapButton and "minimap button shown." or "minimap button hidden.")
    else
        Say("/spl — show or hide · /spl play · last · pause · stop · clear · options · minimap · reset")
    end
end

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_LOGIN")
-- A new zone: the folder of the zone left closes and the new one opens (where the player has not
-- opened or closed them by hand).
events:RegisterEvent("ZONE_CHANGED_NEW_AREA")
events:SetScript("OnEvent", function(self, event, name)
    if event == "ZONE_CHANGED_NEW_AREA" then
        if PL.db then
            pcall(PL.BackfillZones, PL)
            if PL:Grouped() then PL:Changed("folders") end
        end
        return
    end
    if event == "PLAYER_LOGIN" then
        -- Every add-on has loaded, so every part of Spoken is there to list on the page, and it
        -- is still before Spoken registers the parts' pages together on entering the world.
        if PL.db and ns.Options then ns.Options:Setup() end
        -- Every add-on is loaded (Spoken Quests' compendium among them) and the map names are
        -- there: zones for the lines kept before there were zones.
        if PL.db then pcall(PL.BackfillZones, PL) end
        return
    end
    if name ~= ADDON then return end
    self:UnregisterEvent("ADDON_LOADED")
    PL:InitDB()
    PL:Connect()
    if ns.UI then ns.UI:Init() end
    PL:SetupMinimapButton()
end)
