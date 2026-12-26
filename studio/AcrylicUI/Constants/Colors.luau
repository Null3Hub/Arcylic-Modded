--[[
    AcrylicUI - Color Constants

    Default theme colors for the UI library.
    Supports dark mode with acrylic/glass aesthetics.
    Provides a runtime-applicable theme system via SetTheme/ResetTheme.
]]

local function deepCopy(t)
    local copy = {}
    for k, v in pairs(t) do
        if type(v) == "table" then
            copy[k] = deepCopy(v)
        else
            copy[k] = v
        end
    end
    return copy
end

local function deepMerge(base, overrides)
    local result = deepCopy(base)
    for key, value in pairs(overrides) do
        if type(value) == "table" and type(result[key]) == "table" then
            result[key] = deepMerge(result[key], value)
        else
            result[key] = value
        end
    end
    return result
end

local Colors = {
    -- Primary colors (original monochrome black & white acrylic palette)
    Background = Color3.fromRGB(12, 12, 12),
    Canvas = Color3.fromRGB(16, 16, 16),
    Secondary = Color3.fromRGB(20, 20, 20),
    SurfaceElevated = Color3.fromRGB(30, 30, 30),
    Border = Color3.fromRGB(39, 39, 39),

    -- Text colors
    Text = Color3.fromRGB(255, 255, 255),
    TextDark = Color3.fromRGB(115, 115, 115),
    TextFade = Color3.fromRGB(72, 72, 72),

    -- Accent colors (monochrome white default; runtime SetTheme supported)
    Accent = Color3.fromRGB(255, 255, 255),
    AccentSurface = Color3.fromRGB(30, 30, 30),
    AccentBorder = Color3.fromRGB(76, 76, 76),
    Success = Color3.fromRGB(255, 255, 255),
    Link = Color3.fromRGB(215, 215, 215),

    -- Toggle specific colors
    Toggle = {
        Enabled = Color3.fromRGB(255, 255, 255),
        Disabled = Color3.fromRGB(32, 32, 32),
        Circle = Color3.fromRGB(20, 20, 20),
    },

    -- Notification specific colors
    Notification = {
        Background = Color3.fromRGB(11, 11, 11),
        Border = Color3.fromRGB(26, 26, 26),
        Timer = Color3.fromRGB(255, 255, 255),
    },

    -- Window control colors
    CloseHover = Color3.fromRGB(255, 100, 100),
    ResizeHandle = Color3.fromRGB(205, 205, 205),
    Scrollbar = Color3.fromRGB(60, 60, 60),
}

-- Frozen snapshot of factory defaults for ResetTheme
Colors._defaults = deepCopy(Colors)

-- Theme change subscribers (kept outside table fields copied by Snapshot/ResetTheme)
local _themeListeners: { [number]: (theme: { [string]: any }) -> () } = {}
local _nextListenerId = 0

local function emitThemeChanged()
    local snapshot = Colors:Snapshot()
    for _, listener in pairs(_themeListeners) do
        task.spawn(function()
            local ok, err = pcall(listener, snapshot)
            if not ok then
                warn("[AcrylicUI] Theme listener error: " .. tostring(err))
            end
        end)
    end
end

--[[
    Subscribes to runtime theme changes triggered by SetTheme or ResetTheme.

    @param callback (theme: table) -> ()
    @return { Disconnect: () -> () }
]]
function Colors:OnThemeChanged(callback: (theme: { [string]: any }) -> ()): { Disconnect: () -> () }
    _nextListenerId += 1
    local listenerId = _nextListenerId
    _themeListeners[listenerId] = callback

    local disconnected = false
    return {
        Disconnect = function()
            if disconnected then
                return
            end
            disconnected = true
            _themeListeners[listenerId] = nil
        end,
    }
end

--[[
    Applies a partial theme override to the active Colors table.
    Nested tables (Toggle, Notification) are deep-merged.

    @param overrides table - Partial color overrides
]]
function Colors:SetTheme(overrides: { [string]: any })
    if not overrides then
        return
    end

    for key, value in pairs(overrides) do
        if key == "_defaults" then
            continue
        end
        if type(value) == "table" and type(self[key]) == "table" then
            self[key] = deepMerge(self[key], value)
        else
            self[key] = value
        end
    end

    if typeof(overrides.Accent) == "Color3" then
        local accent: Color3 = overrides.Accent
        local isFactoryWhite = math.abs(accent.R - 1) < 0.01
            and math.abs(accent.G - 1) < 0.01
            and math.abs(accent.B - 1) < 0.01

        local toggleOverride = if type(overrides.Toggle) == "table" then overrides.Toggle else nil
        if not (toggleOverride and toggleOverride.Enabled ~= nil) then
            self.Toggle.Enabled = accent
        end
        if not (toggleOverride and toggleOverride.Circle ~= nil) then
            local luminance = 0.2126 * accent.R + 0.7152 * accent.G + 0.0722 * accent.B
            self.Toggle.Circle = if luminance > 0.68
                then Color3.fromRGB(20, 20, 20)
                else Color3.fromRGB(255, 255, 255)
        end

        if overrides.Success == nil then
            self.Success = accent
        end
        if overrides.Link == nil then
            self.Link = if isFactoryWhite
                    and self._defaults
                    and self._defaults.Link
                then self._defaults.Link
                else accent
        end
        if overrides.AccentBorder == nil then
            self.AccentBorder = if isFactoryWhite
                    and self._defaults
                    and self._defaults.AccentBorder
                then self._defaults.AccentBorder
                else self.Border:Lerp(accent, 0.72)
        end
        if overrides.AccentSurface == nil then
            self.AccentSurface = if isFactoryWhite
                    and self._defaults
                    and self._defaults.AccentSurface
                then self._defaults.AccentSurface
                else self.Secondary:Lerp(accent, 0.22)
        end

        local notifOverride = if type(overrides.Notification) == "table"
            then overrides.Notification
            else nil
        if not (notifOverride and notifOverride.Timer ~= nil) then
            self.Notification.Timer = accent
        end
    end

    emitThemeChanged()
end

--[[
    Restores all colors to the factory defaults captured at load time.
]]
function Colors:ResetTheme()
    for key, value in pairs(self._defaults) do
        if key == "_defaults" then
            continue
        end
        if type(value) == "table" then
            self[key] = deepCopy(value)
        else
            self[key] = value
        end
    end

    emitThemeChanged()
end

--[[
    Returns a standalone copy of the current theme without the methods.

    @return table - Snapshot of current color values
]]
function Colors:Snapshot(): { [string]: any }
    local snapshot = {}
    for key, value in pairs(self) do
        if key == "_defaults" or type(value) == "function" then
            continue
        end
        if type(value) == "table" then
            snapshot[key] = deepCopy(value)
        else
            snapshot[key] = value
        end
    end
    return snapshot
end

return Colors
