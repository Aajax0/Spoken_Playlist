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
    "Add new lines at the top", "Keep one copy of a repeated line", "Scroll to new lines", "Quests",
    "Open the playlist", "Clear the playlist" }
local missing = {}
for _, label in ipairs(wanted) do if not byLabel[label] then missing[#missing + 1] = label end end
check("every setting has a row " .. table.concat(missing, ", "), #missing == 0)

for label, key in pairs({ ["Minimap button"] = "minimapButton", ["Button on Spoken's player"] = "spokenButton",
    ["No limit"] = "unlimited", ["Add new lines at the top"] = "newestOnTop",
    ["Keep one copy of a repeated line"] = "replaceRepeats", ["Scroll to new lines"] = "followNew" }) do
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

return table.concat(results, "\n")
''')
print(out)
sys.exit(1 if 'FAIL' in out else 0)
