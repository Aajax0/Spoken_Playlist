-- Spoken: Playlist — the window.
-- A plain dark panel: what is playing at the top, the kept lines below, settings behind the gear.

local ADDON, ns = ...
local PL = ns.PL

local UI = {}
ns.UI = UI

local A = PL.ACCENT
local ROW_H = 44
local TITLE_H, NOW_H, FOOT_H = 34, 62, 30
local MIN_W, MIN_H = 300, 300
local DEFAULT_W, DEFAULT_H = 360, 480

-- The colours every part of the window draws with. UI:UseTheme copies the chosen look's values
-- into these same tables, so code that holds on to one of them follows a change of look.
local TEXT = { 0.93, 0.91, 0.97 }      -- main text
local DIM = { 0.62, 0.60, 0.68 }       -- second lines, idle icons
local FAINT = { 0.45, 0.43, 0.50 }     -- hints, lengths
local STRONG = { 1, 1, 1 }             -- text under the pointer
local HI = { 0.784, 0.678, 1.0 }       -- the title of the line playing
-- Hover and separator washes are white over a dark window and black over a light one.
local INK, INK_SCALE = 1, 1
local function Ink(alpha) return INK, INK, INK, (alpha or 0) * INK_SCALE end

-- The game's tooltip is always dark, whatever the window's look.
local TIP_TEXT, TIP_DIM, TIP_FAINT = { 0.93, 0.91, 0.97 }, { 0.62, 0.60, 0.68 }, { 0.45, 0.43, 0.50 }

--------------------------------------------------------------------------------
-- Looks
--------------------------------------------------------------------------------

-- A look is colours plus how the window's edge is drawn: `frame = "dialog"` wears the default
-- UI's dialog border (`edgeSize`, `edgeInset`, tinted `edgeColor`, over a `paper` texture where
-- given), anything else a flat 1px line in `border`. `light` flips the washes above and drops
-- the text shadow. To add a look, add a table here and its key to THEME_ORDER.
local THEMES = {
    -- Spoken's own small window, as it comes on Forever (Spoken's UI/MinimalPlayer.lua): the
    -- dialog border at 24 in the bronze of Bronze Border, Spoken's parchment inside it, dark ink
    -- with no shadow, and the dark red its transcript marks the spoken word in. The paper is
    -- Spoken's own file, read from its folder (we depend on Spoken); `bg` is the paper's average
    -- colour, drawn under it and seen alone if a Spoken update moves the file.
    spoken = {
        name = "Spoken", about = "Like Spoken's own window: parchment in a bronze border.",
        light = true,
        accent = { 0.61, 0.10, 0.10 }, hi = { 0.61, 0.10, 0.10 },
        text = { 0.19, 0.17, 0.13 }, dim = { 0.36, 0.28, 0.19 }, faint = { 0.50, 0.36, 0.24 },
        bg = { 0.737, 0.588, 0.380, 1 }, panel = { 0.22, 0.13, 0.04, 0.30 }, divider = { 0.33, 0.20, 0.07, 0.75 },
        border = { 0.30, 0.20, 0.10, 0.6 }, tip = { 1.0, 0.82, 0.0 },
        frame = "dialog", edgeSize = 24, edgeInset = 7, edgeColor = { 0.95, 0.68, 0.35 },
        paper = [[Interface\AddOns\Spoken\Textures\MinimalParchment]],
    },
    violet = {
        name = "Violet", about = "Dark and flat, in the purple of Spoken's name.",
        accent = { 0.706, 0.549, 1.0 }, hi = { 0.784, 0.678, 1.0 },
        text = { 0.93, 0.91, 0.97 }, dim = { 0.62, 0.60, 0.68 }, faint = { 0.45, 0.43, 0.50 },
        bg = { 0.067, 0.063, 0.086, 0.97 }, panel = { 0.135, 0.120, 0.190, 1 }, divider = { 0.706, 0.549, 1.0, 0.30 },
        border = { 1, 1, 1, 0.09 },
    },
    blizzard = {
        name = "Blizzard", about = "The default UI: gold on black, with the game's dialog border.",
        accent = { 1.0, 0.82, 0.0 }, hi = { 1.0, 0.90, 0.45 },
        text = { 1, 1, 1 }, dim = { 0.78, 0.76, 0.70 }, faint = { 0.55, 0.53, 0.48 },
        bg = { 0.04, 0.04, 0.04, 0.92 }, panel = { 0.17, 0.14, 0.08, 1 }, divider = { 1.0, 0.82, 0.0, 0.35 }, shade = 0.5,
        border = { 1, 1, 1, 0.06 }, frame = "dialog",
    },
    slate = {
        name = "Slate", about = "Neutral grey with a black edge, to sit beside ElvUI or EllesmereUI.",
        accent = { 0.424, 0.722, 1.0 }, hi = { 0.62, 0.82, 1.0 },
        text = { 0.90, 0.90, 0.90 }, dim = { 0.60, 0.60, 0.60 }, faint = { 0.42, 0.42, 0.42 },
        bg = { 0.07, 0.07, 0.07, 0.96 }, panel = { 0.16, 0.16, 0.17, 1 }, divider = { 0, 0, 0, 1 }, shade = 0.5,
        border = { 0, 0, 0, 1 },
    },
}
local THEME_ORDER = { "spoken", "blizzard", "slate", "violet" }
UI.THEMES, UI.THEME_ORDER = THEMES, THEME_ORDER
local T = THEMES.spoken

local function Hex(c)
    return ("|cff%02x%02x%02x"):format(math.floor(c[1] * 255 + 0.5), math.floor(c[2] * 255 + 0.5),
        math.floor(c[3] * 255 + 0.5))
end

--- Make `key` the look everything built from now on is drawn in. Returns the key used.
function UI:UseTheme(key)
    if not THEMES[key] then key = "spoken" end
    T = THEMES[key]
    local function Set(into, from) into[1], into[2], into[3] = from[1], from[2], from[3] end
    Set(A, T.accent); Set(HI, T.hi); Set(TEXT, T.text); Set(DIM, T.dim); Set(FAINT, T.faint)
    Set(STRONG, T.light and { 0, 0, 0 } or { 1, 1, 1 })
    INK, INK_SCALE = T.light and 0 or 1, T.light and 1.8 or 1
    self.theme = key
    return key
end

local ICONS = { play = 0, pause = 1, stop = 2, close = 3, gear = 4, up = 5, down = 6, grip = 7,
    wave = 8, resize = 9, trash = 10, playall = 11, right = 12, folder = 13, left = 14 }
-- The bar under the player that says which playlist the list shows (folders on).
local CRUMB_H = 32

--------------------------------------------------------------------------------
-- Small building blocks
--------------------------------------------------------------------------------

local function SetIcon(tex, name)
    local i = ICONS[name] or 0
    local col, row = i % 8, math.floor(i / 8)
    tex:SetTexture(PL.MEDIA .. "Icons")
    tex:SetTexCoord(col / 8, (col + 1) / 8, row / 2, (row + 1) / 2)
end

local function Fill(parent, layer, r, g, b, a, sub)
    local t = parent:CreateTexture(nil, layer or "BACKGROUND", nil, sub)
    t:SetColorTexture(r, g, b, a or 1)
    return t
end

local function Border(frame, r, g, b, a)
    local function Edge(p1, p2, w, h)
        local t = Fill(frame, "BORDER", r, g, b, a)
        t:SetPoint(p1); t:SetPoint(p2)
        if w then t:SetWidth(w) else t:SetHeight(h) end
    end
    Edge("TOPLEFT", "TOPRIGHT", nil, 1)
    Edge("BOTTOMLEFT", "BOTTOMRIGHT", nil, 1)
    Edge("TOPLEFT", "BOTTOMLEFT", 1, nil)
    Edge("TOPRIGHT", "BOTTOMRIGHT", 1, nil)
end

local function Text(parent, font, color, justify)
    local fs = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlight")
    fs:SetTextColor(unpack(color or TEXT))
    -- The fonts' black shadow smudges dark ink on a light page.
    if T.light then fs:SetShadowColor(0, 0, 0, 0) end
    fs:SetJustifyH(justify or "LEFT")
    fs:SetWordWrap(false)
    return fs
end

local function Tooltip(owner, title, ...)
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    GameTooltip:SetText(title, 1, 1, 1)
    for i = 1, select("#", ...) do
        local line = select(i, ...)
        if line then GameTooltip:AddLine(line, TIP_DIM[1], TIP_DIM[2], TIP_DIM[3], true) end
    end
    GameTooltip:Show()
end

local function IconButton(parent, icon, size, tip, onClick)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(size, size)
    b.bg = Fill(b, "BACKGROUND", Ink(0))
    b.bg:SetAllPoints()
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetPoint("CENTER")
    b.icon:SetSize(math.floor(size * 0.58), math.floor(size * 0.58))
    SetIcon(b.icon, icon)
    b.tint = { DIM[1], DIM[2], DIM[3] }
    b.icon:SetVertexColor(unpack(b.tint))
    b.tip = tip
    function b:SetTint(r, g, bl) self.tint = { r, g, bl }; self:Paint() end
    function b:SetIconName(name) SetIcon(self.icon, name) end
    function b:Paint()
        local over = self:IsEnabled() and self:IsMouseOver()
        local r, g, bl = unpack(self.tint)
        if over then
            -- Stronger under the pointer: lighter on a dark window, darker on a light one.
            local step = T.light and -0.2 or 0.25
            r, g, bl = math.max(0, math.min(1, r + step)), math.max(0, math.min(1, g + step)),
                math.max(0, math.min(1, bl + step))
        end
        self.icon:SetVertexColor(r, g, bl)
        self.icon:SetAlpha(self:IsEnabled() and 1 or 0.3)
        self.bg:SetColorTexture(Ink(over and 0.08 or 0))
    end
    b:SetScript("OnEnter", function(self)
        self:Paint()
        local tipText = type(self.tip) == "function" and self.tip() or self.tip
        if tipText then Tooltip(self, tipText) end
        if self.onEnter then self.onEnter(self) end
    end)
    b:SetScript("OnLeave", function(self)
        self:Paint()
        GameTooltip:Hide()
        if self.onLeave then self.onLeave(self) end
    end)
    b:SetScript("OnClick", onClick)
    b:SetMotionScriptsWhileDisabled(true)
    hooksecurefunc(b, "SetEnabled", b.Paint)
    return b
