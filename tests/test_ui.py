import os
import sys
from lupa import lua51

repo = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
lua = lua51.LuaRuntime(unpack_returned_tuples=True)
lua.globals().CORE = open(f"{repo}/Core.lua", encoding="utf-8").read()
lua.globals().UISRC = open(f"{repo}/UI.lua", encoding="utf-8").read()
lua.globals().OPTSRC = open(f"{repo}/Options.lua", encoding="utf-8").read()

out = lua.execute(r'''
local results = {}
local function check(name, cond) results[#results+1] = (cond and "ok   " or "FAIL ") .. name end

-- Generic frame stub: every method exists; the ones the code reads from return something sane.
local created, colours = 0, {}
local function Obj(kind, name, parent)
    local o = { kind = kind, name = name, parent = parent, scripts = {}, shown = true, enabled = true, level = parent and (parent.level + 1) or 1 }
    created = created + 1
    local m = {}
    function m.SetScript(self, n, fn) self.scripts[n] = fn end
    function m.HookScript() end
    function m.GetScript(self, n) return self.scripts[n] end
    function m.Show(self) local was = self.shown; self.shown = true; if not was and self.scripts.OnShow then self.scripts.OnShow(self) end end
    function m.Hide(self) local was = self.shown; self.shown = false; if was and self.scripts.OnHide then self.scripts.OnHide(self) end end
    function m.SetShown(self, v) if v then m.Show(self) else m.Hide(self) end end
    function m.IsShown(self) return self.shown end
    function m.IsVisible(self) return self.shown end
    function m.SetEnabled(self, v) self.enabled = v and true or false end
    function m.Enable(self) self.enabled = true end
    function m.Disable(self) self.enabled = false end
    function m.IsEnabled(self) return self.enabled end
    function m.IsMouseOver() return false end
    function m.GetWidth(self) return rawget(self, "w") or 360 end
    function m.GetHeight(self) return rawget(self, "h") or 400 end
    function m.SetSize(self, w, h) self.w, self.h = w, h end
    function m.SetWidth(self, w) self.w = w end
    function m.SetHeight(self, h) self.h = h end
    function m.GetTop() return 600 end
    function m.GetEffectiveScale() return 1 end
    function m.GetFrameLevel(self) return self.level end
    function m.SetFrameLevel(self, l) self.level = l end
    function m.GetName(self) return rawget(self, "name") end
    function m.GetParent(self) return rawget(self, "parent") end
    function m.SetParent(self, p) self.parent = p end
    function m.GetPoint() return "CENTER", nil, "CENTER", 0, 0 end
    function m.GetStringWidth() return 40 end
    function m.SetText(self, t) self.text = t end
    function m.GetText(self) return rawget(self, "text") end
    function m.GetValue(self) return rawget(self, "value") or 0 end
    function m.SetValue(self, v) self.value = v; if self.scripts.OnValueChanged then self.scripts.OnValueChanged(self, v) end end
    function m.GetVerticalScroll() return 0 end
    function m.CreateTexture(self) local t = Obj("Texture", nil, self); self.lastTexture = t; return t end
    function m.CreateFontString(self) return Obj("FontString", nil, self) end
    function m.GetThumbTexture(self) if not rawget(self, "thumbTex") then self.thumbTex = Obj("Texture", nil, self) end; return rawget(self, "thumbTex") end
    local function colour(self, r, g, b, a)
        assert(type(r) == "number" and type(g) == "number" and type(b) == "number", "colour needs numbers")
        self.colour = { r, g, b, a }
    end
    m.SetColorTexture, m.SetVertexColor, m.SetTextColor, m.SetBackdropColor, m.SetShadowColor = colour, colour, colour, colour, colour
    function m.SetBackdropBorderColor(self, r, g, b) self.edgeColour = { r, g, b } end
    function m.SetAlpha(self, a) self.alpha = a end
    function m.SetGradient(self, dir, from, to) self.gradient = { dir, from, to } end
    function m.SetTexture(self, path) self.texture = path; return TEXTURE_LOADS end
    if kind == "Backdrop" then function m.SetBackdrop(self, t) self.backdrop = t end end
    return setmetatable(o, { __index = function(t, k)
        if m[k] then return m[k] end
        if k == "SetBackdrop" or k == "SetResizeBounds" then return nil end
        -- Only method names (capitalised) exist on a frame; a missing field is nil, as in game.
        if type(k) == "string" and k:match("^%u") then return function() end end
        return nil
    end })
end
UIParent = Obj("Frame", "UIParent")
BackdropTemplateMixin = {}
local named = {}
function CreateFrame(kind, name, parent, template)
    local f = Obj(template == "BackdropTemplate" and "Backdrop" or kind, name, parent or UIParent)
    if template == "BackdropTemplate" then LAST_BACKDROP = f end
    f.SetMinResize = function() end
    if name then _G[name] = f; named[#named+1] = f end
    return f
end
GameTooltip = Obj("GameTooltip", "GameTooltip")
UISpecialFrames, StaticPopupDialogs, SlashCmdList = {}, {}, {}
YES, NO = "Yes", "No"
tinsert = table.insert
function CreateColor(r, g, b, a) return { r = r, g = g, b = b, a = a } end
function wipe(t) for k in pairs(t) do t[k] = nil end; return t end
function hooksecurefunc(t, name, fn)
    local original = t[name]
    t[name] = function(...) local r = { original(...) }; fn(...); return unpack(r) end
end
function geterrorhandler() return function(e) error(e, 0) end end
function GetTime() return 0 end
function time() return 1000 end
function IsShiftKeyDown() return false end
function IsMouseButtonDown() return false end
function GetCursorPosition() return 0, 0 end
function StaticPopup_Show() end
C_Timer = { After = function() end }
function print() end

HANDLERS = {}
local sources = {}
Spoken = {
    IsCompatible = function() return true end,
    RegisterCallback = function(_, e, fn) HANDLERS[e] = fn end,
    GetSource = function(_, k) return sources[k] end,
    RegisterSource = function(_, k, info) sources[k] = { key = k, title = info.title, PlayNow = function() end, Enqueue = function() end, StopAll = function() end }; return sources[k] end,
    IterateSources = function() return pairs(sources) end,
    GetNowPlaying = function() return NOW end, IsPaused = function() return false end,
    GetCaption = function() return { progress = 0.4 } end, GetQueue = function() return {} end,
    CreatePortrait = function() return Obj("Portrait") end,
    Minimap = { AddEntry = function() end },
}
sources.quests = { key = "quests", title = "Quests" }

-- Spoken's internals, as the subtitle style has them: a row of 24px buttons, 4 apart.
local fits, madeButtons = 0, 0
local subControls = Obj("Frame", nil, UIParent)
SpokenEnv = {
    Actions = {
        ROUND_GAP = 4,
        RoundButton = function(parent)
            madeButtons = madeButtons + 1
            local b = Obj("Button", nil, parent); b.w, b.h = 24, 24
            b.glyph = Obj("Texture", nil, b)
            b.SetPoint = function(self, point, rel, relPoint, x) self.x = x end
            b.HookScript = function(self, n, fn) self.scripts[n] = fn end
            return b
        end,
    },
    Subtitle = {
        controls = subControls, buttons = 6,
        LayOutControls = function(self) self.controls.w = self.buttons * 24 + (self.buttons - 1) * 4; self:Fit() end,
        Fit = function() fits = fits + 1 end,
    },
}

local ns = {}
local core = assert(loadstring(CORE, "Core.lua"))
local ui = assert(loadstring(UISRC, "UI.lua"))
core("Spoken_Playlist", ns)
ui("Spoken_Playlist", ns)
assert(loadstring(OPTSRC, "Options.lua"))("Spoken_Playlist", ns)
local PL, UI, Options = ns.PL, ns.UI, ns.Options
local events
for _, f in ipairs({}) do end

-- fire ADDON_LOADED on the events frame Core.lua made (it is not named, so find it by its script)
local loaded = false
local realCreate = CreateFrame
-- Core's frame was created before; walk every object is not possible, so init by hand as it does.
PL:InitDB(); PL:Connect(); UI:Init()
check("window built", UI.frame ~= nil and _G.SpokenPlaylistFrame == UI.frame)
check("default look is spoken", UI.theme == "spoken" and PL.settings.theme == "spoken")
do
    local edge = LAST_BACKDROP
    local bd = edge and rawget(edge, "backdrop")
    local paper = edge and rawget(edge, "lastTexture")
    check("spoken look: dialog border at 24, in bronze, like the small window Spoken has",
        bd and bd.edgeSize == 24 and bd.insets.left == 7 and bd.edgeFile:find("UI%-DialogBox%-Border")
        and edge.edgeColour and edge.edgeColour[1] == 0.95 and edge.edgeColour[3] == 0.35)
    check("spoken look: the parchment Spoken ships, over a plain paper colour",
        paper and paper.texture == [[Interface\AddOns\Spoken\Textures\MinimalParchment]] and paper:IsShown()
        and edge.colour and edge.colour[1] == 0.737)
    check("spoken look: dark ink, no text shadow", UI.THEMES.spoken.light == true and UI.THEMES.spoken.text[1] == 0.19)
    -- the paper file gone from a later Spoken: the plain colour is left, nothing else
    TEXTURE_LOADS = false
    UI:Rebuild()
    local gone = rawget(LAST_BACKDROP, "lastTexture")
    check("spoken look: a missing paper file is hidden, not drawn broken", gone and gone:IsShown() == false)
    TEXTURE_LOADS = nil
    UI:Rebuild()
    -- a look saved by an older version
    PL.settings.theme = "parchment"; UI:Rebuild()
    check("a look that no longer exists becomes the default, and is saved as it",
        UI.theme == "spoken" and PL.settings.theme == "spoken")
end

-- the button in the subtitle's row
local sub = SpokenEnv.Subtitle
sub:LayOutControls()
local sb = PL.subtitleButton
check("subtitle: button added at the end of the row " .. tostring(PL.subtitleError or ""),
    sb and sb:IsShown() and sb.x == 164 + 4 and subControls.w == 164 + 4 + 24 and sb:GetParent() == subControls)
check("subtitle: Spoken refits to the wider row", fits == 2)
sub:LayOutControls(); sub.buttons = 7; sub:LayOutControls()
check("subtitle: one button, re-placed each layout", madeButtons == 1 and sb.x == 192 + 4 and subControls.w == 192 + 4 + 24)
local shownBefore = UI.frame:IsShown()
sb.scripts.OnClick(sb)
check("subtitle: click toggles the playlist", UI.frame:IsShown() ~= shownBefore)
sb.scripts.OnClick(sb)
check("subtitle: tooltip", pcall(sb.scripts.OnEnter, sb) and pcall(sb.scripts.OnLeave, sb))
PL:SetSetting("spokenButton", false)
check("subtitle: setting off removes it and gives the room back", sb:IsShown() == false and subControls.w == 192)
PL:SetSetting("spokenButton", true)
check("subtitle: setting on brings it back", sb:IsShown() and subControls.w == 192 + 4 + 24)
sub.sample = true; sub:LayOutControls()
check("subtitle: not on the settings sample", sb:IsShown() == false and subControls.w == 192)
sub.sample = nil; sub:LayOutControls()
check("action for the windows has no corner anchor", PL.OPEN_ACTION.anchor == nil)
-- Spoken changes shape: nothing breaks
local broken = { controls = "odd", LayOutControls = function() end }
check("subtitle: odd internals are ignored", pcall(PL.PlaceSubtitleButton, PL, broken, SpokenEnv.Actions)
    and pcall(PL.PlaceSubtitleButton, PL, {}, SpokenEnv.Actions))

-- some lines, one playing
for i = 1, 30 do
    HANDLERS.CLIP_STARTED({ key = "q" .. i, path = "p" .. i, length = 5, source = sources.quests,
        present = { header = "NPC " .. i, label = "Quest " .. i, transcript = "Words " .. i } })
end
check("30 lines recorded", PL:Count() == 30)

local function Exercise(label)
    local ok, err = pcall(function()
        local f = UI.frame
        f:Show()
        UI:Refresh()
        NOW = { playlistId = PL.entries[2].id, present = { header = "NPC 2", label = "Quest 2" }, source = sources.playlist }
        PL.selected = PL.entries[3].id
        PL:Changed("playback")
        for _, row in ipairs(UI.rows) do
            if row.entryId then
                UI:PaintRow(row); UI:RowTooltip(row)
                row.scripts.OnEnter(row); row.scripts.OnLeave(row)
                for _, b in ipairs({ row.play, row.up, row.down, row.remove }) do b.scripts.OnEnter(b); b.scripts.OnLeave(b) end
            end
        end
        UI:UpdateProgress()
        UI:BeginDrag(UI.rows[1]); UI:UpdateDrag(); UI:EndDrag(false)
        UI:ShowSettings(true)
        for _, c in ipairs(UI.themeChecks) do c.scripts.OnEnter(c); c.scripts.OnLeave(c) end
        UI.clearBtn.scripts.OnEnter(UI.clearBtn); UI.clearBtn.scripts.OnLeave(UI.clearBtn)
        UI:ShowSettings(false)
        NOW = nil
        PL:Changed("playback")
    end)
    check(label .. ": draws, hovers, drags, settings " .. tostring(err or ""), ok)
end
Exercise("spoken")

check("four looks offered", #UI.THEME_ORDER == 4 and #UI.themeChecks == 4)
for _, key in ipairs({ "blizzard", "slate", "violet", "spoken" }) do
    local before = UI.frame
    UI:ShowSettings(true)
    local ok, err = pcall(PL.SetSetting, PL, "theme", key)
    check(key .. ": switching rebuilds the window " .. tostring(err or ""),
        ok and UI.frame ~= before and UI.theme == key and before:IsShown() == false
        and UI.frame:IsShown() and PL.db.window.shown == true and _G.SpokenPlaylistFrame == UI.frame)
    check(key .. ": settings stay open after the switch", UI.settingsShown == true)
    UI:ShowSettings(false)
    Exercise(key)
    local t = UI.THEMES[key]
    local title = UI.rows[1] and UI.rows[1].title:GetText() or ""
    check(key .. ": row text in the look's colour (" .. title:sub(1, 10) .. ")",
        title:sub(1, 10) == ("|cff%02x%02x%02x"):format(t.text[1]*255+0.5, t.text[2]*255+0.5, t.text[3]*255+0.5))
end

-- the picker: clicking a look's row selects it; clicking the chosen one keeps it
UI:ShowSettings(true)
local pick = UI.themeChecks[2]
pick.scripts.OnClick(pick)
check("clicking a look picks it", PL.settings.theme == "blizzard" and UI.theme == "blizzard")
local same = UI.frame
UI.themeChecks[2].scripts.OnClick(UI.themeChecks[2])
check("clicking the chosen look changes nothing", UI.theme == "blizzard" and UI.frame == same)

local n = 0
for _, name in ipairs(UISpecialFrames) do if name == "SpokenPlaylistFrame" then n = n + 1 end end
check("registered for Escape once", n == 1)

-- unknown look saved by a newer version: falls back
PL.settings.theme = "nope"
UI.theme = nil
check("unknown look falls back to spoken", UI:UseTheme(PL.settings.theme) == "spoken")

-- closed window stays closed through a switch
PL.settings.theme = "spoken"; UI:Rebuild()
UI.frame:Hide()
PL:SetSetting("theme", "slate")
check("a closed window stays closed when the look changes", UI.frame:IsShown() == false and PL.db.window.shown == false)

-- Background opacity, and the player strip set apart from the list.
PL.settings.theme = "spoken"; UI:Rebuild()
check("opacity: solid by default", PL.settings.opacity == 1 and UI.backEdge.colour[4] == 1 and UI.backEdge.paper.alpha == 1)
PL:SetSetting("opacity", 0.5)
check("opacity: the paper and the colour under it fade together, at once",
    UI.backEdge.colour[4] == 0.5 and UI.backEdge.paper.alpha == 0.5)
check("opacity: the player strip on paper keeps its own wash", UI.npBack.colour[4] == 0.30)
PL:SetSetting("theme", "slate")
check("opacity: kept through a change of look; a flat look fades its fill and its solid strip",
    math.abs(UI.backFill.colour[4] - 0.96 * 0.5) < 1e-9 and UI.npBack.colour[4] == 0.5 and UI.backEdge == nil)
PL:SetSetting("opacity", 0.01)
check("opacity: never fully invisible", math.abs(UI.backFill.colour[4] - 0.96 * 0.2) < 1e-9)
UI.frame:Show(); UI:ShowSettings(true)
PL:SetSetting("opacity", 0.8)
UI:ShowSettings(false); UI:ShowSettings(true)
check("opacity: the slider in the window shows the saved value without changing it",
    UI.opacitySlider:GetValue() == 80 and PL.settings.opacity == 0.8)
UI.opacitySlider:SetValue(43)
check("opacity: the slider in the window sets it in steps of 5%", PL.settings.opacity == 0.45)
UI:ShowSettings(false)
for _, key in ipairs(UI.THEME_ORDER) do
    PL:SetSetting("theme", key)
    local t = UI.THEMES[key]
    check(key .. ": player strip has its own colour and a line under it",
        t.divider ~= nil and UI.npBack.colour[1] == t.panel[1] and (t.panel[1] ~= t.bg[1] or t.panel[4] ~= t.bg[4]))
end
PL:SetSetting("opacity", 1); PL:SetSetting("theme", "spoken")

-- The page on Spoken's settings. SpokenLayout here records the rows it is asked for.
check("no SpokenLayout: no page, settings stay in the window", Options:Setup() == false and Options:Open() == false)
PL:Show(); PL:OpenSettings()
check("without a page, settings open inside the window", UI.settingsShown == true)
UI:ShowSettings(false)

local rows, byLabel = {}, {}
local function Row(kind, label, read, write)
    local r = { kind = kind, label = label, read = read, write = write }
    rows[#rows + 1] = r; byLabel[label] = r
    return r
end
local resetClick, contentHeight, page, pageOpens, opened = nil, nil, nil, true, 0
local layoutObj = {
    Intro = function() end,
    Section = function(_, text) Row("section", text) end,
    Checkbox = function(_, label, tip, read, write) return Row("check", label, read, write) end,
    Slider = function(_, label, lo, hi, step, read, write, apply, show)
        local r = Row("slider", label, read, write); r.lo, r.hi, r.step, r.show = lo, hi, step, show; return r
    end,
    Dropdown = function(_, label, tip, values, read, write, apply, describe)
        local r = Row("dropdown", label, read, write); r.values, r.describe = values, describe; return r
    end,
    Button = function(_, label, width, onClick) local r = Row("button", label); r.click = onClick; return r end,
    Key = function(_, label, read, set) local r = Row("key", label, read); r.set = set; return r end,
    Requires = function(_, row, applies) row.applies = applies end,
    Indent = function() end,
    Outdent = function() end,
    Defaults = function(_, onClick) resetClick = onClick end,
    Refresh = function() end,
    Height = function() return 500 end,
}
SpokenLayout = {
    Scroll = function() return { child = Obj("Frame"), SetContentHeight = function(_, h) contentHeight = h end } end,
    New = function() return layoutObj end,
    Confirm = function(question, accept, cancel, fn) CONFIRMS[#CONFIRMS + 1] = question; fn() end,
    Number = function(v) return tostring(v) end,
}
Spoken.AddSettingsPage = function(_, panel, name, order, layout, scroller)
    page = { panel = panel, name = name, order = order, Open = function() opened = opened + 1; return pageOpens end }
    return page
end
-- the game's key binding calls, as far as the page uses them
CONFIRMS = {}
local keys, savedSets, combat = { F5 = "TOGGLEMUSIC" }, 0, false
function GetBindingKey(action)
    local found = {}
    for key, bound in pairs(keys) do if bound == action then found[#found + 1] = key end end
    table.sort(found)
    return unpack(found)
end
function GetBindingAction(key) return keys[key] or "" end
function SetBinding(key, action) keys[key] = action; return true end
function SaveBindings() savedSets = savedSets + 1 end
function GetCurrentBindingSet() return 1 end
function GetBindingText(key) return "<" .. key .. ">" end
function InCombatLockdown() return combat end
UIErrorsFrame = Obj("Frame")
BINDING_NAME_TOGGLEMUSIC = "Toggle Music"
Options.tried = nil
PL.settings.theme = "spoken"; UI:Rebuild()
check("page built on Spoken's settings " .. tostring(Options.error or ""), Options:Setup() == true and page ~= nil)
check("a tab named Playlist, after Bosses and before Developer", page.name == "Playlist" and page.order > 5.5 and page.order < 6
    and page.panel.name == "Spoken Playlist" and contentHeight == 540)
local wanted = { "Look", "Background opacity", "Minimap button", "Button on Spoken's player", "Lines to keep", "No limit",
    "Add new lines at the top", "Keep one copy of a repeated line", "Follow new lines", "Quests",
    "Open the playlist", "Clear the playlist" }
local missing = {}
for _, label in ipairs(wanted) do if not byLabel[label] then missing[#missing + 1] = label end end
check("every setting has a row " .. table.concat(missing, ", "), #missing == 0)

for label, key in pairs({ ["Minimap button"] = "minimapButton", ["Button on Spoken's player"] = "spokenButton",
    ["No limit"] = "unlimited", ["Add new lines at the top"] = "newestOnTop",
    ["Keep one copy of a repeated line"] = "replaceRepeats", ["Follow new lines"] = "followNew" }) do
    local r = byLabel[label]
    local before = PL.settings[key]
    r.write(not before)
    local changed = PL.settings[key] == (not before) and r.read() == (not before)
    r.write(before)
    check("checkbox reads and writes: " .. label, changed and PL.settings[key] == before)
end

local look = byLabel["Look"]
check("look: the four looks, named", #look.values == 4 and look.describe("blizzard") == "Blizzard" and look.read() == "spoken")
look.write("violet")
check("look: picked on Spoken's page, the window follows", UI.theme == "violet" and look.read() == "violet")

local keep = byLabel["Lines to keep"]
check("lines to keep: No limit is the default", PL.settings.unlimited == true and keep.applies() == false)
-- a 1.0.0 save on the old default (100, limit on) moves to No limit; one the player changed does not
local live = SpokenPlaylistDB
SpokenPlaylistDB = { version = 1, entries = {}, settings = { unlimited = false, maxLines = 100 } }
PL:InitDB()
check("lines to keep: an untouched old limit of 100 becomes No limit", PL.settings.unlimited == true and SpokenPlaylistDB.version == 2)
SpokenPlaylistDB = { version = 1, entries = {}, settings = { unlimited = false, maxLines = 300 } }
PL:InitDB()
check("lines to keep: a limit the player chose stays", PL.settings.unlimited == false and PL.settings.maxLines == 300)
SpokenPlaylistDB = { version = 2, entries = {}, settings = { unlimited = false, maxLines = 100 } }
PL:InitDB()
check("lines to keep: once moved, turning the limit back on sticks", PL.settings.unlimited == false)
SpokenPlaylistDB = live
PL:InitDB()
byLabel["No limit"].write(false)
keep.write(50)
check("lines to keep: 10 to 1000 in tens, trims the list", keep.lo == 10 and keep.hi == 1000 and keep.step == 10
    and keep.read() == 50 and PL:Count() == 30 and keep.show(50) == "50")
keep.write(20)
check("lines to keep: lowering it removes the oldest", PL:Count() == 20)
byLabel["No limit"].write(true)
check("lines to keep is greyed while No limit is on", keep.applies() == false)
byLabel["No limit"].write(false)
check("and live again without it", keep.applies() == true)

local op = byLabel["Background opacity"]
op.write(0.6)
check("opacity on the Spoken page: 20% to 100%, applied at once", op.lo == 0.2 and op.hi == 1 and op.step == 0.05
    and op.read() == 0.6
    and math.abs((UI.backEdge or UI.backFill).colour[4] - UI.THEMES[UI.theme].bg[4] * 0.6) < 1e-9)
local key = byLabel["Show/hide the playlist"]
local state, text = key.read()
check("keys: a row for each of the three bindings, unset to begin with",
    key and byLabel["Pause/resume"] and byLabel["Replay the last line"] and state == "off" and text == "Not set")
key.set("ALT-P")
state, text = key.read()
check("keys: pressing a key binds show/hide and saves it", keys["ALT-P"] == "SPOKENPLAYLIST_TOGGLE"
    and state == "key" and text == "<ALT-P>" and savedSets == 1)
key.set("CTRL-L")
check("keys: a new key replaces the old one", keys["ALT-P"] == nil and keys["CTRL-L"] == "SPOKENPLAYLIST_TOGGLE")
key.set("F5")
check("keys: a key already in use is asked about first, naming what has it",
    #CONFIRMS == 1 and CONFIRMS[1]:find("Toggle Music", 1, true) and keys.F5 == "SPOKENPLAYLIST_TOGGLE")
combat = true
key.set("F9")
check("keys: not changed in combat", keys.F9 == nil and keys.F5 == "SPOKENPLAYLIST_TOGGLE")
combat = false
key.set(nil)
check("keys: right-click clears it", GetBindingKey("SPOKENPLAYLIST_TOGGLE") == nil and key.read() == "off")
CONFIRMS = {}
local quests = byLabel["Quests"]
quests.write(false)
check("a part can be left out", PL.settings.ignore.quests == true and quests.read() == false)
quests.write(true)
check("and kept again", PL.settings.ignore.quests == nil and quests.read() == true)

UI.frame:Hide()
byLabel["Open the playlist"].click()
check("Open the playlist shows the window", UI.frame:IsShown())

-- where settings open from
opened = 0
UI.gear.scripts.OnClick(UI.gear)
check("the gear opens Spoken's page, not the window's panel", opened == 1 and UI.settingsShown == false)
SlashCmdList.SPOKENPLAYLIST("options")
check("/spl options opens Spoken's page", opened == 2 and UI.settingsShown == false)
pageOpens = false
UI.gear.scripts.OnClick(UI.gear)
check("the game refuses to open it: the window's own panel instead", UI.settingsShown == true)
UI.gear.scripts.OnClick(UI.gear)
check("the gear closes that panel again", UI.settingsShown == false)
pageOpens = true

PL:SetSetting("minimapButton", false); PL:SetSetting("newestOnTop", true)
resetClick()
check("Defaults puts every setting back, look included, and keeps the lines",
    PL.settings.minimapButton == true and PL.settings.newestOnTop == false and PL.settings.maxLines == 100
    and PL.settings.theme == "spoken" and UI.theme == "spoken" and PL:Count() == 20
    and PL.settings.opacity == 1 and UI.backEdge.colour[4] == 1)

byLabel["Clear the playlist"].click()
check("Clear the playlist empties it", PL:Count() == 0)

-- a Spoken whose builder has changed under us
SpokenLayout.New = function() return { Intro = function() error("changed") end } end
local broken = { PL = PL, UI = UI }
assert(loadstring(OPTSRC, "Options.lua"))("Spoken_Playlist", broken)
check("a builder that fails leaves no page and no error thrown",
    pcall(broken.Options.Setup, broken.Options) and broken.Options.page == nil and broken.Options:Open() == false)

--------------------------------------------------------------------------------
-- Folders by zone (1.1.0)
--------------------------------------------------------------------------------
check("folders: off by default, and a Folders by zone row on Spoken's page",
    PL.settings.folders == false and not PL:Grouped() and byLabel["Folders by zone"] ~= nil)
byLabel["Folders by zone"].write(true)
check("folders: the setting turns them on", PL.settings.folders == true and PL:Grouped())
-- the first build's setting, saved as on, is dropped so the new default applies
SpokenPlaylistDB.settings.byZone = true
PL:InitDB()
check("folders: the old byZone setting is dropped on load", PL.settings.byZone == nil and PL.settings.folders == true)

PL:Clear()
-- a line kept before zones were noted
PL.entries[1] = { id = 900, key = "old", path = "old", length = 2, header = "Old NPC" }
PL.db.nextId = 1000

local ZONE, SUBZONE = "Elwynn Forest", "Goldshire"
function GetRealZoneText() return ZONE end
function GetSubZoneText() return SUBZONE end

local played, queued = {}, {}
sources.playlist.PlayNow = function(_, clip) played[#played + 1] = clip.playlistId; queued = {}; return true end
sources.playlist.Enqueue = function(_, clip) queued[#queued + 1] = clip.playlistId; return true end
sources.places = { key = "places", title = "Places" }
C_Map = { GetMapInfo = function(id) return id == 1413 and { name = "The Barrens" } or nil end }

local n = 0
local function Hear(zone, extra)
    ZONE = zone
    n = n + 1
    local clip = { key = "z" .. n, path = "p" .. n, length = 3, source = extra or sources.quests,
        present = { header = "NPC " .. n, label = "Quest " .. n, transcript = "Words " .. n } }
    if extra == sources.places then clip.key, clip.mapID = "s:1413:the crossroads" .. n, 1413 end
    HANDLERS.CLIP_STARTED(clip)
    return PL.entries[#PL.entries]
end
local e1 = Hear("Elwynn Forest")
local e2 = Hear("Westfall")
local e3 = Hear("Elwynn Forest")
local e4 = Hear("Westfall")
-- Places lore of another zone, heard from the world map while standing in Westfall
local lore = Hear("Westfall", sources.places)

check("folders: each line notes the zone and subzone it was heard in",
    e1.zone == "Elwynn Forest" and e2.zone == "Westfall" and e1.subzone == "Goldshire")
check("folders: Places lore goes under the zone it is about, not where you stood",
    lore.zone == "The Barrens")

local folders = PL:Folders()
local names = {}
for i, f in ipairs(folders) do names[i] = f.name .. ":" .. #f.entries end
check("folders: one per zone, newest last, earlier lines first: " .. table.concat(names, ", "),
    table.concat(names, ",") == "Earlier lines:1,Elwynn Forest:2,Westfall:2,The Barrens:1")
PL.settings.newestOnTop = true
check("folders: newest first when new lines go at the top", PL:Folders()[1].key == lore.zone
    and PL:Folders()[#PL:Folders()].key == PL.NO_ZONE)
PL.settings.newestOnTop = false

ZONE = "Westfall"
UI:ShowZones()
local view = PL:View()
local kinds = {}
for i, item in ipairs(view) do kinds[i] = item.kind == "folder" and item.folder.name or item.entry.id end
check("zones: the zone list holds one row per zone and no lines: " .. table.concat(kinds, ", "),
    #view == 4 and view[1].kind == "folder" and view[4].kind == "folder")
local wv = PL:View("Westfall")
check("zones: a zone's playlist holds only its own lines", #wv == 2 and wv[1].entry == e2 and wv[2].entry == e4
    and wv[1].folder == "Westfall")

-- moving inside a zone: Westfall's lines are e2 and e4, with Elwynn's e3 between them in the list
PL:MoveBy(e4.id, -1)
local w = PL:FolderEntries("Westfall")
check("zones: moving up passes over other zones' lines, to the zone's previous line",
    w[1] == e4 and w[2] == e2)
check("zones: the first line of a zone cannot move up", PL:Neighbour(PL:IndexOf(e4.id), -1) == nil)
PL:MoveBy(e4.id, 1)
w = PL:FolderEntries("Westfall")
check("zones: and back down", w[1] == e2 and w[2] == e4)

-- playing, and knowing what plays
PL:PlayFolder("Elwynn Forest")
NOW = { playlistId = e1.id, present = { header = "NPC 1" }, source = sources.playlist }
check("zones: play a zone from anywhere: its lines, in order", played[#played] == e1.id
    and #queued == 1 and queued[1] == e3.id)
check("zones: the zone being played is known", PL:PlayingPlaylist() == "Elwynn Forest")
PL:PlayFrom(e2.id)
check("zones: play from a line stops at the end of its zone", played[#played] == e2.id
    and #queued == 1 and queued[1] == e4.id and PL:PlayingPlaylist() == "Westfall")
PL:PlayFrom(nil)
local key, name = PL:PlayingPlaylist()
check("zones: every zone at once is the All zones playlist", key == PL.ALL_ZONES and name == "All zones")
PL:Play(e3.id)
check("zones: playing one line plays from its zone", PL:PlayingPlaylist() == "Elwynn Forest")
NOW = nil
check("zones: nothing of ours playing, no playlist", PL:PlayingPlaylist() == nil)

-- the window
PL.settings.theme = "spoken"; UI:Rebuild()
UI.frame:Show(); UI:ShowSettings(false)
UI:ShowZones()
local function RowFor(test)
    for _, row in ipairs(UI.rows) do if row:IsShown() and test(row) then return row end end
end
local function ZoneRow(k) return RowFor(function(r) return r.kind == "folder" and r.folderKey == k end) end
local function LineRow(id) return RowFor(function(r) return r.kind == "line" and r.entryId == id end) end

local folderRow = ZoneRow("Elwynn Forest")
check("zones: the list starts as the zone list, a row per zone, no lines", folderRow ~= nil and LineRow(e1.id) == nil)
check("zones: the bar says it is the zone list, with no back button", UI.crumb:IsShown()
    and UI.crumbTitle:GetText() == "Zones" and not UI.crumbBack:IsShown() and UI.crumbInfo:GetText():find("4 zones", 1, true))
check("zones: the zone you are in says so", ZoneRow("Westfall").sub:GetText():find("you are here", 1, true))
check("zones: a zone row has its icon, play button and an arrow, not a line's parts",
    folderRow.chevron:IsShown() and folderRow.folderIcon:IsShown() and folderRow.folderPlay:IsShown()
    and not folderRow.play:IsShown() and not folderRow.time:IsShown())
check("zones: the hint says to click a zone", UI.hint:GetText():find("zone", 1, true))

played = {}
folderRow.scripts.OnClick(folderRow, "LeftButton")
local lineRow = LineRow(e1.id)
check("zones: clicking a zone opens its playlist: only its lines", UI.folder == "Elwynn Forest"
    and lineRow ~= nil and LineRow(e2.id) == nil and ZoneRow("Westfall") == nil)
check("zones: the bar names the zone and has a back button", UI.crumbTitle:GetText() == "Elwynn Forest"
    and UI.crumbBack:IsShown() and UI.crumbInfo:GetText():find("2 lines", 1, true))
lineRow.scripts.OnDoubleClick(lineRow)
check("zones: the second click of a quick double-click on a zone does not play the line under it", #played == 0)
PL.selected = nil
check("zones: the play-all button plays the zone shown", UI:PlayAllTip() == "Play this zone")
PL.selected = e1.id
check("zones: or from the line selected in it", UI:PlayAllTip() == "Play from the selected line")
PL.selected = nil
UI.crumbBack.scripts.OnClick(UI.crumbBack)
check("zones: the back button returns to the zone list", UI.folder == nil and ZoneRow("Elwynn Forest") ~= nil)
check("zones: on the zone list, play-all plays every zone", UI:PlayAllTip() == "Play every zone")

local popup
StaticPopup_Show = function(name, a, b, data) popup = { name = name, a = a, b = b, data = data } end
folderRow = ZoneRow("Elwynn Forest")
folderRow.scripts.OnClick(folderRow, "RightButton")
check("zones: right-click asks before removing a zone's lines",
    popup and popup.name == "SPOKENPLAYLIST_REMOVE_FOLDER" and popup.a == "2 lines" and popup.data == "Elwynn Forest"
    and PL:FolderEntries("Elwynn Forest")[1] ~= nil)
IsShiftKeyDown = function() return true end
played = {}
folderRow.scripts.OnClick(folderRow, "LeftButton")
check("zones: shift-click on a zone plays it, staying on the zone list", played[1] == e1.id and UI.folder == nil)
IsShiftKeyDown = function() return false end

-- what is playing is said: in the player, and on the zone's row
NOW = { playlistId = e1.id, present = { header = "NPC 1", label = "Quest 1" }, source = sources.playlist }
PL:Changed("playback")
check("zones: the player names the playlist playing", UI.npLabel:GetText():find("Elwynn Forest", 1, true))
check("zones: the playing zone's row says so", ZoneRow("Elwynn Forest").sub:GetText():find("playing", 1, true)
    and ZoneRow("Elwynn Forest").bar:IsShown() and not ZoneRow("Westfall").bar:IsShown())
NOW = nil
PL:Changed("playback")
check("zones: a hover on a zone or a line is safe", pcall(UI.RowTooltip, UI, folderRow))

-- The tooltip is short unless asked for: it covered the game.
do
    local tip = {}
    local realSetText, realAddLine = GameTooltip.SetText, GameTooltip.AddLine
    GameTooltip.SetText = function(_, text) tip = { text } end
    GameTooltip.AddLine = function(_, text) tip[#tip + 1] = text end
    UI:OpenFolder("Elwynn Forest")
    lineRow = LineRow(e1.id)
    UI:ShowZones()
    folderRow = ZoneRow("Elwynn Forest")
    check("tooltip: none by default", PL.settings.tooltips == false)
    tip = {}
    UI:RowTooltip(folderRow)
    check("tooltip: hovering a zone shows nothing while tooltips are off", #tip == 0)
    byLabel["Tooltips on lines"].write(true)
    check("tooltip: the setting turns them on, short by default", PL.settings.tooltips == true and PL.settings.fullTooltips == false
        and byLabel["Full text on hover"].applies() == true)
    UI:RowTooltip(folderRow)
    check("tooltip: a zone's is its name and count: " .. table.concat(tip, " | "),
        #tip == 2 and tip[1] == "Elwynn Forest" and tip[2]:find("2 lines", 1, true))
    UI:OpenFolder("Elwynn Forest")
    lineRow = LineRow(e1.id)
    UI:RowTooltip(lineRow)
    check("tooltip: a line's is two lines, title then zone · length · when: " .. table.concat(tip, " | "),
        #tip == 2 and tip[1]:find("NPC", 1, true) and tip[2]:find("Elwynn Forest", 1, true) and tip[2]:find("0:03", 1, true))
    PL:SetSetting("fullTooltips", true)
    UI:RowTooltip(lineRow)
    check("tooltip: Full text on hover brings back the text and the mouse hints", #tip > 4)
    PL:SetSetting("fullTooltips", false)
    byLabel["Tooltips on lines"].write(false)
    tip = {}
    UI:RowTooltip(lineRow)
    check("tooltip: off again, nothing", #tip == 0 and byLabel["Full text on hover"].applies() == false)
    GameTooltip.SetText, GameTooltip.AddLine = realSetText, realAddLine
end

-- dragging stays inside the zone's playlist
UI:OpenFolder("Westfall")
UI:BeginDrag(LineRow(e4.id))
local d = UI.drag
check("zones: a drag knows its zone's range", d and d.first == 1 and d.last == 2)
d.to = d.first
UI:EndDrag(true)
w = PL:FolderEntries("Westfall")
check("zones: dropped at the top of its zone", w[1] == e4 and w[2] == e2)

-- removing the zone being shown takes the list back to the zone list
UI:OpenFolder("Elwynn Forest")
local before = PL:Count()
StaticPopupDialogs.SPOKENPLAYLIST_REMOVE_FOLDER.OnAccept(nil, "Elwynn Forest")
check("zones: confirming removes just that zone's lines", PL:Count() == before - 2
    and #PL:FolderEntries("Elwynn Forest") == 0)
check("zones: and the list goes back to the zone list", UI.folder == nil and UI.crumbTitle:GetText() == "Zones")

-- a new line takes the list to its zone, with a way back to the zone that was open
UI:OpenFolder("Westfall")
local e5 = Hear("Duskwood")
check("follow: a new line opens its zone's playlist", UI.folder == "Duskwood" and LineRow(e5.id) ~= nil)
check("follow: the bar offers the way back to the zone that was open",
    UI.returnTo == "Westfall" and UI.crumbReturn:IsShown() and UI.crumbReturn.text:GetText() == "Back to Westfall")
local e6 = Hear("Duskwood")
check("follow: more lines in the same zone keep the way back", UI.returnTo == "Westfall" and LineRow(e6.id) ~= nil)
UI.crumbReturn.scripts.OnClick(UI.crumbReturn)
check("follow: and it goes back", UI.folder == "Westfall" and UI.returnTo == nil and not UI.crumbReturn:IsShown())
UI:ShowZones()
local e7 = Hear("Redridge")
check("follow: from the zone list, a new line opens its zone (the back arrow is the way back)",
    UI.folder == "Redridge" and UI.returnTo == nil and not UI.crumbReturn:IsShown())
PL.settings.followNew = false
UI:OpenFolder("Westfall")
Hear("Duskwood")
check("follow: with Follow new lines off, the list stays where it is", UI.folder == "Westfall")
PL.settings.followNew = true
UI:ShowZones()

-- off: one list as before
PL:SetSetting("folders", false)
local flat = UI:View()
local anyFolder = false
for _, item in ipairs(flat) do if item.kind == "folder" then anyFolder = true end end
check("folders off: one list, no folder rows", not anyFolder and #flat == PL:Count())
check("folders off: moving is through the whole list again", PL:Neighbour(2, -1) == 1)
PL:SetSetting("folders", true)

--------------------------------------------------------------------------------
-- Zones for lines kept before 1.1.0 (backfill)
--------------------------------------------------------------------------------
local MAPS = { [1413] = "The Barrens", [1442] = "Stonetalon Mountains", [1429] = "Elwynn Forest", [1414] = "Kalimdor" }
local AREAS = { [1638] = "Thunder Bluff", [1637] = "Orgrimmar" }
C_Map = {
    GetMapInfo = function(id) return MAPS[id] and { name = MAPS[id] } or nil end,
    GetAreaInfo = function(id) return AREAS[id] end,
}
SpokenQuestsCompendium = { quests = { [7] = { "Kobold Camp Cleanup", zones = { 1429 } }, [9] = { "A Sort", sort = -1 } } }
LibQuestieDB = { Npc = { Get = function(id, field)
    if field ~= "zoneID" then return nil end
    if id == 3054 then return 1638 end      -- an NPC in Thunder Bluff
    if id == 666 then error("broken") end   -- a lookup that throws
end } }

-- a new Places line of a zone's own lore: its header is the continent, its map the zone
local zoneLore = { key = "z:1442", path = "zl", length = 3, mapID = 1442, source = sources.places,
    present = { header = "Kalimdor", label = "Stonetalon Mountains" } }
ZONE = "The Barrens"
HANDLERS.CLIP_STARTED(zoneLore)
check("backfill: zone lore is filed under its zone, not the continent its header names",
    PL.entries[#PL.entries].zone == "Stonetalon Mountains")

PL:Clear()
local T0 = 1000000
local function Old(id, fields)
    local e = { id = id, path = "o" .. id, length = 2, addedAt = T0 + (fields.t or 0) }
    for k, v in pairs(fields) do if k ~= "t" then e[k] = v end end
    PL.entries[#PL.entries + 1] = e
    return e
end
local area = Old(1, { source = "places", key = "s:1413:honors stand", t = 0 })
local zoneOwn = Old(2, { source = "places", key = "z:1442", t = 60 })
local quest = Old(3, { source = "quests", key = "7-accept", t = 120 })
local hamuul = Old(4, { source = "gossip", key = "abc", portrait = { creatureID = 3054 }, t = 130 })
local npcQuest = Old(5, { source = "quests", key = "7-complete", portrait = { creatureID = 3054 }, t = 140 })
local near = Old(6, { source = "gossip", key = "def", t = 300 })          -- 180 s after the quest
local far = Old(7, { source = "readables", key = "book", t = 5000 })      -- an hour from anything
local sortOnly = Old(8, { source = "quests", key = "9-accept", t = 4000 + 60 * 20 })
local broken = Old(9, { source = "gossip", key = "ghi", portrait = { creatureID = 666 }, t = 125 })
local already = Old(10, { source = "gossip", key = "jkl", zone = "Duskwood", t = 310 })
local noTime = Old(11, { source = "gossip", key = "mno" }); noTime.addedAt = nil

local placed = PL:BackfillZones()
check("backfill: an area's lore goes under its zone (key s:<map>:...)", area.zone == "The Barrens" and area.zoneFrom == "map")
check("backfill: a zone's own lore goes under that zone (key z:<map>)", zoneOwn.zone == "Stonetalon Mountains")
check("backfill: a quest line goes under the quest's zone", quest.zone == "Elwynn Forest" and quest.zoneFrom == "quest")
check("backfill: a line an NPC spoke goes where the NPC is, when QuestieDB knows",
    hamuul.zone == "Thunder Bluff" and hamuul.zoneFrom == "npc")
check("backfill: the NPC's place wins over the quest's zone", npcQuest.zone == "Thunder Bluff")
check("backfill: a QuestieDB lookup that fails is skipped, not fatal", broken.zone ~= nil)
check("backfill: a line with nothing of its own takes the nearest line's zone, within 10 minutes",
    near.zone == "Duskwood" and near.zoneFrom == "nearby")
check("backfill: a line far from the rest still takes the nearest line's zone", far.zone ~= nil and far.zoneFrom == "nearby"
    and sortOnly.zone ~= nil)
check("backfill: a line that has a zone is left alone", already.zone == "Duskwood" and already.zoneFrom == nil)
check("backfill: a line with no time takes the zone you are in", noTime.zone == "The Barrens" and noTime.zoneFrom == "here")
check("backfill: it says how many it placed: " .. placed, placed == 10)
check("backfill: running again changes nothing", PL:BackfillZones() == 0)

-- QuestieDB not installed, Spoken Quests' compendium not loaded, no map names: nothing breaks
LibQuestieDB, SpokenQuestsCompendium = nil, nil
local lone = Old(12, { source = "gossip", key = "pqr", portrait = { creatureID = 3054 }, t = 99999 })
check("backfill: without QuestieDB or the compendium it places by time instead",
    pcall(PL.BackfillZones, PL) and lone.zone ~= nil and lone.zoneFrom == "nearby")
local noZoneLeft = true
for _, e in ipairs(PL.entries) do if not e.zone then noZoneLeft = false end end
check("backfill: no line is left without a zone, so there is no Earlier lines folder", noZoneLeft)
-- zone icons: Spoken's own, by the zone's name or a map one of its lines was on
Spoken.ZONE_ICONS = { [1413] = "Barrens", [1442] = "StonetalonMountains" }
Spoken.ZoneIcon = function(_, map)
    if map == 1413 then return [[Interface\AddOns\Spoken\Textures\Zones\Barrens]], { 0.08, 0.92, 0.08, 0.92 } end
end
local tex, crop = PL:ZoneIcon("The Barrens")
check("icons: a zone's icon by its name", tex and tex:find("Barrens", 1, true) and crop[1] == 0.08)
check("icons: by a line's map when the name is not one Spoken has", PL:ZoneIcon("Somewhere", 1413) ~= nil)
check("icons: none where Spoken has none", PL:ZoneIcon("Nowhere") == nil)
PL:SetSetting("folders", true)
UI:Dirty(); UI:Refresh()
local barrensRow
for _, row in ipairs(UI.rows) do if row:IsShown() and row.kind == "folder" and row.folderKey == "The Barrens" then barrensRow = row end end
check("icons: the folder row wears the zone's icon", barrensRow and barrensRow.folderIcon.texture
    and barrensRow.folderIcon.texture:find("Barrens", 1, true))
C_Map = nil
check("backfill: without the map API it does nothing, without error", pcall(PL.BackfillZones, PL))

--------------------------------------------------------------------------------
-- Lines saved before Spoken's packs changed (Spoken 3.16): found again on play
--------------------------------------------------------------------------------
do
    local said = {}
    local realPrint = print
    print = function(msg) said[#said + 1] = msg end
    SpokenPlaces = { GetAudioClip = function(_, map, area)
        if map == 1413 and area == "shrine of the fallen warrior" then
            return "Interface\\AddOns\\SpokenPlacesAudio\\Sounds\\1413\\shrine-of-the-fallen-warrior.ogg", 12.5, {}, "f", "0 1 2", "w", "4.1 5.2 3.2"
        end
        if map == 1442 and area == nil then
            return "Interface\\AddOns\\SpokenPlacesAudio\\Sounds\\1442\\zone.ogg", 60, {}, "f", nil, "w", nil
        end
    end }
    SpokenReadables = { ClipFor = function(_, page)
        if page == 2233 then
            return { path = "Interface\\AddOns\\SpokenReadablesAudio\\Sounds\\2233.ogg", pieces = "4 5 6", length = 15, present = { timings = "0 1" } }
        end
        if page == "n7fb" then return { path = "Interface\\AddOns\\SpokenReadablesAudio\\Sounds\\n7fb.ogg", length = 9 } end
    end }
    local horde = { METADATA = { AddonName = "SpokenQuestsAudioHorde" },
        SoundLengthLookupByFileName = { ["1361-complete"] = 9.7, ["6522-complete-nathrezim"] = 30.7, ["700-accept-orc-male"] = 3, ["700-accept-troll-male"] = 3 },
        SoundPiecesByFileName = { ["6522-complete-nathrezim"] = "10 10 10.7" },
        QuestFileLookupByNPCID = { ["6522-complete"] = { [2425] = "6522-complete-nathrezim" } } }
    local gossip = { METADATA = { AddonName = "SpokenQuestsAudioGossip" },
        SoundLengthLookupByFileName = { ["df02-nathrezim"] = 24.5 } }
    VoiceOver = { DataModules = { registeredModulesOrdered = { horde, gossip } } }

    local function Saved(fields)
        local e = { id = 9000 + #PL.entries, length = 1, header = "H" }
        for k, v in pairs(fields) do e[k] = v end
        return e
    end
    local area = Saved({ source = "places", key = "s:1413:shrine of the fallen warrior",
        path = "Interface\\AddOns\\SpokenPlacesAudio\\Sounds\\1413\\shrine-of-the-fallen-warrior.mp3", timings = "old" })
    local clip = PL:MakeClip(area)
    check("recording: an area's lore is found again as Spoken Places has it now",
        clip.path:find("shrine%-of%-the%-fallen%-warrior%.ogg$") and clip.length == 12.5 and clip.pieces == "4.1 5.2 3.2"
        and clip.present.timings == "0 1 2")
    check("recording: and written back into the saved line", area.path:find("%.ogg$") and area.pieces == "4.1 5.2 3.2")
    local zone = Saved({ source = "places", key = "z:1442", path = "x.mp3", timings = "old" })
    PL:MakeClip(zone)
    check("recording: a zone's own lore too, with its old word times dropped", zone.path:find("1442\\zone.ogg", 1, true)
        and zone.timings == nil and zone.length == 60)
    local book = Saved({ source = "readables", key = "b:2233", path = "Interface\\AddOns\\SpokenReadablesAudio\\Sounds\\2233.mp3" })
    local named = Saved({ source = "readables", key = "b:n7fb", path = "old.mp3" })
    PL:MakeClip(book); PL:MakeClip(named)
    check("recording: a book page by its number or its name", book.path:find("2233.ogg", 1, true) and book.pieces == "4 5 6"
        and book.length == 15 and named.path:find("n7fb.ogg", 1, true))
    local fine = Saved({ source = "quests", key = "1361-complete", length = 9.7,
        path = "Interface\\AddOns\\SpokenQuestsAudioHorde\\generated\\sounds\\quests\\1361-complete.ogg" })
    check("recording: a quest line its pack still has is left as it is", PL:UpdateRecording(fine) == false
        and fine.path:find("1361-complete.ogg", 1, true))
    local voiced = Saved({ source = "quests", key = "6522-complete", portrait = { creatureID = 2425 },
        path = "Interface\\AddOns\\SpokenQuestsAudioHorde\\generated\\sounds\\quests\\6522-complete.ogg" })
    check("recording: a quest line renamed for its giver's voice is found by the giver", PL:UpdateRecording(voiced) == true
        and voiced.path == "Interface\\AddOns\\SpokenQuestsAudioHorde\\generated\\sounds\\quests\\6522-complete-nathrezim.ogg"
        and voiced.pieces == "10 10 10.7" and voiced.length == 30.7)
    local gossipLine = Saved({ source = "gossip", key = "g", portrait = { creatureID = 1 },
        path = "Interface\\AddOns\\SpokenQuestsAudioGossip\\generated\\sounds\\gossip\\df02.ogg" })
    check("recording: a gossip line renamed with a voice is found by its one new name", PL:UpdateRecording(gossipLine) == true
        and gossipLine.path:find("gossip\\df02-nathrezim.ogg", 1, true))
    local two = Saved({ source = "quests", key = "700-accept",
        path = "Interface\\AddOns\\SpokenQuestsAudioHorde\\generated\\sounds\\quests\\700-accept.ogg" })
    check("recording: with two voices to choose from and no giver, nothing is guessed", PL:UpdateRecording(two) == false
        and two.path:find("700-accept.ogg", 1, true))
    local unknown = Saved({ source = "places", key = "s:1:nowhere", path = "keep.mp3" })
    check("recording: a line no pack has any more keeps its saved file", PL:UpdateRecording(unknown) == false and unknown.path == "keep.mp3")

    SpokenPlaces = { GetAudioClip = function() error("changed") end }
    SpokenReadables = nil; VoiceOver = nil
    local safe = Saved({ source = "places", key = "z:1442", path = "same.mp3" })
    local safe2 = Saved({ source = "quests", key = "q", path = "Interface\\AddOns\\X\\a\\b.ogg" })
    check("recording: a part of Spoken that changed shape or is gone changes nothing",
        PL:UpdateRecording(safe) == false and safe.path == "same.mp3" and PL:UpdateRecording(safe2) == false)
    SpokenPlaces = nil

    local refuse = sources.playlist.PlayNow
    sources.playlist.PlayNow = function() return nil, "missing" end
    PL.entries[#PL.entries + 1] = Saved({ source = "gossip", key = "zz", path = "gone.ogg", id = 99999 })
    PL:Play(99999)
    check("recording: a line Spoken cannot find says so plainly", said[#said] and said[#said]:find("not installed any more", 1, true))
    sources.playlist.PlayNow = refuse
    table.remove(PL.entries)
    print = realPrint
end

return table.concat(results, "\n")
''')
print(out)
sys.exit(1 if 'FAIL' in out else 0)
