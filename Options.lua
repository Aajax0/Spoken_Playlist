-- Spoken: Playlist — its page in the game's settings, as a tab on Spoken's own
-- (Game Menu -> Options -> AddOns -> Spoken -> Playlist), beside Quests, Places and the rest.
--
-- Built with Spoken's page builder, the global SpokenLayout (Spoken's UI/Layout.lua), and added
-- with Spoken:AddSettingsPage, the way Spoken's own parts add theirs, so the page looks and
-- behaves like them. Both are module tier and may change: where either is missing, or building
-- the page fails, there is no page and the gear opens the settings inside the playlist window.

local ADDON, ns = ...
local PL = ns.PL

local Options = {}
ns.Options = Options

-- The game's settings list sets its rows 25 in from the canvas's left.
local INDENT = 25
-- After Bosses (5) and World Chatter (5.5), before Developer (6) and Contribute (7).
local ORDER = 5.7

local function Get(key) return function() return PL.settings[key] end end
local function Set(key) return function(value) PL:SetSetting(key, value) end end

function Options:Build(Layout)
    local UI = ns.UI
    local words = (type(Spoken.Words) == "function" and Spoken:Words()) or {}

    -- Parentless, with `.name` set, is the shape the Settings API expects.
    local panel = CreateFrame("Frame")
    panel.name = "Spoken Playlist"
    local scroller = Layout.Scroll(panel)
    local content = scroller.child
    local layout = Layout.New(content, INDENT, -16)
    local function refresh() layout:Refresh() end

    layout:Intro(PL.MEDIA .. "Logo", "Playlist")

    layout:Section("Window")
    layout:Button("Open the playlist", 200, function() PL:Show() end,
        "Also /spl, the minimap button, or the Playlist button on Spoken's player.")
    if UI and UI.THEMES and UI.THEME_ORDER then
        layout:Dropdown("Look", "How the playlist window is drawn.", UI.THEME_ORDER,
            function() return UI.theme or UI:UseTheme(PL.settings.theme) end, Set("theme"), nil,
            function(key) return UI.THEMES[key] and UI.THEMES[key].name or tostring(key) end)
    end
    layout:Slider("Background opacity", PL.OPACITY_MIN, 1, 0.05,
        function()
            local n = tonumber(PL.settings.opacity) or 1
            return math.max(PL.OPACITY_MIN, math.min(1, n))
        end,
        Set("opacity"), nil, Layout.Percent,
        "How solid the window's background is. Lower lets the game show through; the text and buttons stay solid.")
    layout:Checkbox("Minimap button", "Left-click shows or hides the playlist; right-click opens these settings.",
        Get("minimapButton"), Set("minimapButton"))
    layout:Checkbox("Button on Spoken's player",
        "Adds a Playlist button to Spoken's player: in the row under the subtitles, or beside the line in Spoken's windows.",
        Get("spokenButton"), Set("spokenButton"))

    -- Keys, set right here as Spoken's own page sets its keys (Spoken's UI/Options.lua): click the
    -- field, press a key; right-click clears it. They are the same bindings the game lists under
    -- Key Bindings -> Spoken: Playlist (Bindings.xml).
    if type(layout.Key) == "function" and SetBinding and GetBindingKey then
        layout:Section("Keys")
        local function KeyText(key)
            return (GetBindingText and GetBindingText(key)) or key
        end
        local function Bind(name, key)
            if InCombatLockdown and InCombatLockdown() then
                if UIErrorsFrame then UIErrorsFrame:AddMessage("Keys cannot be changed in combat.", 1, 0.1, 0.1) end
                return
            end
            -- The action's old keys go, so it has the one it was given.
            for _, previous in ipairs({ GetBindingKey(name) }) do SetBinding(previous, nil) end
            if key then SetBinding(key, name) end
            if SaveBindings then SaveBindings(GetCurrentBindingSet and GetCurrentBindingSet() or 1) end
            layout:Refresh()
        end
        for _, binding in ipairs(PL.BINDINGS) do
            local name, label = binding[1], binding[2]
            layout:Key(label, function()
                local key = GetBindingKey(name)
                if not key then return "off", "Not set" end
                return "key", KeyText(key)
            end, function(key)
                -- A key the game or another add-on uses already is asked about, not taken.
                local taken = key and GetBindingAction and GetBindingAction(key)
                if taken and taken ~= "" and taken ~= name then
                    Layout.Confirm(("%s is used for \"%s\". Use it for \"%s\" instead?"):format(
                            KeyText(key), _G["BINDING_NAME_" .. taken] or taken, label),
                        "Replace", words.CANCEL or CANCEL or "Cancel", function() Bind(name, key) end)
                    return
                end
                Bind(name, key)
            end, "Click, then press the key to use. Right-click to clear it.", { press = "Press a key..." })
        end
    end

    layout:Section("History")
    local keep = layout:Slider("Lines to keep", PL.MAX_MIN, PL.MAX_MAX, 10,
        function()
            local n = tonumber(PL.settings.maxLines) or 100
            return math.max(PL.MAX_MIN, math.min(PL.MAX_MAX, n))
        end,
        Set("maxLines"), nil,
        Layout.Number or function(value) return tostring(math.floor(value + 0.5)) end,
        "When the list is full, the oldest lines are removed first.")
    layout:Checkbox("No limit",
        "Keep every line. They are saved with your settings, so a very long list makes logging in a little slower.",
        Get("unlimited"), Set("unlimited"), refresh)
    if keep then layout:Requires(keep, function() return not PL.settings.unlimited end, "No limit is on.") end
    layout:Checkbox("Add new lines at the top", "Off: new lines go to the bottom, like a playlist.",
        Get("newestOnTop"), Set("newestOnTop"))
    layout:Checkbox("Keep one copy of a repeated line",
        "Hearing a line again moves it to the newest place instead of adding it twice.",
        Get("replaceRepeats"), Set("replaceRepeats"))
    layout:Checkbox("Follow new lines",
        "Show each new line as it is added. With folders on, the list switches to its zone's playlist, with a button back to the zone you had open.",
        Get("followNew"), Set("followNew"))
    layout:Checkbox("Folders by zone",
        "Lines go in a folder for the zone they were heard in, so you can replay a zone's lines from anywhere. Off: one list.",
        Get("folders"), Set("folders"))
    layout:Checkbox("Tooltips on lines",
        "Hovering a line or a folder shows a tooltip: its title, zone and length. Off: no tooltip.",
        Get("tooltips"), Set("tooltips"), refresh)
    layout:Indent()
    local full = layout:Checkbox("Full text on hover",
        "The tooltip shows the line's whole text and the mouse actions too.",
        Get("fullTooltips"), Set("fullTooltips"))
    layout:Outdent()
    if full then layout:Requires(full, function() return PL.settings.tooltips == true end, "Tooltips on lines is off.") end

    local parts = PL:SpokenParts()
    if #parts > 0 then
        layout:Section("Keep lines from")
        for _, part in ipairs(parts) do
            local key = part.key
            layout:Checkbox(part.title, nil,
                function() return not PL.settings.ignore[key] end,
                function(value)
                    PL.settings.ignore[key] = (not value) and true or nil
                    PL:Changed("settings", "ignore")
                end)
        end
    end

    layout:Section("Playlist")
    layout:Button("Clear the playlist", 200, function()
        Layout.Confirm("Remove every line from your Spoken playlist?", "Clear", words.CANCEL or CANCEL or "Cancel",
            function() PL:Clear() end)
    end)

    layout:Defaults(function()
        Layout.Confirm("Put the Playlist settings back to their defaults? Your lines are kept.",
            words.MODULE_RESET or "Reset", words.CANCEL or CANCEL or "Cancel",
            function()
                PL:ResetSettings()
                layout:Refresh()
            end)
    end)

    layout:Refresh()
    -- Drawn again each time it is opened: the window's own settings change the same values.
    content:SetScript("OnShow", refresh)
    scroller:SetContentHeight(layout:Height() + 40)

    self.panel, self.layout = panel, layout
    self.page = Spoken:AddSettingsPage(panel, "Playlist", ORDER, layout, scroller)
end

--- Build the page, once, if this Spoken can take one. Returns whether there is a page.
function Options:Setup()
    if self.page then return true end
    if self.tried then return false end
    self.tried = true
    local Layout = rawget(_G, "SpokenLayout")
    if type(Layout) ~= "table" or type(Layout.Scroll) ~= "function" or type(Layout.New) ~= "function"
        or type(Layout.Confirm) ~= "function"
        or type(_G.Spoken) ~= "table" or type(Spoken.AddSettingsPage) ~= "function" then
        return false
    end
    local ok, err = pcall(self.Build, self, Layout)
    if not ok then
        self.page, self.error = nil, err
        return false
    end
    return self.page ~= nil
end

--- Open the page. False where there is none or the game would not open it (then the caller
--- shows the settings in the playlist window instead).
function Options:Open()
    local page = self.page
    if type(page) ~= "table" or type(page.Open) ~= "function" then return false end
    local ok, opened = pcall(page.Open)
    return ok and opened and true or false
end