end

local function TextButton(parent, label, icon, onClick)
    local b = CreateFrame("Button", nil, parent)
    b:SetHeight(22)
    b.bg = Fill(b, "BACKGROUND", Ink(0))
    b.bg:SetAllPoints()
    local x = 8
    if icon then
        b.icon = b:CreateTexture(nil, "ARTWORK")
        b.icon:SetSize(12, 12)
        b.icon:SetPoint("LEFT", 8, 0)
        SetIcon(b.icon, icon)
        b.icon:SetVertexColor(unpack(DIM))
        x = 26
    end
    b.text = Text(b, "GameFontHighlightSmall", DIM)
    b.text:SetPoint("LEFT", x, 0)
    b.text:SetText(label)
    b:SetWidth(x + b.text:GetStringWidth() + 10)
    b:SetScript("OnEnter", function(self)
        self.bg:SetColorTexture(Ink(0.07))
        self.text:SetTextColor(unpack(TEXT))
        if self.icon then self.icon:SetVertexColor(unpack(TEXT)) end
    end)
    b:SetScript("OnLeave", function(self)
        self.bg:SetColorTexture(Ink(0))
        self.text:SetTextColor(unpack(DIM))
        if self.icon then self.icon:SetVertexColor(unpack(DIM)) end
    end)
    b:SetScript("OnClick", onClick)
    return b
end

local function Check(parent, label, get, set, tip)
    local b = CreateFrame("Button", nil, parent)
    b:SetHeight(22)
    b.box = Fill(b, "ARTWORK", Ink(0.10))
    b.box:SetSize(14, 14)
    b.box:SetPoint("LEFT", 0, 0)
    b.mark = Fill(b, "OVERLAY", A[1], A[2], A[3], 1)
    b.mark:SetSize(8, 8)
    b.mark:SetPoint("CENTER", b.box)
    b.text = Text(b, "GameFontHighlightSmall", TEXT)
    b.text:SetPoint("LEFT", b.box, "RIGHT", 8, 0)
    b.text:SetPoint("RIGHT")
    b.text:SetText(label)
    function b:Update()
        local on = get() and true or false
        self.mark:SetShown(on)
        self.box:SetColorTexture(Ink(on and 0.16 or 0.10))
        self:SetAlpha(self:IsEnabled() and 1 or 0.4)
    end
    b:SetScript("OnClick", function(self) set(not get()); self:Update() end)
    b:SetScript("OnEnter", function(self)
        self.text:SetTextColor(unpack(STRONG))
        if tip then Tooltip(self, label, tip) end
    end)
    b:SetScript("OnLeave", function(self) self.text:SetTextColor(unpack(TEXT)); GameTooltip:Hide() end)
    return b
end

-- "1:05" for a line's length.
local function Duration(seconds)
    seconds = math.floor((tonumber(seconds) or 0) + 0.5)
    return ("%d:%02d"):format(math.floor(seconds / 60), seconds % 60)
end

-- One line of a transcript, without the game's colour and texture codes.
local function Plain(text)
    if type(text) ~= "string" then return "" end
    text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", ""):gsub("|n", " ")
    text = text:gsub("[\r\n]+", " "):gsub("%s%s+", " ")
    return (text:gsub("^%s+", ""))
end

local function Ago(stamp)
    local s = time() - (tonumber(stamp) or time())
    if s < 60 then return "just now" end
    if s < 3600 then return ("%d min ago"):format(math.floor(s / 60)) end
    if s < 86400 then return ("%d h ago"):format(math.floor(s / 3600)) end
    return ("%d days ago"):format(math.floor(s / 86400))
end

local function Title(entry)
    local header, label = entry.header, entry.label
    if header and label then return header, label end
    return header or label or entry.sourceTitle or "Line", (header or label) and entry.sourceTitle or nil
end

--------------------------------------------------------------------------------
-- The window
--------------------------------------------------------------------------------

-- The default UI's dialog border, on a frame of its own that reaches past the window's edge so
-- the border wraps the window instead of covering its corners.
local function DialogFrame(f)
    if not f.SetBackdrop and not BackdropTemplateMixin then return nil end
    local ok, edge = pcall(CreateFrame, "Frame", nil, f, BackdropTemplateMixin and "BackdropTemplate" or nil)
    if not ok or not edge or not edge.SetBackdrop then return nil end
    local inset = T.edgeInset or 11
    edge:SetPoint("TOPLEFT", -inset, inset)
    edge:SetPoint("BOTTOMRIGHT", inset, -inset)
    -- Under the title bar, the list and the footer, which are the window's other children.
    edge:SetFrameLevel(f:GetFrameLevel())
    edge:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
        edgeSize = T.edgeSize or 32,
        insets = { left = inset, right = inset, top = inset, bottom = inset },
    })
    edge:SetBackdropColor(unpack(T.bg))
    if T.edgeColor and edge.SetBackdropBorderColor then edge:SetBackdropBorderColor(unpack(T.edgeColor)) end
    if T.paper then
        -- Over the plain colour, which is what shows if the file is not there to draw.
        local paper = edge:CreateTexture(nil, "BACKGROUND", nil, 1)
        paper:SetPoint("TOPLEFT", inset, -inset)
        paper:SetPoint("BOTTOMRIGHT", -inset, inset)
        if paper:SetTexture(T.paper) == false then paper:Hide() end
        edge.paper = paper
    end
    return edge, inset
end

function UI:Init()
    if self.frame then return end
    PL.db.window = type(PL.db.window) == "table" and PL.db.window or {}
    local saved = PL.db.window
    self.offset = self.offset or 0
    self.rows = {}
    -- Written back: a look this version no longer has becomes the default one.
    PL.settings.theme = self:UseTheme(PL.settings.theme)

    local f = CreateFrame("Frame", "SpokenPlaylistFrame", UIParent)
    self.frame = f
    f:SetSize(saved.w or DEFAULT_W, saved.h or DEFAULT_H)
    self:RestorePosition()
    f:SetFrameStrata("MEDIUM")
    f:SetToplevel(true)
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:SetResizable(true)
    if f.SetResizeBounds then f:SetResizeBounds(MIN_W, MIN_H, 900, 1200) else f:SetMinResize(MIN_W, MIN_H) end
    f:EnableMouse(true)
    f:Hide()
    if not self.special then
        self.special = true
        tinsert(UISpecialFrames, f:GetName())
    end

    local edge, inset
    if T.frame == "dialog" then edge, inset = DialogFrame(f) end
    if edge then
        -- The border is part of the window: keep it on screen too.
        f:SetClampRectInsets(-inset, inset, inset, -inset)
        self.backEdge, self.backFill = edge, nil
    else
        local bg = Fill(f, "BACKGROUND", unpack(T.bg))
        bg:SetAllPoints()
        Border(f, unpack(T.border))
        self.backEdge, self.backFill = nil, bg
    end

    self:BuildTitle()
    self:BuildNowPlaying()
    self:BuildCrumb()
    self:BuildList()
    self:BuildSettings()
    self:BuildFooter()
    self:ApplyOpacity()

    f:SetScript("OnShow", function()
        saved.shown = true
        UI:Layout()
        UI:Refresh()
    end)
    f:SetScript("OnHide", function()
        saved.shown = false
        UI:EndDrag(false)
    end)
    f:SetScript("OnSizeChanged", function() UI:Layout() end)

    if not self.listening then
        self.listening = true
        PL:OnChange(function(what, arg) UI:OnChange(what, arg) end)
    end

    StaticPopupDialogs.SPOKENPLAYLIST_CLEAR = {
        text = "Remove every line from your Spoken playlist?",
        button1 = YES, button2 = NO,
        OnAccept = function() PL:Clear() end,
        timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
    }
    StaticPopupDialogs.SPOKENPLAYLIST_REMOVE_FOLDER = {
        text = "Remove the %s in %s from your playlist?",
        button1 = YES, button2 = NO,
        OnAccept = function(_, key) if key then PL:RemoveFolder(key) end end,
        timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
    }

    if saved.shown then f:Show() end
end

--- How see-through the window's background is (the "Background opacity" setting). Only what is
--- behind the words fades: the paper or the fill, and the player strip where it is a solid
--- colour. The border, the text and the buttons stay as they are, so the list is still readable.
function UI:ApplyOpacity()
    if not self.frame then return end
    local opacity = tonumber(PL.settings.opacity) or 1
    opacity = math.max(PL.OPACITY_MIN, math.min(1, opacity))
    local r, g, b, a = unpack(T.bg)
    a = (a or 1) * opacity
    if self.backFill then self.backFill:SetColorTexture(r, g, b, a) end
    local edge = self.backEdge
    if edge then
        edge:SetBackdropColor(r, g, b, a)
        if edge.paper then edge.paper:SetAlpha(opacity) end
    end
    if self.npBack then
        local pr, pg, pb, pa = unpack(T.panel)
        -- A solid strip fades with the window; a wash over the paper is already see-through.
        self.npBack:SetColorTexture(pr, pg, pb, (pa or 1) >= 1 and opacity or pa)
    end
