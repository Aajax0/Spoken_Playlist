import os
import sys
from lupa import lua51

repo = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
lua = lua51.LuaRuntime(unpack_returned_tuples=True)
src = {n: open(f"{repo}/{n}", encoding="utf-8").read() for n in ("Core.lua", "UI.lua")}
lua.globals().CORE = src["Core.lua"]
lua.globals().UISRC = src["UI.lua"]

out = lua.execute(r'''
local results = {}
local function check(name, cond) results[#results+1] = (cond and "ok   " or "FAIL ") .. name end

-- syntax
local core, e1 = loadstring(CORE, "Core.lua")
local ui, e2 = loadstring(UISRC, "UI.lua")
check("Core.lua compiles " .. tostring(e1 or ""), core)
check("UI.lua compiles " .. tostring(e2 or ""), ui)

-- minimal WoW stubs: enough to load Core.lua and fire ADDON_LOADED
local frames = {}
local function Frame()
    local f = { scripts = {} }
    return setmetatable(f, { __index = function(t, k)
        if k == "SetScript" then return function(self, n, fn) self.scripts[n] = fn end end
        return function() end
    end })
end
function CreateFrame() local f = Frame(); frames[#frames+1] = f; return f end
SlashCmdList = {}
function geterrorhandler() return function(e) error(e, 0) end end
function GetTime() return 0 end
function time() return 0 end
C_Timer = { After = function() end, NewTicker = function() return { Cancel = function() end } end }
local printed = {}
function print(...) printed[#printed+1] = table.concat({...}, " ") end

-- Spoken mock
HANDLERS = {}
local sources = {}
Spoken = {
    IsCompatible = function() return true end,
    RegisterCallback = function(_, event, fn) HANDLERS[event] = fn end,
    GetSource = function(_, k) return sources[k] end,
    RegisterSource = function(_, k, info) sources[k] = { key = k, title = info.title }; return sources[k] end,
    IterateSources = function() return pairs(sources) end,
    GetNowPlaying = function() end, IsPaused = function() return false end,
    Minimap = { AddEntry = function() end },
}

-- LibStub mock with LibDataBroker + LibDBIcon
local registered, shown, hidden = nil, 0, 0
local libs = {
    ["LibDataBroker-1.1"] = { NewDataObject = function(self, name, obj) obj.name = name; return obj end },
    ["LibDBIcon-1.0"] = {
        Register = function(self, name, obj, db) registered = { name = name, obj = obj, db = db } end,
        Show = function(self, name) shown = shown + 1 end,
        Hide = function(self, name) hidden = hidden + 1 end,
    },
}
LibStub = setmetatable({}, { __call = function(_, name) return libs[name] end })

local ns = {}
local toggled, shownWin, settingsOpen = 0, 0, 0
ns.UI = { Init = function() end, Toggle = function() toggled = toggled + 1 end,
          Show = function() shownWin = shownWin + 1 end,
          ShowSettings = function(_, v) settingsOpen = settingsOpen + 1 end }
core("Spoken_Playlist", ns)
local PL = ns.PL

for _, f in ipairs(frames) do
    if f.scripts.OnEvent then f.scripts.OnEvent(f, "ADDON_LOADED", "Spoken_Playlist") end
end

check("button registered with LibDBIcon", registered and registered.name == "SpokenPlaylist")
check("default: setting on, not hidden", PL.settings.minimapButton == true and registered.db.hide == false)
check("position seeded and saved in SpokenPlaylistDB.minimap",
    registered.db.minimapPos == 228 and SpokenPlaylistDB.minimap == registered.db)
check("launcher with our icon", registered.obj.type == "launcher" and registered.obj.icon:find("Spoken_Playlist\\Media\\Logo", 1, true))

registered.obj.OnClick(nil, "LeftButton")
check("left-click toggles the window", toggled == 1)
registered.obj.OnClick(nil, "RightButton")
check("right-click opens settings", shownWin == 1 and settingsOpen == 1)

local lines = {}
registered.obj.OnTooltipShow({ SetText = function(_, t) lines[#lines+1] = t end, AddLine = function(_, t) lines[#lines+1] = t end })
check("tooltip: " .. table.concat(lines, " | "), #lines == 4 and lines[2] == "0 lines")

PL:SetSetting("minimapButton", false)
check("setting off hides it", hidden == 1 and registered.db.hide == true)
PL:SetSetting("minimapButton", true)
check("setting on shows it", shown == 1 and registered.db.hide == false)
SlashCmdList.SPOKENPLAYLIST("minimap")
check("/spl minimap toggles: " .. tostring(printed[#printed]), hidden == 2 and PL.settings.minimapButton == false)

-- the button in Spoken's player
local queued = HANDLERS.CLIP_QUEUED
check("listens for CLIP_QUEUED", type(queued) == "function")
local REPORT = { id = "report", anchor = "topright", icon = "bug" }
local SHARED = { REPORT }
local a = { key = "q1", path = "x", length = 3, source = { key = "quests" }, present = { actions = SHARED } }
local b = { key = "q2", path = "y", length = 3, source = { key = "quests" }, present = { actions = SHARED } }
queued(a); queued(b); queued(a)
check("added once to a part's shared list, after Report", #SHARED == 2 and SHARED[1] == REPORT and SHARED[2] == PL.OPEN_ACTION)
local c = { key = "p1", path = "z", length = 3, present = {} }
queued(c)
check("clip with no actions gets ours", c.present.actions and c.present.actions[1] == PL.OPEN_ACTION and #c.present.actions == 1)
local d1, d2 = { key = "n1" }, { key = "t1", textOnly = true, present = {} }
check("no present / text-only / junk: left alone, no error",
    pcall(function() queued(d1); queued(d2); queued(nil); queued({ present = { actions = "odd" } }) end)
    and d1.present == nil and d2.present.actions == nil)
local act = PL.OPEN_ACTION
check("action shape Spoken's player expects", act.id == "playlist" and act.icon:find("Media\\Button", 1, true)
    and type(act.onClick) == "function" and type(act.tooltip) == "function" and type(act.visible) == "function")
local before = toggled
act.onClick(a)
check("click toggles the window", toggled == before + 1)
check("visible by default", act.visible() == true)
PL:SetSetting("spokenButton", false)
check("setting off hides it", act.visible() == false)
PL:SetSetting("spokenButton", true)
local tip = {}
act.tooltip({ SetText = function(_, t) tip[#tip+1] = t end, AddLine = function(_, t) tip[#tip+1] = t end })
check("tooltip: " .. table.concat(tip, " | "), #tip == 2)
-- recording a clip that carries our action still saves plain data only
HANDLERS.CLIP_STARTED(a)
local saved1 = PL.entries[#PL.entries]
check("recorded entry holds no actions", saved1 and saved1.key == "q1" and saved1.actions == nil)

-- saved 'hidden' is respected on next login
local saved = SpokenPlaylistDB
registered = nil
frames = {}
local ns2 = { UI = ns.UI }
core("Spoken_Playlist", ns2)
for _, f in ipairs(frames) do
    if f.scripts.OnEvent then f.scripts.OnEvent(f, "ADDON_LOADED", "Spoken_Playlist") end
end
check("hidden state survives a reload", registered and registered.db.hide == true and SpokenPlaylistDB == saved)

-- no libraries at all: must not error
LibStub = nil
SpokenPlaylistDB = nil
frames = {}
local ns3 = { UI = ns.UI }
core("Spoken_Playlist", ns3)
local ok, err = pcall(function()
    for _, f in ipairs(frames) do
        if f.scripts.OnEvent then f.scripts.OnEvent(f, "ADDON_LOADED", "Spoken_Playlist") end
    end
    ns3.PL:SetSetting("minimapButton", false)
end)
check("no LibStub: loads and toggles without error " .. tostring(err or ""), ok and ns3.PL.minimapObject == nil)

return table.concat(results, "\n")
''')
print(out)
sys.exit(1 if 'FAIL' in out else 0)
