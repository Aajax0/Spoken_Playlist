import os
import sys
from lupa import lua51

repo = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
lua = lua51.LuaRuntime(unpack_returned_tuples=True)
lua.globals().CORE = open(f"{repo}/Core.lua", encoding="utf-8").read()
lua.globals().UISRC = open(f"{repo}/UI.lua", encoding="utf-8").read()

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
    function m.CreateTexture(self) return Obj("Texture", nil, self) end
    function m.CreateFontString(self) return Obj("FontString", nil, self) end
    function m.GetThumbTexture(self) if not rawget(self, "thumbTex") then self.thumbTex = Obj("Texture", nil, self) end; return rawget(self, "thumbTex") end
    local function colour(self, r, g, b, a)
        assert(type(r) == "number" and type(g) == "number" and type(b) == "number", "colour needs numbers")
        self.colour = { r, g, b, a }
    end
    m.SetColorTexture, m.SetVertexColor, m.SetTextColor, m.SetBackdropColor, m.SetShadowColor = colour, colour, colour, colour, colour
    if kind == "Backdrop" then function m.SetBackdrop(self, t) self.backdrop = t end end
    return setmetatable(o, { __index = function(t, k)
        if m[k] then return m[k] end
        if k == "SetBackdrop" or k == "SetResizeBounds" then return nil end
        return function() end
    end })
end
UIParent = Obj("Frame", "UIParent")
BackdropTemplateMixin = {}
local named = {}
function CreateFrame(kind, name, parent, template)
    local f = Obj(template == "BackdropTemplate" and "Backdrop" or kind, name, parent or UIParent)
    f.SetMinResize = function() end
    if name then _G[name] = f; named[#named+1] = f end
    return f
end
GameTooltip = Obj("GameTooltip", "GameTooltip")
UISpecialFrames, StaticPopupDialogs, SlashCmdList = {}, {}, {}
YES, NO = "Yes", "No"
tinsert = table.insert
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
local PL, UI = ns.PL, ns.UI
local events
for _, f in ipairs({}) do end

-- fire ADDON_LOADED on the events frame Core.lua made (it is not named, so find it by its script)
local loaded = false
local realCreate = CreateFrame
-- Core's frame was created before; walk every object is not possible, so init by hand as it does.
PL:InitDB(); PL:Connect(); UI:Init()
check("window built", UI.frame ~= nil and _G.SpokenPlaylistFrame == UI.frame)
check("default look is spoken", UI.theme == "spoken" and PL.settings.theme == "spoken")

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
for _, key in ipairs({ "blizzard", "slate", "parchment", "spoken" }) do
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

return table.concat(results, "\n")
''')
print(out)
sys.exit(1 if 'FAIL' in out else 0)