end

--- Build the window again in the look now chosen. A frame cannot be destroyed, so the old one
--- is hidden and left; this only runs when the player picks another look.
function UI:Rebuild()
    local old = self.frame
    if not old then return end
    local settingsWere = self.settingsShown
    self:EndDrag(false)
    -- Its scripts first: hiding it must not record the window as closed.
    old:SetScript("OnShow", nil)
    old:SetScript("OnHide", nil)
    old:SetScript("OnSizeChanged", nil)
    self:SavePosition()
    old:Hide()
    old:SetParent(nil)
    self.frame, self.portrait, self.portraitClip, self.noParts = nil, nil, nil, nil
    self.settingsShown = false
    self:Init()
    if settingsWere and self.frame:IsShown() then self:ShowSettings(true) end
end

function UI:RestorePosition()
    local f, saved = self.frame, PL.db.window
    f:ClearAllPoints()
    if saved.point then
        f:SetPoint(saved.point, UIParent, saved.relPoint or saved.point, saved.x or 0, saved.y or 0)
    else
        f:SetPoint("RIGHT", UIParent, "RIGHT", -80, 40)
    end
end

function UI:SavePosition()
    local f, saved = self.frame, PL.db.window
    local point, _, relPoint, x, y = f:GetPoint(1)
    saved.point, saved.relPoint, saved.x, saved.y = point, relPoint, x, y
    saved.w, saved.h = math.floor(f:GetWidth() + 0.5), math.floor(f:GetHeight() + 0.5)
end

function UI:ResetPosition()
    PL.db.window.point = nil
    self.frame:SetSize(DEFAULT_W, DEFAULT_H)
    self:RestorePosition()
    self:SavePosition()
    self.frame:Show()
end

function UI:Toggle()
    if not self.frame then return end
    self.frame:SetShown(not self.frame:IsShown())
end

function UI:Show()
    if self.frame then self.frame:Show() end
end

--------------------------------------------------------------------------------
-- Title bar
--------------------------------------------------------------------------------

function UI:BuildTitle()
    local f = self.frame
    local bar = CreateFrame("Frame", nil, f)
    bar:SetPoint("TOPLEFT")
    bar:SetPoint("TOPRIGHT")
    bar:SetHeight(TITLE_H)
    bar:EnableMouse(true)
    bar:RegisterForDrag("LeftButton")
    bar:SetScript("OnDragStart", function() f:StartMoving() end)
    bar:SetScript("OnDragStop", function() f:StopMovingOrSizing(); UI:SavePosition() end)

    local logo = bar:CreateTexture(nil, "ARTWORK")
    logo:SetTexture(PL.MEDIA .. "Logo")
    logo:SetSize(18, 18)
    logo:SetPoint("LEFT", 10, 0)

    local title = Text(bar, "GameFontHighlight")
    title:SetPoint("LEFT", logo, "RIGHT", 8, 0)
    title:SetText(Hex(A) .. "Spoken|r Playlist")

    self.count = Text(bar, "GameFontDisableSmall", FAINT)
    self.count:SetPoint("LEFT", title, "RIGHT", 8, -1)

    local close = IconButton(bar, "close", 24, nil, function() f:Hide() end)
    close:SetPoint("RIGHT", -6, 0)
    -- Spoken's page in the game's options where this Spoken has one for us; the panel in this
    -- window otherwise, and to close that panel again.
    self.gear = IconButton(bar, "gear", 24, "Settings", function()
        if UI.settingsShown then return UI:ShowSettings(false) end
        if ns.Options and ns.Options:Open() then return end
        UI:ShowSettings(true)
    end)
    self.gear:SetPoint("RIGHT", close, "LEFT", -2, 0)

    local line = Fill(bar, "BORDER", Ink(0.06))
    line:SetPoint("BOTTOMLEFT", 1, 0)
    line:SetPoint("BOTTOMRIGHT", -1, 0)
    line:SetHeight(1)
end

--------------------------------------------------------------------------------
-- Now playing
--------------------------------------------------------------------------------

function UI:BuildNowPlaying()
    local f = self.frame
    local np = CreateFrame("Frame", nil, f)
    self.np = np
    np:SetPoint("TOPLEFT", 1, -TITLE_H)
    np:SetPoint("TOPRIGHT", -1, -TITLE_H)
    np:SetHeight(NOW_H)
    -- The player is set apart from the list under it: a band of its own colour, a line along
    -- its foot (the progress bar runs over that line), and a short shadow cast onto the list.
    local bg = Fill(np, "BACKGROUND", unpack(T.panel))
    bg:SetAllPoints()
    self.npBack = bg
    local shade = CreateFrame("Frame", nil, f)
    shade:SetPoint("TOPLEFT", np, "BOTTOMLEFT")
    shade:SetPoint("TOPRIGHT", np, "BOTTOMRIGHT")
    shade:SetHeight(10)
    -- Over the rows, which are frames of their own; it takes no clicks.
    shade:SetFrameLevel(f:GetFrameLevel() + 10)
    local cast = shade:CreateTexture(nil, "OVERLAY")
    cast:SetAllPoints()
    cast:SetTexture("Interface\\Buttons\\WHITE8X8")
    local strength = T.shade or 0.30
    if cast.SetGradient and CreateColor then
        cast:SetGradient("VERTICAL", CreateColor(0, 0, 0, 0), CreateColor(0, 0, 0, strength))
    elseif cast.SetGradientAlpha then
        cast:SetGradientAlpha("VERTICAL", 0, 0, 0, 0, 0, 0, 0, strength)
    else
        cast:SetVertexColor(0, 0, 0, strength / 3)
        shade:SetHeight(3)
    end

    -- Spoken's own round portrait where it offers one; a speaker icon otherwise.
    if Spoken and Spoken.CreatePortrait then
        local ok, portrait = pcall(Spoken.CreatePortrait, Spoken, np, 40)
        if ok and portrait then
            self.portrait = portrait
            portrait:SetPoint("LEFT", 12, 0)
        end
    end
    self.placeholder = np:CreateTexture(nil, "ARTWORK")
    self.placeholder:SetSize(22, 22)
    self.placeholder:SetPoint("CENTER", np, "LEFT", 32, 0)
    SetIcon(self.placeholder, "wave")
    self.placeholder:SetVertexColor(unpack(FAINT))

    self.stopBtn = IconButton(np, "stop", 28, "Stop the playlist", function() PL:Stop() end)
    self.stopBtn:SetPoint("RIGHT", -10, 0)
    self.pauseBtn = IconButton(np, "pause", 28, function()
        return PL:IsPaused() and "Resume" or "Pause"
    end, function() PL:TogglePause() end)
    self.pauseBtn:SetPoint("RIGHT", self.stopBtn, "LEFT", -2, 0)
    self.playAllBtn = IconButton(np, "playall", 28, function() return UI:PlayAllTip() end,
        function() UI:PlayAll() end)
    self.playAllBtn:SetPoint("RIGHT", self.pauseBtn, "LEFT", -2, 0)
    self.playAllBtn:SetTint(A[1], A[2], A[3])

    self.npHeader = Text(np, "GameFontHighlight")
    self.npHeader:SetPoint("TOPLEFT", 62, -15)
    self.npHeader:SetPoint("RIGHT", self.playAllBtn, "LEFT", -8, 0)
    self.npLabel = Text(np, "GameFontDisableSmall", DIM)
    self.npLabel:SetPoint("TOPLEFT", self.npHeader, "BOTTOMLEFT", 0, -4)
    self.npLabel:SetPoint("RIGHT", self.playAllBtn, "LEFT", -8, 0)

    local track = Fill(np, "ARTWORK", unpack(T.divider))
    track:SetPoint("BOTTOMLEFT")
    track:SetPoint("BOTTOMRIGHT")
    track:SetHeight(2)
    self.progress = Fill(np, "OVERLAY", A[1], A[2], A[3], 0.9)
    self.progress:SetPoint("BOTTOMLEFT")
    self.progress:SetHeight(2)
    self.progress:SetWidth(0.001)

    np:SetScript("OnUpdate", function() UI:UpdateProgress() end)
end

function UI:UpdateProgress()
    local share = 0
    if Spoken and Spoken.GetCaption and PL.source then
        local caption = Spoken:GetCaption()
        if caption and caption.progress then share = caption.progress end
    end
    local w = self.np:GetWidth() * math.max(0, math.min(1, share))
    self.progress:SetWidth(math.max(0.001, w))
    self.progress:SetShown(w > 0.5)
end

function UI:UpdateNowPlaying()
    local clip = PL:NowPlayingClip()
    local present = clip and clip.present or {}
    if clip then
        local header = present.header ~= "" and present.header or nil
        local label = present.label ~= "" and present.label or nil
        self.npHeader:SetText(header or label or "Playing")
        local sub = header and label or (clip.source and clip.source.title) or ""
        if PL:IsPaused() then sub = Hex(A) .. "Paused|r" .. (sub ~= "" and ("  ·  " .. sub) or "") end
        -- Which playlist this is, with folders on: a zone's, or every zone's.
        local _, playlistName = PL:PlayingPlaylist()
        if playlistName and clip.playlistId then
            sub = Hex(A) .. playlistName .. "|r" .. (sub ~= "" and ("  ·  " .. sub) or "")
        end
        if not clip.playlistId and PL.source then sub = (sub ~= "" and (sub .. "  ·  ") or "") .. Hex(FAINT) .. "live|r" end
        self.npLabel:SetText(sub)
    else
        self.npHeader:SetText("Nothing playing")
        self.npLabel:SetText(PL:Count() > 0 and "Double-click a line to hear it again" or "Lines Spoken reads will collect here")
    end
    if self.portrait then
        if clip ~= self.portraitClip then
            self.portraitClip = clip
            pcall(self.portrait.SetClip, self.portrait, clip)
        end
        self.portrait:SetShown(clip ~= nil)
    end
    self.placeholder:SetShown(not (self.portrait and clip))

    self.pauseBtn:SetIconName(PL:IsPaused() and "play" or "pause")
    self.pauseBtn:SetEnabled(PL:CanPause())
    if PL:IsPaused() then self.pauseBtn:SetTint(A[1], A[2], A[3]) else self.pauseBtn:SetTint(DIM[1], DIM[2], DIM[3]) end
    self.stopBtn:SetEnabled(PL:IsReplaying())
    self.playAllBtn:SetEnabled(PL:Count() > 0)
end

--------------------------------------------------------------------------------
-- The list
--------------------------------------------------------------------------------

function UI:BuildList()
    local f = self.frame
    local list = CreateFrame("Frame", nil, f)
    self.list = list
    self:PlaceList(false)
    if list.SetClipsChildren then list:SetClipsChildren(true) end
    list:EnableMouseWheel(true)
    list:SetScript("OnMouseWheel", function(_, delta) UI:ScrollTo(UI.offset - delta * 3) end)
    list:SetScript("OnSizeChanged", function() UI:Layout() end)

    self.empty = Text(list, "GameFontDisable", FAINT, "CENTER")
    self.empty:SetWordWrap(true)
    self.empty:SetPoint("LEFT", 30, 10)
    self.empty:SetPoint("RIGHT", -30, 10)
    self.empty:SetText("No lines yet.\n\nEverything Spoken reads aloud is added here, one line at a time.")

    -- Scrollbar: a thin track with a thumb, shown only when the list overflows.
    local sb = CreateFrame("Slider", nil, list)
    self.scrollbar = sb
    sb:SetOrientation("VERTICAL")
    sb:SetWidth(10)
    sb:SetPoint("TOPRIGHT", -2, -4)
    sb:SetPoint("BOTTOMRIGHT", -2, 4)
    local track = Fill(sb, "BACKGROUND", Ink(0.04))
    track:SetWidth(3)
    track:SetPoint("TOP")
    track:SetPoint("BOTTOM")
    sb:SetThumbTexture("Interface\\Buttons\\WHITE8X8")
    local thumb = sb:GetThumbTexture()
    thumb:SetVertexColor(Ink(0.22))
    thumb:SetSize(4, 36)
    sb:SetValueStep(1)
    if sb.SetObeyStepOnDrag then sb:SetObeyStepOnDrag(true) end
    sb:SetMinMaxValues(0, 0)
    sb:SetScript("OnValueChanged", function(_, value)
        if UI.settingScroll then return end
        UI.offset = math.floor(value + 0.5)
        UI:RenderRows()
    end)

    -- Where a dragged line will land.
    self.dropLine = Fill(list, "OVERLAY", A[1], A[2], A[3], 1, 7)
    self.dropLine:SetHeight(2)
    self.dropLine:Hide()
    self.ghost = CreateFrame("Frame", nil, list)
    self.ghost:SetHeight(ROW_H)
    self.ghost:SetFrameLevel(list:GetFrameLevel() + 20)
    local gbg = Fill(self.ghost, "BACKGROUND", A[1], A[2], A[3], 0.18)
    gbg:SetAllPoints()
    Border(self.ghost, A[1], A[2], A[3], 0.5)
    self.ghost.text = Text(self.ghost, "GameFontHighlight")
    self.ghost.text:SetPoint("LEFT", 44, 0)
    self.ghost.text:SetPoint("RIGHT", -12, 0)
    self.ghost:Hide()
end

function UI:VisibleRows()
    return math.max(1, math.floor((self.list:GetHeight() or ROW_H) / ROW_H))
end

--- What the list shows, top to bottom (PL:View): built again only after the lines, the folders
--- or a setting change, not on every scroll, so a long list scrolls as fast as before.
function UI:View()
    if not self.view then
        -- The zone shown may have gone (its lines removed, or folders turned off): the zone list.
        if not PL:Grouped() or (self.folder and not PL:Folder(self.folder)) then self.folder = nil end
        self.view = PL:View(self.folder)
    end
    return self.view
end

function UI:Dirty() self.view = nil end

--- Where line `id` is in the view; on the zone list, where its zone is.
function UI:ViewIndexOf(id)
    local entry = PL:Get(id)
    if not entry then return nil end
    local key, folderAt = PL:FolderKey(entry), nil
    for i, item in ipairs(self:View()) do
        if item.kind == "line" and item.entry.id == id then return i end
        if item.kind == "folder" and item.folder.key == key then folderAt = i end
    end
    return folderAt
end

function UI:MaxOffset()
    return math.max(0, #self:View() - self:VisibleRows())
end

function UI:ScrollTo(offset)
    self.offset = math.max(0, math.min(self:MaxOffset(), math.floor(offset or 0)))
    self.settingScroll = true
    self.scrollbar:SetValue(self.offset)
    self.settingScroll = nil
    self:RenderRows()
end

function UI:EnsureVisible(index)
    if not index then return end
    local visible = self:VisibleRows()
    if index <= self.offset then
        self:ScrollTo(index - 1)
    elseif index > self.offset + visible then
        self:ScrollTo(index - visible)
    end
end

function UI:CreateRow()
    local row = CreateFrame("Button", nil, self.list)
    row:SetHeight(ROW_H)
    row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    row:RegisterForDrag("LeftButton")

    row.hl = Fill(row, "BACKGROUND", Ink(0))
    row.hl:SetAllPoints()
    row.bar = Fill(row, "ARTWORK", A[1], A[2], A[3], 1)
    row.bar:SetPoint("TOPLEFT")
    row.bar:SetPoint("BOTTOMLEFT")
    row.bar:SetWidth(2)
    row.sep = Fill(row, "BORDER", Ink(0.04))
    row.sep:SetPoint("BOTTOMLEFT", 12, 0)
    row.sep:SetPoint("BOTTOMRIGHT", -12, 0)
    row.sep:SetHeight(1)

    row.grip = row:CreateTexture(nil, "ARTWORK")
    row.grip:SetSize(10, 14)
    row.grip:SetPoint("LEFT", 3, 0)
    SetIcon(row.grip, "grip")
    row.grip:SetVertexColor(unpack(FAINT))

    row.play = IconButton(row, "play", 26, nil, function(btn)
        local id = btn:GetParent().entryId
        if PL:NowPlayingId() == id then
            PL:TogglePause()
        else
            PL:Play(id)
        end
    end)
    row.play:SetPoint("LEFT", 14, 0)

    row.time = Text(row, "GameFontDisableSmall", FAINT, "RIGHT")
    row.time:SetPoint("TOPRIGHT", -16, -9)

    row.actions = CreateFrame("Frame", nil, row)
    row.actions:SetSize(66, 22)
    row.actions:SetPoint("RIGHT", -10, 0)
    row.remove = IconButton(row.actions, "close", 22, "Remove from the playlist",
        function() PL:Remove(row.entryId) end)
    row.remove:SetPoint("RIGHT")
    row.down = IconButton(row.actions, "down", 22, "Move down", function() PL:MoveBy(row.entryId, 1) end)
    row.down:SetPoint("RIGHT", row.remove, "LEFT", 0, 0)
    row.up = IconButton(row.actions, "up", 22, "Move up", function() PL:MoveBy(row.entryId, -1) end)
    row.up:SetPoint("RIGHT", row.down, "LEFT", 0, 0)
    row.actions:Hide()

    row.title = Text(row, "GameFontHighlight")
    row.sub = Text(row, "GameFontDisableSmall", DIM)
    row.sub:SetPoint("TOPLEFT", row.title, "BOTTOMLEFT", 0, -4)
    row.sub:SetPoint("RIGHT", row, "RIGHT", -16, 0)

    -- A folder's own parts, shown instead of a line's when the row stands for a folder.
    row.chevron = row:CreateTexture(nil, "ARTWORK")
    row.chevron:SetSize(12, 12)
    row.chevron:SetPoint("RIGHT", -12, 0)
    SetIcon(row.chevron, "right")
    row.folderIcon = row:CreateTexture(nil, "ARTWORK")
    row.folderIcon:SetSize(26, 26)
    row.folderIcon:SetPoint("LEFT", 12, 0)
    row.folderPlay = IconButton(row, "playall", 26, "Play this zone",
        function() if row.folderKey then PL:PlayFolder(row.folderKey) end end)
    row.folderPlay:SetPoint("RIGHT", row.chevron, "LEFT", -6, 0)
    row.folderRemove = IconButton(row, "trash", 22, "Remove this zone's lines",
        function() UI:AskRemoveFolder(row.folderKey) end)
    row.folderRemove:SetPoint("RIGHT", row.folderPlay, "LEFT", -2, 0)

    -- Hovering a child button counts as hovering the row.
    local function Hover() UI:PaintRow(row) end
    local function Unhover()
        if not row:IsMouseOver() then GameTooltip:Hide() end
        UI:PaintRow(row)
    end
    for _, child in ipairs({ row.play, row.remove, row.up, row.down, row.folderPlay, row.folderRemove }) do
        child.onEnter, child.onLeave = Hover, Unhover
    end

    row:SetScript("OnEnter", function(self)
        UI:PaintRow(self)
        if not UI.drag then UI:RowTooltip(self) end
    end)
    row:SetScript("OnLeave", function(self)
        if not self:IsMouseOver() then GameTooltip:Hide() end
        UI:PaintRow(self)
    end)
    row:SetScript("OnClick", function(self, button)
        if self.kind == "folder" then
            if button == "RightButton" then
                UI:AskRemoveFolder(self.folderKey)
            elseif IsShiftKeyDown() then
                PL:PlayFolder(self.folderKey)
            else
                UI:OpenFolder(self.folderKey)
            end
            return
        end
        if button == "RightButton" then
            PL:Remove(self.entryId)
            return
        end
        if IsShiftKeyDown() then
            PL:PlayFrom(self.entryId)
            return
        end
        PL.selected = (PL.selected == self.entryId) and nil or self.entryId
        UI:RenderRows()
        UI:UpdateNowPlaying()
    end)
    row:SetScript("OnDoubleClick", function(self)
        -- The game sends a quick second click here instead of to OnClick. The first click on a
        -- zone opened it, and this row may now hold one of its lines: that is not a double-click
        -- on the line.
        if self.kind == "folder" or GetTime() - (UI.openedAt or 0) < 0.6 then return end
        PL:Play(self.entryId)
    end)
    row:SetScript("OnDragStart", function(self) UI:BeginDrag(self) end)
    row:SetScript("OnDragStop", function() UI:EndDrag(true) end)
    return row
end

function UI:AskRemoveFolder(key)
    if not key then return end
    local n = #PL:FolderEntries(key)
    if n == 0 then return end
    StaticPopup_Show("SPOKENPLAYLIST_REMOVE_FOLDER", n == 1 and "1 line" or (n .. " lines"), PL:FolderName(key), key)
end

local function Lines(n) return n == 1 and "1 line" or (n .. " lines") end

function UI:FolderTooltip(row)
    local folder = row.folder
    if not folder then return end
    GameTooltip:SetOwner(row, "ANCHOR_NONE")
    GameTooltip:SetPoint("TOPRIGHT", row, "TOPLEFT", -8, 0)
    GameTooltip:SetText(folder.name, 1, 1, 1)
    local total = 0
    for _, e in ipairs(folder.entries) do total = total + (tonumber(e.length) or 0) end
    GameTooltip:AddLine(("%s  ·  %s"):format(Lines(#folder.entries), Duration(total)), TIP_DIM[1], TIP_DIM[2], TIP_DIM[3])
    -- Short unless "Full text on hover" is on: the name and the count, nothing over the game.
    if not PL.settings.fullTooltips then return GameTooltip:Show() end
    if folder.key == PL.NO_ZONE then
        GameTooltip:AddLine("Kept before the playlist noted zones, with nothing to tell where they were heard.",
            TIP_FAINT[1], TIP_FAINT[2], TIP_FAINT[3], true)
    end
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine("Click: open or close  ·  Shift-click: play it all", TIP_FAINT[1], TIP_FAINT[2], TIP_FAINT[3])
    GameTooltip:AddLine("Right-click: remove its lines", TIP_FAINT[1], TIP_FAINT[2], TIP_FAINT[3])
    GameTooltip:Show()
end

function UI:RowTooltip(row)
    -- Only when asked for ("Tooltips on lines"): it covered the game.
    if not PL.settings.tooltips then return end
    if row.kind == "folder" then return self:FolderTooltip(row) end
    local entry = PL:Get(row.entryId)
    if not entry then return end
    local head, sub = Title(entry)
    GameTooltip:SetOwner(row, "ANCHOR_NONE")
    GameTooltip:SetPoint("TOPRIGHT", row, "TOPLEFT", -8, 0)
    if not PL.settings.fullTooltips then
        -- Short: the title (the row cuts a long one off) and where, how long, when. Two lines.
        GameTooltip:SetText(sub and (head .. "  ·  " .. sub) or head, 1, 1, 1)
        local facts = {}
        if entry.zone then facts[#facts + 1] = entry.zone end
        facts[#facts + 1] = Duration(entry.length)
        facts[#facts + 1] = Ago(entry.addedAt)
        GameTooltip:AddLine(table.concat(facts, "  ·  "), TIP_FAINT[1], TIP_FAINT[2], TIP_FAINT[3])
        GameTooltip:Show()
        return
    end
    GameTooltip:SetText(head, 1, 1, 1)
    local tipAccent = T.tip or A
    if sub then GameTooltip:AddLine(sub, tipAccent[1], tipAccent[2], tipAccent[3]) end
    local text = Plain(entry.transcript)
    if text ~= "" then
        if #text > 700 then text = text:sub(1, 700) .. "…" end
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(text, TIP_TEXT[1], TIP_TEXT[2], TIP_TEXT[3], true)
    end
    GameTooltip:AddLine(" ")
    local where = entry.subzone and entry.zone and entry.subzone ~= entry.zone
        and (entry.subzone .. ", " .. entry.zone) or entry.zone
    if where and entry.zoneFrom == "nearby" then
        where = where .. " (from the lines heard around it)"
    elseif where and entry.zoneFrom == "quest" then
        where = where .. " (the quest's zone)"
    elseif where and entry.zoneFrom == "npc" then
        where = where .. " (where the speaker is)"
    elseif where and entry.zoneFrom == "here" then
        where = where .. " (nothing told where it was heard)"
    end
    if where then GameTooltip:AddLine(where, TIP_FAINT[1], TIP_FAINT[2], TIP_FAINT[3], true) end
    GameTooltip:AddLine(("%s  ·  %s  ·  %s"):format(entry.sourceTitle or "Spoken", Duration(entry.length), Ago(entry.addedAt)),
        TIP_FAINT[1], TIP_FAINT[2], TIP_FAINT[3])
    GameTooltip:AddLine("Double-click: play  ·  Shift-click: play from here", TIP_FAINT[1], TIP_FAINT[2], TIP_FAINT[3])
    GameTooltip:AddLine("Drag: reorder  ·  Right-click: remove", TIP_FAINT[1], TIP_FAINT[2], TIP_FAINT[3])
    GameTooltip:Show()
end

function UI:PaintFolder(row)
    local over = row:IsMouseOver() and not self.drag
    local playing = row.folderKey ~= nil and PL:PlayingPlaylist() == row.folderKey
    if playing then
        row.hl:SetColorTexture(A[1], A[2], A[3], over and 0.16 or 0.11)
    else
        row.hl:SetColorTexture(Ink(over and 0.06 or 0))
    end
    row.bar:SetShown(playing)
    row.bar:SetVertexColor(A[1], A[2], A[3], 1)
    row.folderRemove:SetShown(over)
    row.chevron:SetVertexColor(unpack(over and TEXT or DIM))
    row:SetAlpha(1)
end

function UI:PaintRow(row)
    if row.kind == "folder" then return self:PaintFolder(row) end
    local id = row.entryId
    if not id then return end
    local playing = PL:NowPlayingId() == id
    local paused = playing and PL:IsPaused()
    local selected = PL.selected == id
    local over = row:IsMouseOver() and not self.drag
    local dragged = self.drag and self.drag.id == id

    if playing then
        row.hl:SetColorTexture(A[1], A[2], A[3], over and 0.16 or 0.11)
    elseif selected then
        row.hl:SetColorTexture(Ink(over and 0.09 or 0.065))
    else
        row.hl:SetColorTexture(Ink(over and 0.04 or 0))
    end
    row.bar:SetShown(playing or selected)
    row.bar:SetVertexColor(A[1], A[2], A[3], playing and 1 or 0.45)
    row.grip:SetShown(over)
    row.actions:SetShown(over)
    row.time:SetShown(not over)
    row.sub:SetPoint("RIGHT", row, "RIGHT", over and -80 or -16, 0)
    row:SetAlpha(dragged and 0.35 or 1)

    row.play:SetIconName((playing and not paused) and "pause" or "play")
    if playing then row.play:SetTint(A[1], A[2], A[3]) else row.play:SetTint(DIM[1], DIM[2], DIM[3]) end
    row.play.tip = playing and (paused and "Resume" or "Pause") or "Play this line"

    local index = row.index or 0
    row.up:SetEnabled(PL:Neighbour(index, -1) ~= nil)
    row.down:SetEnabled(PL:Neighbour(index, 1) ~= nil)
end

-- Shows a row's line parts or its folder parts.
local LINE_PARTS = { "play", "time" }
local FOLDER_PARTS = { "chevron", "folderIcon", "folderPlay" }
local function Wear(row, kind, indent)
    if row.kind ~= kind or row.indent ~= indent then
        row.kind, row.indent = kind, indent
        for _, part in ipairs(LINE_PARTS) do row[part]:SetShown(kind == "line") end
        for _, part in ipairs(FOLDER_PARTS) do row[part]:SetShown(kind == "folder") end
        if kind ~= "folder" then row.folderRemove:Hide() end
        if kind ~= "line" then row.actions:Hide(); row.grip:Hide() end
        row.title:ClearAllPoints()
        if kind == "folder" then
            row.title:SetPoint("TOPLEFT", row.folderIcon, "TOPRIGHT", 10, 2)
            row.title:SetPoint("RIGHT", row.folderRemove, "LEFT", -8, 0)
            row.sub:SetPoint("RIGHT", row.folderRemove, "LEFT", -8, 0)
        else
            row.play:SetPoint("LEFT", 14 + indent, 0)
            row.grip:SetPoint("LEFT", 3 + indent, 0)
            row.title:SetPoint("TOPLEFT", row.play, "TOPRIGHT", 8, -1)
            row.title:SetPoint("RIGHT", row.time, "LEFT", -8, 0)
        end
    end
end

function UI:BindFolder(row, item)
    Wear(row, "folder", 0)
    local folder = item.folder
    row.entryId, row.index, row.folderKey, row.folder = nil, nil, folder.key, folder
    -- The zone's own icon, as Spoken's Compendium shows it; a folder outline where it has none.
    local texture, crop = PL:ZoneIcon(folder.name, folder.mapID)
    if texture then
        row.folderIcon:SetTexture(texture)
        row.folderIcon:SetTexCoord(unpack(crop or { 0, 1, 0, 1 }))
        row.folderIcon:SetVertexColor(1, 1, 1)
    else
        SetIcon(row.folderIcon, "folder")
        row.folderIcon:SetVertexColor(A[1], A[2], A[3])
    end
    row.title:SetText(Hex(TEXT) .. folder.name .. "|r")
    row.sub:SetText(self:FolderFacts(folder))
    self:PaintFolder(row)
end

--- "8 lines · you are here · playing", for a zone's row and the bar over its lines.
function UI:FolderFacts(folder)
    local facts = Lines(#folder.entries)
    if folder.key ~= PL.NO_ZONE and folder.key == PL:CurrentZone() then
        facts = facts .. "  ·  " .. Hex(A) .. "you are here|r"
    end
    if PL:PlayingPlaylist() == folder.key then
        facts = facts .. "  ·  " .. Hex(A) .. (PL:IsPaused() and "paused" or "playing") .. "|r"
    end
    return facts
end

function UI:BindRow(row, entry, index)
    Wear(row, "line", 0)
    row.folderKey, row.folder = nil, nil
    row.entryId, row.index = entry.id, index
    local head, sub = Title(entry)
    local playing = PL:NowPlayingId() == entry.id
    local color = Hex(playing and HI or TEXT)
    row.title:SetText(color .. head .. "|r" .. (sub and ("  " .. Hex(DIM) .. sub .. "|r") or ""))
    local text = Plain(entry.transcript)
    if #text > 200 then text = text:sub(1, 200) end
    row.sub:SetText(text ~= "" and text or (entry.sourceTitle or ""))
    row.time:SetText(Duration(entry.length))
    self:PaintRow(row)
end

--------------------------------------------------------------------------------
-- Zone playlists: the bar over the list, and moving between the zones and one zone
--------------------------------------------------------------------------------

function UI:BuildCrumb()
    local bar = CreateFrame("Frame", nil, self.frame)
    self.crumb = bar
    bar:SetPoint("TOPLEFT", self.np, "BOTTOMLEFT", 0, 0)
    bar:SetPoint("TOPRIGHT", self.np, "BOTTOMRIGHT", 0, 0)
    bar:SetHeight(CRUMB_H)
    local bg = Fill(bar, "BACKGROUND", Ink(0.05))
    bg:SetAllPoints()
    local line = Fill(bar, "BORDER", Ink(0.08))
    line:SetPoint("BOTTOMLEFT")
    line:SetPoint("BOTTOMRIGHT")
    line:SetHeight(1)
    self.crumbBack = IconButton(bar, "left", 24, "All zones", function() UI:ShowZones() end)
    self.crumbBack:SetPoint("LEFT", 6, 0)
    self.crumbIcon = bar:CreateTexture(nil, "ARTWORK")
    self.crumbIcon:SetSize(20, 20)
    self.crumbTitle = Text(bar, "GameFontNormal", TEXT)
    self.crumbTitle:SetPoint("LEFT", self.crumbIcon, "RIGHT", 8, 0)
    self.crumbInfo = Text(bar, "GameFontDisableSmall", FAINT)
    self.crumbInfo:SetPoint("LEFT", self.crumbTitle, "RIGHT", 8, -1)
    self.crumbReturn = TextButton(bar, "", "left", function() UI:Return() end)
    self.crumbReturn:SetPoint("RIGHT", -6, 0)
    bar:Hide()
end

--- The list sits under the bar while the bar shows, under the player otherwise.
function UI:PlaceList(crumb)
    self.list:ClearAllPoints()
    self.list:SetPoint("TOPLEFT", self.np, "BOTTOMLEFT", 0, crumb and -CRUMB_H or 0)
    self.list:SetPoint("BOTTOMRIGHT", self.frame, "BOTTOMRIGHT", -1, FOOT_H)
end

--- The bar says what the list shows: "Zones", or a zone with the way back to the zones, and
--- after a new line took the list to its zone, the way back to the zone it left.
function UI:UpdateCrumb()
    if not self.crumb then return end
    local shown = PL:Grouped() and not self.settingsShown and PL:Count() > 0
    if self.crumb:IsShown() ~= shown or self.crumbPlaced ~= shown then
        self.crumb:SetShown(shown)
        self:PlaceList(shown)
        self.crumbPlaced = shown
    end
    if not shown then return end
    self:View()
    local folder = self.folder and PL:Folder(self.folder)
    self.crumbIcon:ClearAllPoints()
    local icon, crop
    if folder then
        self.crumbBack:Show()
        self.crumbIcon:SetPoint("LEFT", self.crumbBack, "RIGHT", 2, 0)
        icon, crop = PL:ZoneIcon(folder.name, folder.mapID)
        self.crumbTitle:SetText(folder.name)
        self.crumbInfo:SetText(self:FolderFacts(folder))
    else
        self.crumbBack:Hide()
        self.crumbIcon:SetPoint("LEFT", 12, 0)
        local folders = PL:Folders()
        self.crumbTitle:SetText("Zones")
        self.crumbInfo:SetText(("%d %s  ·  %s"):format(#folders, #folders == 1 and "zone" or "zones", Lines(PL:Count())))
    end
    if icon then
        self.crumbIcon:SetTexture(icon)
        self.crumbIcon:SetTexCoord(unpack(crop or { 0, 1, 0, 1 }))
        self.crumbIcon:SetVertexColor(1, 1, 1)
    else
        SetIcon(self.crumbIcon, "folder")
        self.crumbIcon:SetVertexColor(A[1], A[2], A[3])
    end
    local back = self.returnTo
    local backTo = back and back ~= self.folder and PL:Folder(back)
    if backTo then
        local b = self.crumbReturn
        b.text:SetText("Back to " .. backTo.name)
        b:SetWidth(26 + b.text:GetStringWidth() + 10)
        b:Show()
        self.crumbInfo:SetPoint("RIGHT", b, "LEFT", -8, 0)
    else
        self.crumbReturn:Hide()
        if not backTo then self.returnTo = nil end
        self.crumbInfo:SetPoint("RIGHT", self.crumb, "RIGHT", -10, 0)
    end
end

--- Shows zone `key`'s lines, as a playlist of their own.
function UI:OpenFolder(key)
    self.returnTo = nil
    if self.folder ~= key then
        if self.folder == nil then self.zonesOffset = self.offset end
        self.folder, self.offset = key, 0
    end
    self.openedAt = GetTime()
    GameTooltip:Hide()
    self:Dirty()
    self:Refresh()
end

--- Back to the list of zones, where it was scrolled to.
function UI:ShowZones()
    self.returnTo = nil
    self.folder, self.offset = nil, self.zonesOffset or 0
    self:Dirty()
    self:Refresh()
end

--- Back to the zone a new line took the list away from.
function UI:Return()
    local key = self.returnTo
    self.returnTo = nil
    if key and PL:Folder(key) then self:OpenFolder(key) else self:ShowZones() end
end

--- The player's play-all button plays what the list shows: from the selected line, or the zone
--- shown, or on the zone list every zone; with folders off, from the selected line or the top.
function UI:PlayAll()
    local selected = PL.selected and PL:Get(PL.selected)
    if PL:Grouped() then
        self:View()
        if self.folder then
            if selected and PL:FolderKey(selected) == self.folder then return PL:PlayFrom(selected.id) end
            return PL:PlayFolder(self.folder)
        end
        return PL:PlayFrom(nil)
    end
    PL:PlayFrom(selected and selected.id or nil)
end

function UI:PlayAllTip()
    local selected = PL.selected and PL:Get(PL.selected)
    if PL:Grouped() then
        if not self.folder then return "Play every zone" end
        if selected and PL:FolderKey(selected) == self.folder then return "Play from the selected line" end
        return "Play this zone"
    end
    return selected and "Play from the selected line" or "Play the whole list"
end

function UI:RenderRows()
    if not self.frame:IsShown() or self.settingsShown then return end
    local visible = self:VisibleRows()
    local view = self:View()
    local overflow = #view > visible
    self.offset = math.max(0, math.min(self:MaxOffset(), self.offset))
    local width = self.list:GetWidth() - (overflow and 12 or 0)

    for i = 1, visible do
        local row = self.rows[i] or self:CreateRow()
        self.rows[i] = row
        local item = view[self.offset + i]
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", self.list, "TOPLEFT", 0, -(i - 1) * ROW_H)
        row:SetWidth(width)
        if item and item.kind == "folder" then
            self:BindFolder(row, item)
            row:Show()
        elseif item then
            self:BindRow(row, item.entry, item.index)
            row:Show()
        else
            row.entryId, row.index, row.folderKey, row.folder = nil, nil, nil, nil
            row:Hide()
        end
    end
    for i = visible + 1, #self.rows do
        self.rows[i].entryId, self.rows[i].folderKey = nil, nil
        self.rows[i]:Hide()
    end

    self.empty:SetShown(PL:Count() == 0)
    self.scrollbar:SetShown(overflow)
    self.settingScroll = true
    self.scrollbar:SetMinMaxValues(0, self:MaxOffset())
    self.scrollbar:SetValue(self.offset)
    self.settingScroll = nil
end

--------------------------------------------------------------------------------
-- Drag to reorder
--------------------------------------------------------------------------------

function UI:BeginDrag(row)
    if row.kind ~= "line" or not row.entryId or self.drag then return end
    -- A line lands among its own folder's lines (all of them, with folders off): the view slots
    -- from its folder's first line to its last.
    local view, from, first, last = self:View(), nil, nil, nil
    local key = PL:Grouped() and PL:FolderKey(PL:Get(row.entryId)) or nil
    for i, item in ipairs(view) do
        if item.kind == "line" and (key == nil or item.folder == key) then
            first = first or i
            last = i
            if item.entry.id == row.entryId then from = i end
        end
    end
    if not from then return end
    GameTooltip:Hide()
    self.drag = { id = row.entryId, from = from, first = first, last = last, lastScroll = 0 }
    self.ghost:SetWidth(row:GetWidth())
    self.ghost.text:SetText(row.title:GetText())
    self.ghost:Show()
    self.dropLine:SetWidth(row:GetWidth() - 16)
    self.list:SetScript("OnUpdate", function() UI:UpdateDrag() end)
    self:RenderRows()
end

function UI:UpdateDrag()
    local drag = self.drag
    if not drag then return end
    if not IsMouseButtonDown("LeftButton") then return self:EndDrag(true) end

    local list = self.list
    local _, cy = GetCursorPosition()
    cy = cy / list:GetEffectiveScale()
    local height = list:GetHeight()
    local rel = (list:GetTop() or 0) - cy
    local visible = self:VisibleRows()

    -- Near an edge, the list scrolls under the line being dragged.
    local now = GetTime()
    if now - drag.lastScroll > 0.08 then
        if rel < 18 and self.offset > 0 then
            drag.lastScroll = now; self:ScrollTo(self.offset - 1)
        elseif rel > height - 18 and self.offset < self:MaxOffset() then
            drag.lastScroll = now; self:ScrollTo(self.offset + 1)
        end
    end

    -- The view position the line would land before, kept inside its folder.
    local slot = math.floor(rel / ROW_H + 0.5)
    slot = math.max(0, math.min(visible, slot))
    drag.to = math.max(drag.first, math.min(drag.last + 1, self.offset + slot + 1))
    local shownSlot = drag.to - self.offset - 1

    self.dropLine:ClearAllPoints()
    self.dropLine:SetPoint("TOPLEFT", list, "TOPLEFT", 8, -(shownSlot * ROW_H) + 1)
    local valid = drag.to ~= drag.from and drag.to ~= drag.from + 1
        and shownSlot >= 0 and shownSlot <= visible
    self.dropLine:SetShown(valid)

    local y = math.max(0, math.min(height - ROW_H, rel - ROW_H / 2))
    self.ghost:ClearAllPoints()
    self.ghost:SetPoint("TOPLEFT", list, "TOPLEFT", 0, -y)
end

function UI:EndDrag(drop)
    local drag = self.drag
    if not drag then return end
    self.drag = nil
    self.list:SetScript("OnUpdate", nil)
    self.ghost:Hide()
    self.dropLine:Hide()
    local from = PL:IndexOf(drag.id)
    local to
    if drop and from and drag.to and drag.to ~= drag.from and drag.to ~= drag.from + 1 then
        -- From a place in the view to a place in the whole list: before the line it lands on,
        -- or just after the folder's last line.
        local view = self:View()
        local target = view[math.min(drag.to, drag.last)]
        local at = target and target.kind == "line" and PL:IndexOf(target.entry.id)
        if at then to = drag.to > drag.last and at + 1 or at end
    end
    if to then
        PL:Move(from, to)
    else
        self:RenderRows()
    end
end

--------------------------------------------------------------------------------
-- Settings
--------------------------------------------------------------------------------

function UI:BuildSettings()
    local f = self.frame
    local scroll = CreateFrame("ScrollFrame", nil, f)
    self.settings = scroll
    scroll:SetPoint("TOPLEFT", self.np, "BOTTOMLEFT", 0, 0)
    scroll:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -1, FOOT_H)
    scroll:Hide()
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(DEFAULT_W, 600)
    scroll:SetScrollChild(content)
    self.settingsContent = content
    scroll:EnableMouseWheel(true)
    scroll:SetScript("OnMouseWheel", function(s, delta)
        local max = math.max(0, content:GetHeight() - s:GetHeight())
        s:SetVerticalScroll(math.max(0, math.min(max, s:GetVerticalScroll() - delta * 30)))
    end)
    scroll:SetScript("OnSizeChanged", function(s, w) content:SetWidth(w) end)

    local S = PL.settings
    local y = -16
    local PAD = 18
    local function Place(widget, h, indent)
        widget:SetPoint("TOPLEFT", content, "TOPLEFT", PAD + (indent or 0), y)
        widget:SetPoint("RIGHT", content, "RIGHT", -PAD, 0)
        y = y - h
    end
    local function Heading(label)
        local fs = Text(content, "GameFontNormalSmall", { A[1], A[2], A[3] })
        fs:SetText(label:upper())
        Place(fs, 22)
        return fs
    end

    -- The look, first: picking one builds the window again, and this stays in view when it does.
    Heading("Look")
    self.themeChecks = {}
    for _, key in ipairs(THEME_ORDER) do
        local theme = THEMES[key]
        local c = Check(content, theme.name, function() return UI.theme == key end,
            function() PL:SetSetting("theme", key) end, theme.about)
        Place(c, 24)
        self.themeChecks[#self.themeChecks + 1] = c
    end
    y = y - 10

    Heading("History")

    -- Lines to keep: a slider from 10 to 1000, or no limit at all.
    local keepLabel = Text(content, "GameFontHighlightSmall", TEXT)
    keepLabel:SetText("Lines to keep")
    keepLabel:SetPoint("TOPLEFT", content, "TOPLEFT", PAD, y)
    local keepValue = Text(content, "GameFontHighlightSmall", { A[1], A[2], A[3] }, "RIGHT")
    keepValue:SetPoint("TOPRIGHT", content, "TOPRIGHT", -PAD, y)
    y = y - 20

    local slider = CreateFrame("Slider", nil, content)
    slider:SetOrientation("HORIZONTAL")
    slider:SetHeight(16)
    Place(slider, 26)
    local sTrack = Fill(slider, "BACKGROUND", Ink(0.10))
    sTrack:SetHeight(4)
    sTrack:SetPoint("LEFT")
    sTrack:SetPoint("RIGHT")
    slider:SetThumbTexture("Interface\\Buttons\\WHITE8X8")
    local sThumb = slider:GetThumbTexture()
    sThumb:SetVertexColor(A[1], A[2], A[3], 1)
    sThumb:SetSize(10, 14)
    slider:SetMinMaxValues(PL.MAX_MIN, PL.MAX_MAX)
    slider:SetValueStep(10)
    if slider.SetObeyStepOnDrag then slider:SetObeyStepOnDrag(true) end
    slider:EnableMouseWheel(true)
    slider:SetScript("OnMouseWheel", function(s, delta) s:SetValue(s:GetValue() + delta * 10) end)

    local unlimited
    local function UpdateKeep()
        if S.unlimited then
            keepValue:SetText("No limit")
        else
            keepValue:SetText(tostring(PL:Limit()))
        end
        if S.unlimited then slider:Disable() else slider:Enable() end
        slider:SetAlpha(S.unlimited and 0.35 or 1)
        if unlimited then unlimited:Update() end
    end
    slider:SetScript("OnValueChanged", function(_, value)
        if UI.loadingSettings then return end
        value = math.floor(value / 10 + 0.5) * 10
        if value ~= S.maxLines then PL:SetSetting("maxLines", value) end
        UpdateKeep()
    end)

    unlimited = Check(content, "No limit", function() return S.unlimited end,
        function(v) PL:SetSetting("unlimited", v); UpdateKeep() end,
        "Keep every line. They are saved with your settings, so a very long list makes logging in a little slower.")
    Place(unlimited, 24)

    local note = Text(content, "GameFontDisableSmall", FAINT)
    note:SetWordWrap(true)
    note:SetText("When the list is full, the oldest lines are removed first.")
    Place(note, 30)

    local checks = {}
    local function Option(label, key, tip)
        local c = Check(content, label, function() return S[key] end, function(v) PL:SetSetting(key, v) end, tip)
        Place(c, 24)
        checks[#checks + 1] = c
    end
    Option("Add new lines at the top", "newestOnTop", "Off: new lines go to the bottom, like a playlist.")
    Option("Keep one copy of a repeated line", "replaceRepeats",
        "Hearing a line again moves it to the newest place instead of adding it twice.")
    Option("Follow new lines", "followNew",
        "Show each new line as it is added. With folders on, the list switches to its zone.")
    Option("Folders by zone", "folders",
        "Lines go in a folder for the zone they were heard in. Off: one list.")
    Option("Tooltips on lines", "tooltips",
        "Hovering a line or a folder shows a tooltip: its title, zone and length.")
    Option("Full text on hover", "fullTooltips",
        "With tooltips on, a line's tooltip shows its whole text too.")

    y = y - 10
    Heading("Window")
    Option("Minimap button", "minimapButton",
        "Left-click shows or hides the playlist. Playlist is also in the menu of Spoken's own button.")
    Option("Button on Spoken's player", "spokenButton",
        "Adds a Playlist button to Spoken's player: in the row under the subtitles, or beside the line in Spoken's windows.")

    -- Background opacity: how much of the game shows through behind the list.
    local opLabel = Text(content, "GameFontHighlightSmall", TEXT)
    opLabel:SetText("Background opacity")
    opLabel:SetPoint("TOPLEFT", content, "TOPLEFT", PAD, y - 4)
    local opValue = Text(content, "GameFontHighlightSmall", { A[1], A[2], A[3] }, "RIGHT")
    opValue:SetPoint("TOPRIGHT", content, "TOPRIGHT", -PAD, y - 4)
    y = y - 24
    local opSlider = CreateFrame("Slider", nil, content)
    opSlider:SetOrientation("HORIZONTAL")
    opSlider:SetHeight(16)
    Place(opSlider, 26)
    local opTrack = Fill(opSlider, "BACKGROUND", Ink(0.10))
    opTrack:SetHeight(4)
    opTrack:SetPoint("LEFT")
    opTrack:SetPoint("RIGHT")
    opSlider:SetThumbTexture("Interface\\Buttons\\WHITE8X8")
    local opThumb = opSlider:GetThumbTexture()
    opThumb:SetVertexColor(A[1], A[2], A[3], 1)
    opThumb:SetSize(10, 14)
    opSlider:SetMinMaxValues(PL.OPACITY_MIN * 100, 100)
    opSlider:SetValueStep(5)
    if opSlider.SetObeyStepOnDrag then opSlider:SetObeyStepOnDrag(true) end
    opSlider:EnableMouseWheel(true)
    opSlider:SetScript("OnMouseWheel", function(s, delta) s:SetValue(s:GetValue() + delta * 5) end)
    local function ShowOpacity()
        opValue:SetText(("%d%%"):format(math.floor((tonumber(S.opacity) or 1) * 100 + 0.5)))
    end
    opSlider:SetScript("OnValueChanged", function(_, value)
        if UI.loadingSettings then return end
        value = math.floor(value / 5 + 0.5) * 5 / 100
        if value ~= S.opacity then PL:SetSetting("opacity", value) end
        ShowOpacity()
    end)
    self.opacitySlider, self.ShowOpacity = opSlider, ShowOpacity

    y = y - 10
    Heading("Keep lines from")
    self.partsTop = y
    self.partChecks = {}
    self.settingsChecks = checks
    self.UpdateKeep = UpdateKeep
    self.keepSlider = slider
    content:SetHeight(-y + 200)
end

function UI:BuildPartChecks()
    local content = self.settingsContent
    for _, c in ipairs(self.partChecks) do c:Hide() end
    local y = self.partsTop
    local parts = PL:SpokenParts()
    for i, part in ipairs(parts) do
        local c = self.partChecks[i]
        if not c then
            c = Check(content, "", function() return not PL.settings.ignore[c.key] end, function(v)
                PL.settings.ignore[c.key] = (not v) and true or nil
            end)
            self.partChecks[i] = c
        end
        c.key = part.key
        c.text:SetText(part.title)
        c:ClearAllPoints()
        c:SetPoint("TOPLEFT", content, "TOPLEFT", 18, y)
        c:SetPoint("RIGHT", content, "RIGHT", -18, 0)
        c:Update()
        c:Show()
        y = y - 24
    end
    if #parts == 0 then
        if not self.noParts then
            self.noParts = Text(content, "GameFontDisableSmall", FAINT)
            self.noParts:SetPoint("TOPLEFT", content, "TOPLEFT", 18, y)
            self.noParts:SetText("Spoken's parts appear here once they have loaded.")
        end
        self.noParts:Show()
        y = y - 24
    elseif self.noParts then
        self.noParts:Hide()
    end
    content:SetHeight(-y + 16)
end

function UI:ShowSettings(show)
    self.settingsShown = show and true or false
    self.settings:SetShown(self.settingsShown)
    self.list:SetShown(not self.settingsShown)
    self:UpdateCrumb()
    self.gear:SetTint(show and A[1] or DIM[1], show and A[2] or DIM[2], show and A[3] or DIM[3])
    self.clearBtn:SetShown(not self.settingsShown)
    self.doneBtn:SetShown(self.settingsShown)
    if self.settingsShown then
        self.loadingSettings = true
        self.keepSlider:SetValue(tonumber(PL.settings.maxLines) or 100)
        self.opacitySlider:SetValue((tonumber(PL.settings.opacity) or 1) * 100)
        self.loadingSettings = nil
        self.ShowOpacity()
        self.UpdateKeep()
        for _, c in ipairs(self.settingsChecks) do c:Update() end
        for _, c in ipairs(self.themeChecks) do c:Update() end
        self:BuildPartChecks()
        self.settings:SetVerticalScroll(0)
    else
        self:RenderRows()
    end
end

--------------------------------------------------------------------------------
-- Footer
--------------------------------------------------------------------------------

function UI:BuildFooter()
    local f = self.frame
    local foot = CreateFrame("Frame", nil, f)
    foot:SetPoint("BOTTOMLEFT", 1, 1)
    foot:SetPoint("BOTTOMRIGHT", -1, 1)
    foot:SetHeight(FOOT_H - 1)
    local line = Fill(foot, "BORDER", Ink(0.06))
    line:SetPoint("TOPLEFT")
    line:SetPoint("TOPRIGHT")
    line:SetHeight(1)

    self.clearBtn = TextButton(foot, "Clear", "trash", function()
        if PL:Count() > 0 then StaticPopup_Show("SPOKENPLAYLIST_CLEAR") end
    end)
    self.clearBtn:SetPoint("LEFT", 6, 0)
    self.doneBtn = TextButton(foot, "Done", nil, function() UI:ShowSettings(false) end)
    self.doneBtn:SetPoint("LEFT", 6, 0)
    self.doneBtn:Hide()

    local grip = CreateFrame("Button", nil, foot)
    grip:SetSize(16, 16)
    grip:SetPoint("BOTTOMRIGHT", -2, 2)
    local gt = grip:CreateTexture(nil, "ARTWORK")
    gt:SetAllPoints()
    SetIcon(gt, "resize")
    gt:SetVertexColor(unpack(FAINT))
    grip:SetScript("OnEnter", function() gt:SetVertexColor(unpack(TEXT)) end)
    grip:SetScript("OnLeave", function() gt:SetVertexColor(unpack(FAINT)) end)
    grip:SetScript("OnMouseDown", function() f:StartSizing("BOTTOMRIGHT") end)
    grip:SetScript("OnMouseUp", function()
        f:StopMovingOrSizing()
        UI:SavePosition()
        UI:Layout()
    end)

    self.hint = Text(foot, "GameFontDisableSmall", FAINT, "RIGHT")
    self.hint:SetPoint("RIGHT", grip, "LEFT", -6, 0)
    self.hint:SetPoint("LEFT", self.clearBtn, "RIGHT", 8, 0)
end

--------------------------------------------------------------------------------
-- Keeping it current
--------------------------------------------------------------------------------

function UI:Layout()
    if not self.frame:IsShown() then return end
    self:ScrollTo(self.offset)
end

function UI:Refresh()
    if not self.frame or not self.frame:IsShown() then return end
    local n, limit = PL:Count(), PL:Limit()
    self.count:SetText(limit and ("%d / %d"):format(n, limit) or tostring(n))
    local zones = PL:Grouped() and self:View() and self.folder == nil
    self.hint:SetText(n == 0 and "" or zones and "Click a zone to open its playlist" or "Double-click to play · drag to reorder")
    self:UpdateNowPlaying()
    self:UpdateCrumb()
    self:RenderRows()
end

function UI:OnChange(what, entry)
    if not self.frame then return end
    if what == "playback" then
        if not self.frame:IsShown() then return end
        self:UpdateNowPlaying()
        for _, row in ipairs(self.rows) do
            if row:IsShown() and row.kind == "line" and row.entryId then
                local e, index = PL:Get(row.entryId)
                if e then self:BindRow(row, e, index) end
            elseif row:IsShown() and row.kind == "folder" and row.folder then
                self:BindFolder(row, { folder = row.folder })
            end
        end
        self:UpdateCrumb()
        return
    end
    -- Anything else may change what is listed.
    self:Dirty()
    if what == "added" and entry and PL.settings.followNew and not self.drag then
        -- With folders on, a new line takes the list to its zone's playlist. Where that leaves
        -- another zone the player was in, the bar offers the way back to it.
        local key = PL:Grouped() and PL:FolderKey(entry)
        if key and self.folder ~= key then
            if self.returnTo == nil and self.folder ~= nil then self.returnTo = self.folder end
            if self.folder == nil then self.zonesOffset = self.offset end
            self.folder, self.offset = key, 0
        end
        self:Refresh()
        self:EnsureVisible(self:ViewIndexOf(entry.id))
        return
    end
    if what == "settings" and entry == "opacity" then
        self:ApplyOpacity()
        return
    end
    if what == "settings" and entry == "theme" then
        if PL.settings.theme ~= self.theme then self:Rebuild() end
        return
    end
    if what == "settings" and self.settingsShown then
        local n, limit = PL:Count(), PL:Limit()
        self.count:SetText(limit and ("%d / %d"):format(n, limit) or tostring(n))
        return
    end
    self:Refresh()
end
