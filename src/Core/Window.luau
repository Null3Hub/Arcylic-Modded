--[[
    AcrylicUI - Window Component

    The main window container with dragging, resizing, and minimize support.
]]

local Services = require(script.Parent.Parent.Utils.Services)
local Create = require(script.Parent.Parent.Utils.Create)
local Tween = require(script.Parent.Parent.Utils.Tween)
local Draggable = require(script.Parent.Parent.Utils.Draggable)
local SmartAlign = require(script.Parent.Parent.Utils.SmartAlign)
local Tooltip = require(script.Parent.Parent.Utils.Tooltip)
local Device = require(script.Parent.Parent.Utils.Device)
local Colors = require(script.Parent.Parent.Constants.Colors)
local Sizes = require(script.Parent.Parent.Constants.Sizes)
local Fonts = require(script.Parent.Parent.Constants.Fonts)
local Defaults = require(script.Parent.Parent.Constants.Defaults)
local Icons = require(script.Parent.Parent.Constants.Icons)
local Layers = require(script.Parent.Parent.Constants.Layers)

local AcrylicBlur = require(script.Parent.AcrylicBlur)
local Notification = require(script.Parent.Notification)
local DynamicIsland = require(script.Parent.Parent.Components.DynamicIsland)
local TrackerCard = require(script.Parent.Parent.Components.TrackerCard)
local ConfigEncryption = require(script.Parent.Parent.Utils.ConfigEncryption)
local RandomString = require(script.Parent.Parent.Utils.RandomString)

local Window = {}
Window.__index = Window

Window._sharedScreenGui = nil
Window._sharedScreenGuiCount = 0
Window._sharedScreenGuiParent = nil

local function safeGet(name: string): (...any) -> ...any?
    local sources = {}

    local ok, env = pcall(function()
        local genv = rawget(_G, "getgenv")
        if type(genv) == "function" then
            return genv()
        end
        return nil
    end)
    if ok and type(env) == "table" then
        table.insert(sources, env)
    end

    ok, env = pcall(function()
        if type(getfenv) == "function" then
            return getfenv()
        end
        return nil
    end)
    if ok and type(env) == "table" then
        table.insert(sources, env)
    end

    table.insert(sources, _G)

    for _, src in ipairs(sources) do
        local fn = src[name]
        if type(fn) == "function" then
            return fn
        end
    end

    return nil
end

local writeFile = safeGet("writefile")
local readFile = safeGet("readfile")
local isFile = safeGet("isfile")
local makeFolder = safeGet("makefolder")
local isFolder = safeGet("isfolder")
local listFiles = safeGet("listfiles")
local deleteFile = safeGet("delfile")

export type WindowConfig = {
    Title: string?,
    WelcomeText: string?,
    Subtitle: string?,
    SearchPlaceholder: string?,
    HelpText: string?,
    OnHelp: (() -> ())?,
    OnSettings: (() -> ())?,
    Logo: string?,
    Size: { Width: number, Height: number }?,
    ToggleKey: Enum.KeyCode?,
    ConfigFolder: string?,
    ClampToViewport: boolean?,
    UnlockMouse: boolean?,
    Parent: Instance?,
}

local WindowDefaults = Defaults.Window or {}
local ConfigDefaults = Defaults.Config or {}
local NotificationDefaults = Defaults.Notification or {}
local MessageDefaults = Defaults.Messages or {}
local CommonDefaults = Defaults.Components and Defaults.Components.Common or {}
local ConfigUIDefaults = (Defaults.Components and Defaults.Components.ConfigUI) or {}
local WindowIcons = Icons.Window or {}
local ComponentIcons = Icons.Components or {}
local NotificationIcons = Icons.Notification or {}
local WindowLayers = Layers.Window or {}
local WindowChromeSizes = Sizes.WindowChrome or {}
local CONFIG_ROOT = ConfigDefaults.Root or "AcrylicConfigs"
local AUTOLOAD_CONFIG_NAME = ConfigDefaults.AutoLoadName or "_autoload"
local CONFIG_DEFAULT_NAME = ConfigDefaults.DefaultName or "default"
local CONFIG_EXTENSION = ConfigDefaults.Extension or ".json"
local CONFIG_EXTENSION_PATTERN = CONFIG_EXTENSION:gsub("(%W)", "%%%1")

local function SanitizeConfigName(configName: string?): string
    local sanitized = tostring(configName or CONFIG_DEFAULT_NAME)
    sanitized = sanitized:gsub("^%s+", ""):gsub("%s+$", "")
    sanitized = sanitized:gsub("%.%.", "_")
    sanitized = sanitized:gsub('[%/%\\%*%?"<>|:]', "_")
    sanitized = sanitized:gsub("^%.+", ""):gsub("%.+$", "")

    if sanitized == "" then
        sanitized = CONFIG_DEFAULT_NAME
    end

    return sanitized
end

local function GetConfigFolder(configFolder: string): string
    return CONFIG_ROOT .. "/" .. SanitizeConfigName(configFolder)
end

local function GetConfigPath(configFolder: string, configName: string): string
    return GetConfigFolder(configFolder)
        .. "/"
        .. SanitizeConfigName(configName)
        .. CONFIG_EXTENSION
end

local function GetAutoLoadPath(configFolder: string): string
    return GetConfigFolder(configFolder) .. "/" .. AUTOLOAD_CONFIG_NAME .. CONFIG_EXTENSION
end

local function EnsureConfigFolder(configFolder: string)
    if not makeFolder then
        return
    end

    if not isFolder or not isFolder(CONFIG_ROOT) then
        pcall(makeFolder, CONFIG_ROOT)
    end

    local folder = GetConfigFolder(configFolder)
    if not isFolder or not isFolder(folder) then
        pcall(makeFolder, folder)
    end
end

local function SerializeValue(value: any): any
    local valueType = typeof(value)

    if valueType == "Color3" then
        return {
            _type = "Color3",
            R = value.R,
            G = value.G,
            B = value.B,
        }
    end

    if valueType == "EnumItem" then
        return {
            _type = "EnumItem",
            EnumType = tostring(value.EnumType),
            Name = value.Name,
        }
    end

    return value
end

local function DeserializeValue(value: any): any
    if type(value) ~= "table" then
        return value
    end

    if value._type == "Color3" then
        return Color3.new(value.R, value.G, value.B)
    end

    if value._type == "EnumItem" then
        local enumName = tostring(value.EnumType):gsub("^Enum%.", "")
        local enumType = Enum[enumName]
        if enumType and enumType[value.Name] then
            return enumType[value.Name]
        end
    end

    return value
end

local function ResolveWindowSizes(requestedSize, clampToViewport)
    local maxWidth = Sizes.MaxWindow.Width
    local maxHeight = Sizes.MaxWindow.Height

    if clampToViewport and not Device.IsCompactViewport() then
        local viewport = Device.GetViewportSize()
        local margin = WindowChromeSizes.DesktopViewportMargin or 40
        maxWidth = math.max(WindowChromeSizes.MinMobileWidth or 320, viewport.X - margin)
        maxHeight = math.max(WindowChromeSizes.MinMobileHeight or 240, viewport.Y - margin)
    end

    local defaultWidth = requestedSize and requestedSize.Width or Sizes.Window.Width
    local defaultHeight = requestedSize and requestedSize.Height or Sizes.Window.Height

    local minWidth = math.min(Sizes.MinWindow.Width, maxWidth)
    local minHeight = math.min(Sizes.MinWindow.Height, maxHeight)
    local resolvedMaxWidth = math.min(Sizes.MaxWindow.Width, maxWidth)
    local resolvedMaxHeight = math.min(Sizes.MaxWindow.Height, maxHeight)

    minWidth = math.min(minWidth, resolvedMaxWidth)
    minHeight = math.min(minHeight, resolvedMaxHeight)

    return {
        Width = math.clamp(defaultWidth, minWidth, resolvedMaxWidth),
        Height = math.clamp(defaultHeight, minHeight, resolvedMaxHeight),
    }, {
        Width = minWidth,
        Height = minHeight,
    }, {
        Width = resolvedMaxWidth,
        Height = resolvedMaxHeight,
    }
end

--[[
    Creates a new window

    @param config WindowConfig - Window configuration
    @return Window - Window instance

    @example
    local window = Window.new({
        Title = "My Hub",
        Size = { Width = 700, Height = 450 },
        ToggleKey = Enum.KeyCode.RightControl
    })
]]
function Window.new(config: WindowConfig?)
    config = config or {}
    local self = setmetatable({}, Window)

    -- Apply theme overrides before building UI
    if config.Theme then
        Colors:SetTheme(config.Theme)
    end

    local clampToViewport = if config.ClampToViewport == nil
        then (WindowDefaults.ClampToViewport ~= false)
        else config.ClampToViewport
    local resolvedSize, minSize, maxSize = ResolveWindowSizes(config.Size, clampToViewport)

    self._title = config.Title or WindowDefaults.Title or "AcrylicUI"
    self._welcomeText = config.WelcomeText or "Welcome!"
    self._subtitle = config.Subtitle
    self._searchPlaceholder = config.SearchPlaceholder or "Search for components..."
    self._helpText = config.HelpText
    self._onHelp = config.OnHelp
    self._onSettings = config.OnSettings
    self._logo = config.Logo or WindowIcons.Logo or "rbxassetid://72589331068814"
    self._clampToViewport = clampToViewport
    self._size = resolvedSize
    self._minSize = minSize
    self._maxSize = maxSize
    self._toggleKey = config.ToggleKey or WindowDefaults.ToggleKey or Enum.KeyCode.RightControl
    self._parent = config.Parent
    self._configFolder = SanitizeConfigName(config.ConfigFolder or self._title)
    self._visible = true
    self._minimized = false
    self._unlockMouse = if config.UnlockMouse == nil then true else (config.UnlockMouse == true)
    self._savedMouseBehavior = nil
    self._savedMouseIconEnabled = nil
    self._mouseUnlockedActive = false
    self._mouseGuardConn = nil
    self._spotlightOpen = false
    self._spotlightMatches = {}
    self._clickingSpotlightResult = false
    self._settingsOpen = false
    self._settingsHovered = false
    self._previousTabBeforeSettings = nil
    self._settingsPage = nil
    self._settingsElements = {}
    self._dashboardTab = nil
    self._minimizedChangedEvent = Instance.new("BindableEvent")
    self._sections = {}
    self._keybinds = {}
    self._configElements = {}
    self._connections = {}
    self._currentTab = nil
    self._originalHeight = self._size.Height
    self._baseScale = 1
    self._visAnimToken = 0
    self._isAnimatingClose = false
    self._restorePos = nil
    self._minimizeHiddenChildren = {}
    self._cameraViewportConn = nil
    self._autoSave = false
    self._autoSaveThreadRunning = false
    self._currentConfig = CONFIG_DEFAULT_NAME
    self._destroyed = false
    self._autoLoad = false
    self._autoLoadConfigName = CONFIG_DEFAULT_NAME
    self._pendingConfigData = nil
    self:_LoadAutoLoadState()

    self:_CreateGui()
    self:_CreateDashboardTab()
    self:_CreateSettingsPage()
    self:_SetupKeybinds()

    if Device.IsMobile() then
        self:_SetupMobileToggle()
    end

    self:_UpdateViewportLayout(true)
    self:_SetupViewportWatcher()

    if self._autoLoad then
        self:ApplyAutoLoad()
    end

    if self._dashboardTab then
        self:SelectTab(self._dashboardTab)
    end

    self:_ApplyMouseUnlockState(true)

    return self
end

function Window:_FindGuiParent(): Instance
    if self._parent then
        return self._parent
    end

    local getHui = safeGet("gethui")
    local ok, result = pcall(function()
        if getHui then
            return getHui()
        end
        return nil
    end)
    if ok and result then
        return result
    end

    local getHiddenGui = safeGet("get_hidden_gui")
    ok, result = pcall(function()
        if getHiddenGui then
            return getHiddenGui()
        end
        return nil
    end)
    if ok and result then
        return result
    end

    ok, result = pcall(function()
        return game:GetService("CoreGui")
    end)
    if ok and result then
        return result
    end

    return Services.Players.LocalPlayer:WaitForChild("PlayerGui")
end

function Window:_CreateGui()
    local guiParent = self:_FindGuiParent()
    local Protection = Services.Protection or {}

    if not self._parent then
        -- Use shared ScreenGui
        if not Window._sharedScreenGui or Window._sharedScreenGuiParent ~= guiParent then
            Window._sharedScreenGui = Create.Instance("ScreenGui", {
                Name = RandomString.new(),
                IgnoreGuiInset = true,
                ZIndexBehavior = Enum.ZIndexBehavior.Global,
                ResetOnSpawn = false,
            })
            if Protection.ProtectGui then
                Protection.ProtectGui(Window._sharedScreenGui)
            end
            Window._sharedScreenGui.Parent = guiParent
            Window._sharedScreenGuiCount = 0
            Window._sharedScreenGuiParent = guiParent
        end
        Window._sharedScreenGuiCount += 1
        self._screenGui = Window._sharedScreenGui
        self._usesSharedScreenGui = true
    else
        -- Create dedicated ScreenGui for this parent
        self._screenGui = Create.Instance("ScreenGui", {
            Name = RandomString.new(),
            IgnoreGuiInset = true,
            ZIndexBehavior = Enum.ZIndexBehavior.Global,
            ResetOnSpawn = false,
        })
        if Protection.ProtectGui then
            Protection.ProtectGui(self._screenGui)
        end
        self._screenGui.Parent = guiParent
        self._usesSharedScreenGui = false
    end

    -- Main container
    self._container = Create.Instance("Frame", {
        Name = "Container",
        BackgroundColor3 = Colors.Background,
        BackgroundTransparency = 0.02,
        Position = UDim2.new(0.5, -self._size.Width / 2, 0.5, -self._size.Height / 2),
        BorderSizePixel = 0,
        Size = UDim2.new(0, self._size.Width, 0, self._size.Height),
        ClipsDescendants = false,
        ZIndex = WindowLayers.Container or 1,
        Parent = self._screenGui,
    })

    Create.Corner(self._container, Sizes.Corner.Window)
    self._containerScale = Create.Instance("UIScale", {
        Scale = 1,
        Parent = self._container,
    })
    self._containerStroke = Create.Stroke(self._container, Colors.Border, 0.15, 1, {
        BorderStrokePosition = Enum.BorderStrokePosition.Inner,
        LineJoinMode = Enum.LineJoinMode.Round,
    })
    Create.Gradient(self._containerStroke, {
        Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(185, 185, 185)),
        Rotation = 90,
    })

    -- Window drop shadow
    self._shadow = Create.Instance("ImageLabel", {
        Name = "DropShadow",
        AnchorPoint = Vector2.new(0.5, 0.5),
        BackgroundTransparency = 1,
        Position = UDim2.new(0.5, 0, 0.5, WindowChromeSizes.ShadowOffsetY or 2),
        Size = UDim2.new(
            1,
            WindowChromeSizes.ShadowSpread or 47,
            1,
            WindowChromeSizes.ShadowSpread or 47
        ),
        ZIndex = WindowLayers.Shadow or 0,
        Image = WindowIcons.Shadow or "rbxassetid://6014261993",
        ImageColor3 = Color3.new(0, 0, 0),
        ImageTransparency = 0.55,
        ScaleType = Enum.ScaleType.Slice,
        SliceCenter = Rect.new(49, 49, 450, 450),
        Parent = self._container,
    })

    -- Invisible zero-size Modal button to release FPS/First-Person cursor locks while open
    self._modalUnlocker = Create.Instance("TextButton", {
        Name = "ModalMouseUnlocker",
        Text = "",
        AutoButtonColor = false,
        Active = false,
        Selectable = false,
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Size = UDim2.fromOffset(0, 0),
        Visible = self._unlockMouse == true,
        ZIndex = 0,
        Parent = self._container,
    })
    pcall(function()
        (self._modalUnlocker :: any).Modal = self._unlockMouse == true
    end)

    -- Smooth fade veil used during minimize/restore transitions
    self._minimizeVeil = Create.Instance("Frame", {
        Name = "MinimizeVeil",
        BackgroundColor3 = Colors.Background,
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Size = UDim2.fromScale(1, 1),
        Visible = false,
        Active = false,
        ZIndex = (WindowLayers.ResizeHandle or 1000) + 2,
        Parent = self._container,
    })
    Create.Corner(self._minimizeVeil, Sizes.Corner.Window)

    -- Top-left library logo icon (borderless, aligned to sidebar icon line) + title block
    local resolvedSubtitle = self._subtitle or "acrylic.library"

    local logoHolder = Create.Instance("Frame", {
        Name = "HeaderLogoFrame",
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromOffset(37, 29),
        Size = UDim2.fromOffset(34, 34),
        ZIndex = (WindowLayers.TopBarControls or 6) + 1,
        Parent = self._container,
    })

    self._logoIcon = Create.Instance("ImageLabel", {
        Name = "HeaderLogo",
        BackgroundTransparency = 1,
        Image = "",
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromScale(0.5, 0.5),
        Size = UDim2.fromScale(1.3, 1.3),
        ScaleType = Enum.ScaleType.Fit,
        ZIndex = (WindowLayers.TopBarControls or 6) + 2,
        Parent = logoHolder,
    })
    Create.ApplyIcon(self._logoIcon, self._logo)

    self._welcomeLabel = Create.Instance("TextLabel", {
        Name = "WelcomeLabel",
        FontFace = Fonts.Bold,
        TextColor3 = Colors.Text,
        Text = self._title,
        BackgroundTransparency = 1,
        Position = UDim2.new(0, 62, 0, 11),
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
        TextSize = 14,
        Size = UDim2.new(0, 106, 0, 18),
        ZIndex = (WindowLayers.TopBarControls or 6) + 1,
        Parent = self._container,
    })

    self._titleLabel = Create.Instance("TextLabel", {
        Name = "SubtitleLabel",
        FontFace = Fonts.Light,
        TextColor3 = Colors.TextDark,
        Text = resolvedSubtitle,
        BackgroundTransparency = 1,
        Position = UDim2.new(0, 62, 0, 29),
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
        TextSize = 11,
        Size = UDim2.new(0, 106, 0, 15),
        ZIndex = (WindowLayers.TopBarControls or 6) + 1,
        Parent = self._container,
    })

    -- Topbar pill search bar (auto-adapts width and collapses into an icon on narrow windows)
    local searchFrame = Create.Instance("Frame", {
        Name = "HeaderSearchFrame",
        Active = true,
        BackgroundColor3 = Colors.Canvas or Colors.Secondary,
        BackgroundTransparency = 0.06,
        BorderSizePixel = 0,
        ClipsDescendants = true,
        Position = UDim2.new(0, 174, 0, 13),
        Size = UDim2.new(0, 250, 0, 30),
        ZIndex = (WindowLayers.TopBarControls or 6) + 3,
        Parent = self._container,
    })
    Create.Corner(searchFrame, Sizes.Corner.Full)
    local searchStroke = Create.Stroke(searchFrame, Colors.Border, 0.2, 1)
    local searchShadow = Create.Shadow(searchFrame, {
        Transparency = 0.52,
        BlurRadius = 8,
        Offset = UDim2.fromOffset(0, 2),
        ShowBehindParent = false,
    })

    local searchIcon = Create.Instance("ImageLabel", {
        Name = "SearchIcon",
        BackgroundTransparency = 1,
        ImageColor3 = Colors.TextDark,
        AnchorPoint = Vector2.new(0, 0.5),
        Position = UDim2.new(0, 11, 0.5, 0),
        Size = UDim2.new(0, 14, 0, 14),
        ZIndex = (WindowLayers.TopBarControls or 6) + 4,
        Parent = searchFrame,
    })
    Create.ApplyIcon(searchIcon, WindowIcons.Search)

    self._searchBox = Create.Instance("TextBox", {
        Name = "HeaderSearchInput",
        FontFace = Fonts.Light,
        TextColor3 = Colors.Text,
        PlaceholderText = self._searchPlaceholder,
        PlaceholderColor3 = Colors.TextDark,
        Text = "",
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
        ClearTextOnFocus = false,
        BackgroundTransparency = 1,
        TextSize = 12,
        Position = UDim2.new(0, 32, 0, 0),
        Size = UDim2.new(1, -40, 1, 0),
        ZIndex = (WindowLayers.TopBarControls or 6) + 4,
        Parent = searchFrame,
    })

    local searchTrigger = Create.Instance("TextButton", {
        Name = "HeaderSearchTrigger",
        Text = CommonDefaults.EmptyText or "",
        AutoButtonColor = false,
        BackgroundTransparency = 1,
        Size = UDim2.fromScale(1, 1),
        Visible = false,
        ZIndex = (WindowLayers.TopBarControls or 6) + 5,
        Parent = searchFrame,
    })

    self._searchFrame = searchFrame
    self._searchStroke = searchStroke
    self._searchShadow = searchShadow
    self._searchIcon = searchIcon
    self._searchTrigger = searchTrigger
    self._compactSearchOpen = false
    self._compactSearchHover = false

    table.insert(
        self._connections,
        searchTrigger.MouseEnter:Connect(function()
            self._compactSearchHover = true
            Tween.Create(searchIcon, { ImageColor3 = Colors.Text }, "Fast")
            Tween.Create(searchFrame, { BackgroundTransparency = 0.04 }, "Fast")
            Tween.Create(searchStroke, { Transparency = 0.15 }, "Fast")
        end)
    )

    table.insert(
        self._connections,
        searchTrigger.MouseLeave:Connect(function()
            self._compactSearchHover = false
            local hasText = self._searchBox ~= nil and self._searchBox.Text ~= ""
            Tween.Create(
                searchIcon,
                { ImageColor3 = if hasText then Colors.Accent else Colors.TextDark },
                "Fast"
            )
            self:_SyncTopBarLayout()
        end)
    )

    table.insert(
        self._connections,
        searchTrigger.MouseButton1Click:Connect(function()
            self:_OpenSpotlightSearch()
        end)
    )

    table.insert(
        self._connections,
        self._searchBox.Focused:Connect(function()
            Tween.Create(searchStroke, { Color = Colors.Accent, Transparency = 0 }, "Fast")
            Tween.Create(searchIcon, { ImageColor3 = Colors.Text }, "Fast")
        end)
    )

    table.insert(
        self._connections,
        self._searchBox.FocusLost:Connect(function()
            Tween.Create(searchStroke, { Color = Colors.Border, Transparency = 0.2 }, "Fast")
            local hasText = self._searchBox ~= nil and self._searchBox.Text ~= ""
            Tween.Create(
                searchIcon,
                { ImageColor3 = if hasText then Colors.Accent else Colors.TextDark },
                "Fast"
            )
            if self._compactSearchOpen then
                self._compactSearchOpen = false
                self:_SyncTopBarLayout(nil, true)
            end
        end)
    )

    table.insert(
        self._connections,
        self._searchBox:GetPropertyChangedSignal("Text"):Connect(function()
            self:_ApplySearchFilter(self._searchBox.Text)
        end)
    )

    -- Topbar drag area (covers full topbar behind interactive controls).
    self._topBarDragArea = Create.Instance("Frame", {
        Name = "TopBarDragArea",
        Active = true,
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Position = UDim2.new(0, 0, 0, 0),
        Size = UDim2.new(1, -110, 0, WindowChromeSizes.HeaderHeight or 56),
        ZIndex = WindowLayers.TopBarDragArea or 5,
        Parent = self._container,
    })

    self:_CreateContentArea()
    -- Controls are created after content so resize stays above scroll layers.
    self:_CreateWindowControls()
    self:_CreateSpotlightSearch()

    -- Make draggable with smart alignment snap guides
    self._dragConnection = Draggable.Enable(self._container, self._topBarDragArea, {
        SmartAlign = true,
        AlignOptions = {
            SnapThreshold = 13,
            EdgeMargin = 16,
            TopMargin = 66,
            BottomMargin = 16,
            UseQuarters = true,
        },
    })

    -- Acrylic blur effect. Some executors block 3D/effect properties; keep UI alive without blur.
    local blurOk, blur = pcall(AcrylicBlur.new, self._container)
    if blurOk then
        self._acrylicBlur = blur
    else
        self._acrylicBlur = nil
        warn("[AcrylicUI] Acrylic blur disabled: " .. tostring(blur))
    end

    -- Notification container
    Notification.CreateContainer(self._screenGui)

    if type(Colors.OnThemeChanged) == "function" then
        self._themeConnection = Colors:OnThemeChanged(function()
            if self._destroyed then
                return
            end
            if self._container and self._container.Parent then
                self._container.BackgroundColor3 = Colors.Background
            end
            if self._containerStroke and self._containerStroke.Parent then
                self._containerStroke.Color = Colors.Border
            end
            if self._contentCanvas and self._contentCanvas.Parent then
                self._contentCanvas.BackgroundColor3 = Colors.Canvas or Colors.Secondary
            end
            if self._canvasStroke and self._canvasStroke.Parent then
                self._canvasStroke.Color = Colors.Border
            end
            if self._welcomeLabel and self._welcomeLabel.Parent then
                self._welcomeLabel.TextColor3 = Colors.Text
            end
            if self._titleLabel and self._titleLabel.Parent then
                self._titleLabel.TextColor3 = Colors.TextDark
            end
            for _, guide in ipairs({ self._topDockGuide, self._leftDockGuide, self._rightDockGuide }) do
                if guide and guide.Parent then
                    guide.BackgroundColor3 = Colors.Accent
                end
            end
        end)
    end
end

function Window:_ApplyTopbarIconHover(icon: ImageLabel, hoverColor: Color3?, trigger: GuiObject?)
    local normalColor = icon.ImageColor3
    local normalSize = icon.Size
    local hoverTrigger = trigger or icon
    local hoverSize = UDim2.new(
        normalSize.X.Scale,
        normalSize.X.Offset + 2,
        normalSize.Y.Scale,
        normalSize.Y.Offset + 2
    )

    table.insert(
        self._connections,
        hoverTrigger.MouseEnter:Connect(function()
            Tween.Create(
                icon,
                { ImageColor3 = hoverColor or Colors.Text, Size = hoverSize },
                "Fast"
            )
        end)
    )
    table.insert(
        self._connections,
        hoverTrigger.MouseLeave:Connect(function()
            Tween.Create(icon, { ImageColor3 = normalColor, Size = normalSize }, "Fast")
        end)
    )
end

function Window:_CreateWindowControls()
    -- Topbar controls frame (excluded from the topbar drag area).
    self._topBarControls = Create.Instance("Frame", {
        Name = "TopBarControls",
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        AnchorPoint = Vector2.new(1, 0),
        Position = UDim2.new(1, 0, 0, 0),
        Size = UDim2.new(
            0,
            WindowChromeSizes.TopBarControlsWidth or 120,
            0,
            WindowChromeSizes.HeaderHeight or 56
        ),
        ZIndex = WindowLayers.TopBarControls or 6,
        Parent = self._container,
    })

    local controlButtonWidth = WindowChromeSizes.ControlFrameButtonWidth or 28
    local controlFrameGap = WindowChromeSizes.ControlFrameGap or 4
    local controlFrameRightInset = WindowChromeSizes.ControlFrameRightInset or 14
    local controlFrameHeight = WindowChromeSizes.ControlFrameHeight or 28
    local controlFrameTop = WindowChromeSizes.ControlFrameTop or 14

    local function createControlFrame(name: string, rightOffset: number): Frame
        local controlFrame = Create.Instance("Frame", {
            Name = name,
            BackgroundColor3 = Colors.Secondary,
            BackgroundTransparency = 1,
            BorderSizePixel = 0,
            ClipsDescendants = true,
            AnchorPoint = Vector2.new(1, 0),
            Position = UDim2.new(1, -rightOffset, 0, controlFrameTop),
            Size = UDim2.new(0, controlButtonWidth, 0, controlFrameHeight),
            ZIndex = (WindowLayers.TopBarControls or 6) + 1,
            Parent = self._topBarControls,
        })
        Create.Corner(controlFrame, Sizes.Corner.Full)

        return controlFrame
    end

    local closeControlFrame = createControlFrame("CloseControlFrame", controlFrameRightInset)
    local minimizeControlFrame = createControlFrame(
        "MinimizeControlFrame",
        controlFrameRightInset + controlButtonWidth + controlFrameGap
    )
    local settingsControlFrame = createControlFrame(
        "SettingsControlFrame",
        controlFrameRightInset + (controlButtonWidth + controlFrameGap) * 2
    )

    -- Settings icon button (opens fixed built-in UI Settings panel in content canvas)
    local settingsBtn = Create.Instance("ImageLabel", {
        Name = "SettingsIcon",
        ImageColor3 = Colors.TextDark,
        BackgroundTransparency = 1,
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.new(0.5, 0, 0.5, 0),
        Size = UDim2.new(0, 17, 0, 17),
        ZIndex = (WindowLayers.TopBarControls or 6) + 1,
        Parent = settingsControlFrame,
    })
    Create.ApplyIcon(settingsBtn, WindowIcons.Settings)
    self._settingsBtn = settingsBtn
    self._settingsControlFrame = settingsControlFrame

    local settingsClick = Create.Instance("TextButton", {
        Name = "ClickArea",
        Text = CommonDefaults.EmptyText or "",
        BackgroundTransparency = 1,
        Size = UDim2.new(1, 0, 1, 0),
        ZIndex = (WindowLayers.TopBarControls or 6) + 2,
        Parent = settingsControlFrame,
    })

    settingsClick.MouseButton1Click:Connect(function()
        self:ToggleSettings()
    end)

    settingsClick.MouseEnter:Connect(function()
        self._settingsHovered = true
        Tween.Create(settingsBtn, {
            ImageColor3 = if self._settingsOpen then Colors.Accent else Colors.Text,
        }, "Fast")
        Tween.Create(settingsControlFrame, { BackgroundTransparency = 0.55 }, "Fast")
    end)

    settingsClick.MouseLeave:Connect(function()
        self._settingsHovered = false
        Tween.Create(settingsBtn, {
            ImageColor3 = if self._settingsOpen then Colors.Accent else Colors.TextDark,
        }, "Fast")
        Tween.Create(settingsControlFrame, {
            BackgroundTransparency = if self._settingsOpen then 0.55 else 1,
        }, "Fast")
    end)

    -- Minimize button
    local minimizeBtn = Create.Instance("ImageLabel", {
        Name = "Minimize",
        ImageColor3 = Colors.TextDark,
        BackgroundTransparency = 1,
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.new(0.5, 0, 0.5, 0),
        Size = UDim2.new(
            0,
            WindowChromeSizes.ControlSize or 15,
            0,
            WindowChromeSizes.ControlSize or 15
        ),
        ZIndex = (WindowLayers.TopBarControls or 6) + 1,
        Parent = minimizeControlFrame,
    })
    Create.ApplyIcon(minimizeBtn, nil, WindowIcons.Minimize)

    local minimizeClick = Create.Instance("TextButton", {
        Name = "ClickArea",
        Text = CommonDefaults.EmptyText or "",
        BackgroundTransparency = 1,
        Size = UDim2.new(1, 0, 1, 0),
        ZIndex = (WindowLayers.TopBarControls or 6) + 2,
        Parent = minimizeControlFrame,
    })

    minimizeClick.MouseButton1Click:Connect(function()
        self:_ToggleMinimize()
    end)

    minimizeClick.MouseEnter:Connect(function()
        Tween.Create(minimizeBtn, { ImageColor3 = Colors.Text }, "Fast")
    end)

    minimizeClick.MouseLeave:Connect(function()
        Tween.Create(minimizeBtn, { ImageColor3 = Colors.TextDark }, "Fast")
    end)

    -- Close button
    local closeBtn = Create.Instance("ImageLabel", {
        Name = "Close",
        ImageColor3 = Colors.TextDark,
        BackgroundTransparency = 1,
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.new(0.5, 0, 0.5, 0),
        Size = UDim2.new(
            0,
            WindowChromeSizes.ControlSize or 15,
            0,
            WindowChromeSizes.ControlSize or 15
        ),
        ZIndex = (WindowLayers.TopBarControls or 6) + 1,
        Parent = closeControlFrame,
    })
    Create.ApplyIcon(closeBtn, nil, WindowIcons.Close)

    local closeClick = Create.Instance("TextButton", {
        Name = "ClickArea",
        Text = CommonDefaults.EmptyText or "",
        BackgroundTransparency = 1,
        Size = UDim2.new(1, 0, 1, 0),
        ZIndex = (WindowLayers.TopBarControls or 6) + 2,
        Parent = closeControlFrame,
    })

    closeClick.MouseButton1Click:Connect(function()
        self:Destroy()
    end)

    closeClick.MouseEnter:Connect(function()
        Tween.Create(closeBtn, { ImageColor3 = Colors.CloseHover }, "Fast")
    end)

    closeClick.MouseLeave:Connect(function()
        Tween.Create(closeBtn, { ImageColor3 = Colors.TextDark }, "Fast")
    end)

    -- Resize handle (hidden on mobile devices)
    if not Device.IsMobile() then
        self._resizeBtn = Create.Instance("ImageButton", {
            Name = "Resize",
            Active = true,
            ImageColor3 = Colors.ResizeHandle,
            BackgroundTransparency = 1,
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.new(
                1,
                -(WindowChromeSizes.ResizeOffset or 5),
                1,
                -(WindowChromeSizes.ResizeOffset or 5)
            ),
            Size = UDim2.new(
                0,
                WindowChromeSizes.ResizeWidth or 62,
                0,
                WindowChromeSizes.ResizeHeight or 60
            ),
            BorderSizePixel = 0,
            ZIndex = WindowLayers.ResizeHandle or 1000,
            Parent = self._container,
        })
        Create.ApplyIcon(self._resizeBtn, nil, WindowIcons.Resize)
    else
        self._resizeBtn = nil
    end

    local function createDockGuide(
        name: string,
        anchor: Vector2,
        pos: UDim2,
        width: number,
        height: number
    ): Frame
        local guide = Create.Instance("Frame", {
            Name = name,
            BackgroundColor3 = Colors.Accent,
            BackgroundTransparency = 1,
            BorderSizePixel = 0,
            AnchorPoint = anchor,
            Position = pos,
            Size = UDim2.fromOffset(width, height),
            Visible = false,
            ZIndex = WindowLayers.DockGuide or 1002,
            Parent = self._container,
        })
        Create.Corner(guide, Sizes.Corner.Full or 100)
        return guide
    end

    local guideOffset = WindowChromeSizes.DockGuideOffset or 5
    local topGuideW = WindowChromeSizes.DockGuideWidth or 124
    local topGuideH = WindowChromeSizes.DockGuideHeight or 3
    local sideGuideW = WindowChromeSizes.SideDockGuideWidth or 3
    local sideGuideH = WindowChromeSizes.SideDockGuideHeight or 124

    self._topDockGuide = createDockGuide(
        "TopMagneticGuide",
        Vector2.new(0.5, 1),
        UDim2.new(0.5, 0, 0, -guideOffset),
        topGuideW,
        topGuideH
    )
    self._leftDockGuide = createDockGuide(
        "LeftMagneticGuide",
        Vector2.new(1, 0.5),
        UDim2.new(0, -guideOffset, 0.5, 0),
        sideGuideW,
        sideGuideH
    )
    self._rightDockGuide = createDockGuide(
        "RightMagneticGuide",
        Vector2.new(0, 0.5),
        UDim2.new(1, guideOffset, 0.5, 0),
        sideGuideW,
        sideGuideH
    )

    self:_SetupResize()
end

function Window:_CreateContentArea()
    local headerHeight = WindowChromeSizes.HeaderHeight or 56
    local sidebarWidth = WindowChromeSizes.SidebarWidth or 74
    local canvasMarginRight = WindowChromeSizes.CanvasMarginRight or 14
    local canvasMarginBottom = WindowChromeSizes.CanvasMarginBottom or 14

    -- Kept hidden for minimize state API compatibility without adding a seam line.
    self._headerSeparator = Create.Instance("Frame", {
        Name = "HeaderSeparator",
        BackgroundColor3 = Colors.Border,
        BackgroundTransparency = 1,
        Position = UDim2.new(0, 0, 0, headerHeight),
        BorderSizePixel = 0,
        Size = UDim2.new(1, 0, 0, 1),
        Visible = false,
        Parent = self._container,
    })

    -- Main content area
    self._mainContent = Create.Instance("Frame", {
        Name = "MainContent",
        BackgroundTransparency = 1,
        Position = UDim2.new(0, 0, 0, headerHeight),
        Size = UDim2.new(1, 0, 1, -headerHeight),
        ClipsDescendants = true,
        Parent = self._container,
    })

    -- Left vertical icon-rail sidebar (centered icon stack)
    self._sectionsContainer = Create.Instance("ScrollingFrame", {
        Name = "Sections",
        ScrollBarThickness = 0,
        ScrollBarImageTransparency = 1,
        BackgroundTransparency = 1,
        Position = UDim2.new(0, 0, 0, 0),
        Size = UDim2.new(0, sidebarWidth, 1, -canvasMarginBottom),
        CanvasSize = UDim2.new(0, 0, 0, 0),
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
        ScrollingDirection = Enum.ScrollingDirection.Y,
        Parent = self._mainContent,
    })

    local railLayout = Create.ListLayout(self._sectionsContainer, 6)
    railLayout.VerticalAlignment = Enum.VerticalAlignment.Center
    Create.Padding(self._sectionsContainer, 6, 8, 0, 0)

    local function syncRailAlignment()
        if not self._sectionsContainer or not self._sectionsContainer.Parent then
            return
        end
        local viewH = self._sectionsContainer.AbsoluteSize.Y
        local contentH = railLayout.AbsoluteContentSize.Y + 14
        railLayout.VerticalAlignment = if viewH > 0 and contentH > viewH
            then Enum.VerticalAlignment.Top
            else Enum.VerticalAlignment.Center
    end
    table.insert(
        self._connections,
        railLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(syncRailAlignment)
    )
    table.insert(
        self._connections,
        self._sectionsContainer:GetPropertyChangedSignal("AbsoluteSize"):Connect(syncRailAlignment)
    )
    task.defer(syncRailAlignment)

    -- Inset rounded content canvas (offset Y=2 keeps top border unclipped inside MainContent)
    self._contentCanvas = Create.Instance("Frame", {
        Name = "ContentCanvas",
        BackgroundColor3 = Colors.Canvas or Colors.Secondary,
        BackgroundTransparency = 0.03,
        BorderSizePixel = 0,
        Position = UDim2.new(0, sidebarWidth, 0, 2),
        Size = UDim2.new(1, -(sidebarWidth + canvasMarginRight), 1, -(canvasMarginBottom + 2)),
        ClipsDescendants = true,
        ZIndex = 1,
        Parent = self._mainContent,
    })
    Create.Corner(self._contentCanvas, WindowChromeSizes.CanvasCorner or 14)
    self._canvasStroke = Create.Stroke(self._contentCanvas, Colors.Border, 0.2, 1, {
        BorderStrokePosition = Enum.BorderStrokePosition.Inner,
        LineJoinMode = Enum.LineJoinMode.Round,
    })
    Create.Gradient(self._canvasStroke, {
        Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(190, 190, 190)),
        Rotation = 90,
    })
    Create.Shadow(self._contentCanvas, {
        Transparency = 0.42,
        BlurRadius = 12,
        Offset = UDim2.fromOffset(0, 4),
        ShowBehindParent = false,
    })

    -- Content area inside the inset canvas (inset vertically so curved corners never cut top sections)
    self._contentContainer = Create.Instance("ScrollingFrame", {
        Name = "Content",
        ScrollBarThickness = 0,
        ScrollBarImageColor3 = Colors.Scrollbar,
        ScrollBarImageTransparency = 1,
        BackgroundTransparency = 1,
        Position = UDim2.new(0, 0, 0, 4),
        Size = UDim2.new(1, 0, 1, -8),
        CanvasSize = UDim2.new(0, 0, 0, 0),
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
        ScrollingDirection = Enum.ScrollingDirection.Y,
        ZIndex = 1,
        Parent = self._contentCanvas,
    })

    Create.ListLayout(self._contentContainer, 12)
    self._contentPadding = Create.Padding(self._contentContainer, 10, 12, 18, 18)

    self._popupLayer = Create.Instance("Frame", {
        Name = "PopupLayer",
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ClipsDescendants = true,
        Position = UDim2.new(0, 0, 0, 0),
        Size = UDim2.new(1, 0, 1, 0),
        ZIndex = WindowLayers.PopupLayer or 900,
        Parent = self._mainContent,
    })
end

function Window:_SetupResize()
    if not self._resizeBtn then
        return
    end

    local resizing = false
    local startSize, startInput, lastPos

    table.insert(
        self._connections,
        self._resizeBtn.MouseEnter:Connect(function()
            Tween.Create(self._resizeBtn, { ImageColor3 = Colors.Text }, "Fast")
        end)
    )

    table.insert(
        self._connections,
        self._resizeBtn.MouseLeave:Connect(function()
            if not resizing then
                Tween.Create(self._resizeBtn, { ImageColor3 = Colors.ResizeHandle }, "Fast")
            end
        end)
    )

    table.insert(
        self._connections,
        self._resizeBtn.InputBegan:Connect(function(input)
            if
                input.UserInputType == Enum.UserInputType.MouseButton1
                or input.UserInputType == Enum.UserInputType.Touch
            then
                local _, liveMinSize, liveMaxSize = ResolveWindowSizes(nil, self._clampToViewport)
                self._minSize = liveMinSize
                self._maxSize = liveMaxSize

                resizing = true
                startSize = self._container.AbsoluteSize
                startInput = Services.UserInputService:GetMouseLocation()
                lastPos = startInput
                self._originalHeight = startSize.Y

                local isMouse = input.UserInputType == Enum.UserInputType.MouseButton1
                local resizeInput = input
                local renderConn
                local endConn

                local function stopResize()
                    resizing = false
                    if renderConn then
                        renderConn:Disconnect()
                        renderConn = nil
                    end
                    if endConn then
                        endConn:Disconnect()
                        endConn = nil
                    end
                    Tween.Create(self._resizeBtn, { ImageColor3 = Colors.ResizeHandle }, "Fast")
                end

                renderConn = Services.RunService.RenderStepped:Connect(function()
                    if not resizing then
                        return
                    end
                    if
                        isMouse
                        and not Services.UserInputService:IsMouseButtonPressed(
                            Enum.UserInputType.MouseButton1
                        )
                    then
                        stopResize()
                        return
                    end
                    local currentPos = Services.UserInputService:GetMouseLocation()
                    if currentPos == lastPos then
                        return
                    end
                    lastPos = currentPos

                    local delta = currentPos - startInput
                    local newWidth =
                        math.clamp(startSize.X + delta.X, self._minSize.Width, self._maxSize.Width)
                    local newHeight = math.clamp(
                        startSize.Y + delta.Y,
                        self._minSize.Height,
                        self._maxSize.Height
                    )

                    self._container.Size = UDim2.new(0, newWidth, 0, newHeight)
                    self._originalHeight = newHeight
                    self:_SyncResponsivePadding(newWidth)
                end)
                table.insert(self._connections, renderConn)

                endConn = Services.UserInputService.InputEnded:Connect(function(endInput)
                    if endInput == resizeInput then
                        stopResize()
                    end
                end)
                table.insert(self._connections, endConn)
            end
        end)
    )
end

function Window:SetMagneticGuide(edge: ("Top" | "Left" | "Right")?, captured: boolean?)
    local topNormalW = WindowChromeSizes.DockGuideWidth or 124
    local topCapturedW = WindowChromeSizes.DockGuideCapturedWidth or 172
    local topH = WindowChromeSizes.DockGuideHeight or 3

    local sideW = WindowChromeSizes.SideDockGuideWidth or 3
    local sideNormalH = WindowChromeSizes.SideDockGuideHeight or 124
    local sideCapturedH = WindowChromeSizes.SideDockGuideCapturedHeight or 172

    local targetAlpha = if captured then 0.08 else 0.52

    local function applyGuide(guide: Frame?, active: boolean, activeSize: UDim2, idleSize: UDim2)
        if not guide or not guide.Parent then
            return
        end
        if active then
            guide.Visible = true
            guide.BackgroundColor3 = Colors.Accent
            Tween.Create(guide, {
                BackgroundTransparency = targetAlpha,
                Size = activeSize,
            }, "Fast")
        else
            Tween.Create(guide, {
                BackgroundTransparency = 1,
                Size = idleSize,
            }, "Fast")
            task.delay(0.16, function()
                if guide and guide.Parent and guide.BackgroundTransparency >= 0.95 then
                    guide.Visible = false
                end
            end)
        end
    end

    applyGuide(
        self._topDockGuide,
        edge == "Top",
        UDim2.fromOffset(if captured then topCapturedW else topNormalW, topH),
        UDim2.fromOffset(topNormalW, topH)
    )
    applyGuide(
        self._leftDockGuide,
        edge == "Left",
        UDim2.fromOffset(sideW, if captured then sideCapturedH else sideNormalH),
        UDim2.fromOffset(sideW, sideNormalH)
    )
    applyGuide(
        self._rightDockGuide,
        edge == "Right",
        UDim2.fromOffset(sideW, if captured then sideCapturedH else sideNormalH),
        UDim2.fromOffset(sideW, sideNormalH)
    )
end

function Window:GetScale(): number
    return self._baseScale or 1
end

function Window:_ComputeViewportScale(): (number, number, number, number)
    local viewport = Device.GetViewportSize()
    local isCompact = viewport.X < 960 or viewport.Y < 600
    local isLandscapeCompact = isCompact and viewport.X > viewport.Y
    local marginX = if isLandscapeCompact then 24 elseif isCompact then 14 else 24
    local topMargin = if isCompact then 48 else 24
    local bottomMargin = if isCompact then 16 else 24

    local availW = math.max(220, viewport.X - marginX * 2)
    local availH = math.max(180, viewport.Y - topMargin - bottomMargin)

    local scaleX = availW / math.max(1, self._size.Width)
    local scaleY = availH / math.max(1, self._size.Height)
    local fitScale = math.clamp(math.min(1, scaleX, scaleY), 0.35, 1)
    return fitScale, marginX, topMargin, bottomMargin
end

function Window:_ApplyMouseUnlockState(shouldUnlock: boolean)
    if self._destroyed then
        shouldUnlock = false
    end

    local uis = Services.UserInputService
    local active = shouldUnlock == true and self._unlockMouse == true

    if self._modalUnlocker and self._modalUnlocker.Parent then
        self._modalUnlocker.Visible = active
        pcall(function()
            (self._modalUnlocker :: any).Modal = active
        end)
    end

    if active then
        if not self._mouseUnlockedActive then
            pcall(function()
                self._savedMouseBehavior = uis.MouseBehavior
                self._savedMouseIconEnabled = uis.MouseIconEnabled
            end)
            self._mouseUnlockedActive = true
        end

        pcall(function()
            uis.MouseBehavior = Enum.MouseBehavior.Default
            uis.MouseIconEnabled = true
        end)

        if not self._mouseGuardConn then
            self._mouseGuardConn = Services.RunService.RenderStepped:Connect(function()
                if
                    self._destroyed
                    or not self._visible
                    or self._minimized
                    or not self._unlockMouse
                then
                    return
                end
                if not uis:IsMouseButtonPressed(Enum.UserInputType.MouseButton2) then
                    if uis.MouseBehavior == Enum.MouseBehavior.LockCenter then
                        self._savedMouseBehavior = Enum.MouseBehavior.LockCenter
                        uis.MouseBehavior = Enum.MouseBehavior.Default
                    end
                    if not uis.MouseIconEnabled then
                        self._savedMouseIconEnabled = false
                        uis.MouseIconEnabled = true
                    end
                end
            end)
        end
    else
        if self._mouseGuardConn then
            self._mouseGuardConn:Disconnect()
            self._mouseGuardConn = nil
        end

        if self._mouseUnlockedActive then
            self._mouseUnlockedActive = false
            local restoreBehavior = self._savedMouseBehavior
            local restoreIcon = self._savedMouseIconEnabled
            self._savedMouseBehavior = nil
            self._savedMouseIconEnabled = nil

            pcall(function()
                if restoreBehavior ~= nil then
                    uis.MouseBehavior = restoreBehavior
                end
                if restoreIcon ~= nil then
                    uis.MouseIconEnabled = restoreIcon
                end
            end)
        end
    end
end

function Window:SetUnlockMouse(enabled: boolean)
    self._unlockMouse = enabled == true
    self:_ApplyMouseUnlockState(self._visible and not self._minimized)
end

function Window:_CreateSpotlightSearch()
    local overlayZ = (WindowLayers.ResizeHandle or 1000) + 10

    local overlay = Create.Instance("Frame", {
        Name = "SpotlightSearchOverlay",
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Size = UDim2.fromScale(1, 1),
        Visible = false,
        ClipsDescendants = true,
        ZIndex = overlayZ,
        Parent = self._container,
    })
    Create.Corner(overlay, Sizes.Corner.Window)

    local backdrop = Create.Instance("TextButton", {
        Name = "SpotlightBackdrop",
        Text = "",
        AutoButtonColor = false,
        BackgroundColor3 = Colors.Background,
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Size = UDim2.fromScale(1, 1),
        ZIndex = overlayZ,
        Parent = overlay,
    })
    Create.Corner(backdrop, Sizes.Corner.Window)
    Create.Gradient(backdrop, {
        Color = ColorSequence.new(
            Colors.SurfaceElevated or Color3.fromRGB(28, 28, 28),
            Colors.Background
        ),
        Rotation = 90,
    })

    local centerStage = Create.Instance("Frame", {
        Name = "SpotlightCenter",
        BackgroundTransparency = 1,
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromScale(0.5, 0.45),
        Size = UDim2.new(0.86, 0, 0, 220),
        ZIndex = overlayZ + 2,
        Parent = overlay,
    })

    local hintLabel = Create.Instance("TextLabel", {
        Name = "SpotlightHint",
        FontFace = Fonts.Medium,
        Text = "TYPE TO SEARCH",
        TextColor3 = Colors.TextFade,
        TextSize = 10,
        TextTransparency = 1,
        BackgroundTransparency = 1,
        Position = UDim2.fromOffset(0, 0),
        Size = UDim2.new(1, 0, 0, 14),
        ZIndex = overlayZ + 3,
        Parent = centerStage,
    })

    local displayHost = Create.Instance("Frame", {
        Name = "SpotlightDisplayHost",
        BackgroundTransparency = 1,
        Position = UDim2.fromOffset(0, 20),
        Size = UDim2.new(1, 0, 0, 44),
        ZIndex = overlayZ + 3,
        Parent = centerStage,
    })

    local placeholderLbl = Create.Instance("TextLabel", {
        Name = "SpotlightPlaceholder",
        FontFace = Fonts.Light,
        Text = "Search components, tabs, settings...",
        TextColor3 = Colors.TextDark,
        TextSize = 18,
        TextTransparency = 1,
        TextTruncate = Enum.TextTruncate.AtEnd,
        BackgroundTransparency = 1,
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromScale(0.5, 0.5),
        Size = UDim2.new(1, -16, 1, 0),
        ZIndex = overlayZ + 3,
        Parent = displayHost,
    })

    local typedGroup = Create.Instance("Frame", {
        Name = "SpotlightTypedGroup",
        BackgroundTransparency = 1,
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromScale(0.5, 0.5),
        AutomaticSize = Enum.AutomaticSize.X,
        Size = UDim2.fromOffset(0, 38),
        ZIndex = overlayZ + 4,
        Parent = displayHost,
    })
    local typedLayout =
        Create.ListLayout(typedGroup, 3, Enum.SortOrder.LayoutOrder, Enum.FillDirection.Horizontal)
    typedLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
    typedLayout.VerticalAlignment = Enum.VerticalAlignment.Center

    local typedLabel = Create.Instance("TextLabel", {
        Name = "SpotlightTypedText",
        FontFace = Fonts.Bold,
        Text = "",
        TextColor3 = Colors.Text,
        TextSize = 24,
        BackgroundTransparency = 1,
        AutomaticSize = Enum.AutomaticSize.X,
        Size = UDim2.fromOffset(0, 34),
        LayoutOrder = 1,
        ZIndex = overlayZ + 4,
        Parent = typedGroup,
    })
    local typedConstraint = Create.Instance("UISizeConstraint", {
        MaxSize = Vector2.new(320, 36),
        Parent = typedLabel,
    })
    local typedScale = Create.Instance("UIScale", {
        Scale = 1,
        Parent = typedLabel,
    })

    local caretBar = Create.Instance("Frame", {
        Name = "SpotlightCaret",
        BackgroundColor3 = Colors.Accent,
        BackgroundTransparency = 0,
        BorderSizePixel = 0,
        Size = UDim2.fromOffset(2, 22),
        LayoutOrder = 2,
        ZIndex = overlayZ + 4,
        Parent = typedGroup,
    })
    Create.Corner(caretBar, 2)

    local underline = Create.Instance("Frame", {
        Name = "SpotlightUnderline",
        BackgroundColor3 = Colors.Accent,
        BackgroundTransparency = 0.55,
        BorderSizePixel = 0,
        AnchorPoint = Vector2.new(0.5, 0),
        Position = UDim2.new(0.5, 0, 0, 66),
        Size = UDim2.fromOffset(42, 1),
        ZIndex = overlayZ + 3,
        Parent = centerStage,
    })

    -- Invisible central TextBox capturing keyboard input over the animated typography
    local spotlightInput = Create.Instance("TextBox", {
        Name = "SpotlightInput",
        Text = "",
        PlaceholderText = "",
        BackgroundTransparency = 1,
        TextTransparency = 1,
        ClearTextOnFocus = false,
        TextXAlignment = Enum.TextXAlignment.Center,
        Size = UDim2.new(1, 0, 0, 48),
        Position = UDim2.fromOffset(0, 18),
        ZIndex = overlayZ + 6,
        Parent = centerStage,
    })

    local resultsContainer = Create.Instance("Frame", {
        Name = "SpotlightResults",
        BackgroundTransparency = 1,
        Position = UDim2.fromOffset(0, 80),
        Size = UDim2.new(1, 0, 0, 134),
        ZIndex = overlayZ + 4,
        Parent = centerStage,
    })
    local resultsLayout = Create.ListLayout(resultsContainer, 6)
    resultsLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center

    local centerScale = Create.Instance("UIScale", {
        Scale = 1,
        Parent = centerStage,
    })

    self._spotlightOverlay = overlay
    self._spotlightBackdrop = backdrop
    self._spotlightCenter = centerStage
    self._spotlightCenterScale = centerScale
    self._spotlightHint = hintLabel
    self._spotlightPlaceholder = placeholderLbl
    self._spotlightTypedLabel = typedLabel
    self._spotlightTypedScale = typedScale
    self._spotlightTypedConstraint = typedConstraint
    self._spotlightCaret = caretBar
    self._spotlightUnderline = underline
    self._spotlightInput = spotlightInput
    self._spotlightResultsContainer = resultsContainer
    self._spotlightMatchButtons = {}

    local function stopCaretPulse()
        if self._caretTween then
            self._caretTween:Cancel()
            self._caretTween = nil
        end
    end

    local function startCaretPulse()
        stopCaretPulse()
        caretBar.BackgroundTransparency = 0
        local info =
            TweenInfo.new(0.55, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)
        local ok, tw = pcall(function()
            return Services.TweenService:Create(caretBar, info, { BackgroundTransparency = 0.88 })
        end)
        if ok and tw then
            self._caretTween = tw
            tw:Play()
        end
    end

    self._startSpotlightCaret = startCaretPulse
    self._stopSpotlightCaret = stopCaretPulse

    local function syncTypographyConstraint()
        if not centerStage or not centerStage.Parent then
            return
        end
        local w = centerStage.AbsoluteSize.X
        if w > 0 then
            local scale = math.max(0.1, self._baseScale or 1)
            local logicalW = w / scale
            typedConstraint.MaxSize = Vector2.new(math.max(120, logicalW - 24), 38)
        end
    end
    table.insert(
        self._connections,
        centerStage:GetPropertyChangedSignal("AbsoluteSize"):Connect(syncTypographyConstraint)
    )
    table.insert(
        self._connections,
        backdrop.MouseButton1Click:Connect(function()
            if self._spotlightOpen then
                self:_CloseSpotlightSearch(false)
            end
        end)
    )

    table.insert(
        self._connections,
        spotlightInput:GetPropertyChangedSignal("Text"):Connect(function()
            local query = spotlightInput.Text
            typedLabel.Text = query
            placeholderLbl.Visible = (query == "")
            syncTypographyConstraint()

            local approxLen = #query
            if approxLen > 0 then
                typedLabel.TextSize = if approxLen > 24 then 17 elseif approxLen > 16 then 20 else 24
                typedScale.Scale = 1.06
                Tween.Create(
                    typedScale,
                    { Scale = 1 },
                    0.16,
                    Enum.EasingStyle.Back,
                    Enum.EasingDirection.Out
                )
                local lineW = math.clamp(approxLen * 11 + 28, 48, 260)
                Tween.Create(underline, {
                    Size = UDim2.fromOffset(lineW, 2),
                    BackgroundTransparency = 0.1,
                }, "Fast")
            else
                typedLabel.TextSize = 24
                Tween.Create(underline, {
                    Size = UDim2.fromOffset(42, 1),
                    BackgroundTransparency = 0.55,
                }, "Fast")
            end

            self:_RefreshSpotlightResults(query)
        end)
    )

    table.insert(
        self._connections,
        spotlightInput.FocusLost:Connect(function(enterPressed)
            if not self._spotlightOpen then
                return
            end
            if self._clickingSpotlightResult then
                return
            end
            if enterPressed then
                local bestMatch = self._spotlightMatches and self._spotlightMatches[1]
                self:_CloseSpotlightSearch(bestMatch ~= nil)
                if bestMatch then
                    self:_NavigateToSearchResult(bestMatch)
                end
            else
                task.defer(function()
                    if
                        self._spotlightOpen
                        and not self._clickingSpotlightResult
                        and not spotlightInput:IsFocused()
                    then
                        self:_CloseSpotlightSearch(false)
                    end
                end)
            end
        end)
    )
end

function Window:_CollectSearchDestinations(query: string)
    local needle = string.lower((query or ""):gsub("^%s+", ""):gsub("%s+$", ""))
    if needle == "" then
        return {}
    end

    local matches = {}

    local function isSubDescendantVisible(desc: Instance, root: Instance): boolean
        local cur: Instance? = desc
        while cur and cur ~= root do
            if cur:IsA("GuiObject") and not cur.Visible then
                return false
            end
            cur = cur.Parent
        end
        return true
    end

    local function readNodeTitle(frame: Instance?, fallbackTitle: string?): (string, string)
        local primary = fallbackTitle or ""
        local parts = {}
        if frame then
            for _, desc in ipairs(frame:GetDescendants()) do
                if
                    desc:IsA("TextLabel")
                    and desc.Name ~= "BlockerLabel"
                    and isSubDescendantVisible(desc, frame)
                then
                    local clean = (desc.Text:gsub("<[^>]+>", "")):gsub("^%s+", ""):gsub("%s+$", "")
                    if clean ~= "" then
                        if primary == "" then
                            primary = clean
                        end
                        table.insert(parts, string.lower(clean))
                    end
                end
            end
        end
        return primary, table.concat(parts, "\n")
    end

    local function evaluateCandidate(
        frame: Instance?,
        rawTitle: string?,
        locationText: string,
        tabObj: any?,
        subTabObj: any?,
        isSettings: boolean
    )
        local label, bodyLower = readNodeTitle(frame, rawTitle)
        if label == "" then
            return
        end
        local labelLower = string.lower(label)
        local score = 0
        if string.sub(labelLower, 1, #needle) == needle then
            score = 3
        elseif string.find(labelLower, needle, 1, true) then
            score = 2
        elseif string.find(bodyLower, needle, 1, true) then
            score = 1
        end
        if score > 0 then
            table.insert(matches, {
                title = label,
                location = locationText,
                score = score,
                targetFrame = frame,
                tab = tabObj,
                subTab = subTabObj,
                isSettings = isSettings,
            })
        end
    end

    local function scanContainerList(
        elements: { any },
        locationPrefix: string,
        tabObj: any?,
        subTabObj: any?,
        isSettings: boolean
    )
        for _, el in ipairs(elements) do
            if el and el._frame then
                if el._elements and el._title then
                    evaluateCandidate(
                        el._frame,
                        el._title,
                        locationPrefix,
                        tabObj,
                        subTabObj,
                        isSettings
                    )
                    local secLoc = locationPrefix .. "  ›  " .. tostring(el._title)
                    for _, child in ipairs(el._elements) do
                        if child and child._frame then
                            if child._elements then
                                scanContainerList(
                                    child._elements,
                                    secLoc,
                                    tabObj,
                                    subTabObj,
                                    isSettings
                                )
                            else
                                evaluateCandidate(
                                    child._frame,
                                    nil,
                                    secLoc,
                                    tabObj,
                                    subTabObj,
                                    isSettings
                                )
                            end
                        end
                    end
                elseif el._elements then
                    scanContainerList(el._elements, locationPrefix, tabObj, subTabObj, isSettings)
                else
                    evaluateCandidate(el._frame, nil, locationPrefix, tabObj, subTabObj, isSettings)
                end
            end
        end
    end

    if self._settingsElements then
        scanContainerList(self._settingsElements, "UI Settings", nil, nil, true)
    end

    for _, sec in ipairs(self._sections or {}) do
        for _, tabObj in ipairs(sec._tabs or {}) do
            local tabName = tostring(tabObj._name or "Tab")
            if tabObj._subTabs and #tabObj._subTabs > 0 then
                for _, subTabObj in ipairs(tabObj._subTabs) do
                    local subName = tostring(subTabObj._name or "SubTab")
                    scanContainerList(
                        subTabObj._elements or {},
                        tabName .. "  ›  " .. subName,
                        tabObj,
                        subTabObj,
                        false
                    )
                end
            else
                scanContainerList(tabObj._elements or {}, tabName, tabObj, nil, false)
            end
        end
    end

    table.sort(matches, function(a, b)
        if a.score ~= b.score then
            return a.score > b.score
        end
        return #a.title < #b.title
    end)

    local capped = {}
    for i = 1, math.min(4, #matches) do
        table.insert(capped, matches[i])
    end
    return capped
end

function Window:_RefreshSpotlightResults(query: string)
    if self._spotlightMatchButtons then
        for _, btn in ipairs(self._spotlightMatchButtons) do
            if btn and btn.Parent then
                btn:Destroy()
            end
        end
        table.clear(self._spotlightMatchButtons)
    end

    local container = self._spotlightResultsContainer
    if not container or not container.Parent then
        return
    end

    local matches = self:_CollectSearchDestinations(query)
    self._spotlightMatches = matches
    local overlayZ = (self._spotlightOverlay and self._spotlightOverlay.ZIndex) or 1010

    for index, match in ipairs(matches) do
        local isPrimary = index == 1
        local rowBtn = Create.Instance("TextButton", {
            Name = "SpotlightMatch_" .. tostring(index),
            Text = "",
            AutoButtonColor = false,
            BackgroundColor3 = if isPrimary
                then (Colors.AccentSurface or Colors.Secondary)
                else Colors.Secondary,
            BackgroundTransparency = if isPrimary then 0.14 else 0.3,
            BorderSizePixel = 0,
            Size = UDim2.new(0.92, 0, 0, 28),
            LayoutOrder = index,
            ZIndex = overlayZ + 5,
            Parent = container,
        })
        Create.Corner(rowBtn, Sizes.Corner.Medium or 8)
        local stroke = Create.Stroke(
            rowBtn,
            if isPrimary then (Colors.AccentBorder or Colors.Accent) else Colors.Border,
            if isPrimary then 0.2 else 0.38,
            1
        )

        Create.Instance("TextLabel", {
            Name = "Title",
            FontFace = Fonts.Medium,
            Text = match.title,
            TextColor3 = Colors.Text,
            TextSize = 12,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd,
            BackgroundTransparency = 1,
            Position = UDim2.fromOffset(10, 0),
            Size = UDim2.new(0.55, -10, 1, 0),
            ZIndex = overlayZ + 6,
            Parent = rowBtn,
        })

        Create.Instance("TextLabel", {
            Name = "Path",
            FontFace = Fonts.Light,
            Text = if isPrimary then (match.location .. "  ↵") else match.location,
            TextColor3 = if isPrimary then Colors.Accent else Colors.TextDark,
            TextSize = 10,
            TextXAlignment = Enum.TextXAlignment.Right,
            TextTruncate = Enum.TextTruncate.AtEnd,
            BackgroundTransparency = 1,
            AnchorPoint = Vector2.new(1, 0),
            Position = UDim2.new(1, -10, 0, 0),
            Size = UDim2.new(0.45, -10, 1, 0),
            ZIndex = overlayZ + 6,
            Parent = rowBtn,
        })

        rowBtn.MouseEnter:Connect(function()
            Tween.Create(rowBtn, { BackgroundTransparency = 0.08 }, "Fast")
            Tween.Create(stroke, { Transparency = 0.1 }, "Fast")
        end)
        rowBtn.MouseLeave:Connect(function()
            Tween.Create(
                rowBtn,
                { BackgroundTransparency = if isPrimary then 0.14 else 0.3 },
                "Fast"
            )
            Tween.Create(stroke, { Transparency = if isPrimary then 0.2 else 0.38 }, "Fast")
        end)
        rowBtn.MouseButton1Down:Connect(function()
            self._clickingSpotlightResult = true
        end)
        rowBtn.MouseButton1Click:Connect(function()
            self._clickingSpotlightResult = false
            self:_CloseSpotlightSearch(true)
            self:_NavigateToSearchResult(match)
        end)

        table.insert(self._spotlightMatchButtons, rowBtn)
    end
end

function Window:_NavigateToSearchResult(match)
    if not match or self._destroyed then
        return
    end

    if self._searchBox and self._searchBox.Text ~= "" then
        self._searchBox.Text = ""
    end
    self:_ApplySearchFilter("")

    if match.isSettings then
        self:OpenSettings()
    else
        if match.tab then
            self:SelectTab(match.tab)
        end
        if match.subTab and type(match.subTab.Select) == "function" then
            match.subTab:Select()
        end
    end

    local targetFrame = match.targetFrame
    if targetFrame and targetFrame:IsA("GuiObject") and self._contentContainer then
        task.delay(0.06, function()
            if self._destroyed or not targetFrame.Parent or not self._contentContainer then
                return
            end
            local container = self._contentContainer
            local scale = math.max(0.1, self._baseScale or 1)
            local relY = (targetFrame.AbsolutePosition.Y - container.AbsolutePosition.Y) / scale
            local targetScroll = math.max(
                0,
                container.CanvasPosition.Y + relY - (container.AbsoluteSize.Y / scale) * 0.25
            )
            Tween.Create(
                container,
                { CanvasPosition = Vector2.new(0, targetScroll) },
                0.28,
                Enum.EasingStyle.Quart,
                Enum.EasingDirection.Out
            )

            -- Highlight pulse on landed element/card
            local prevBg = targetFrame.BackgroundTransparency
            targetFrame.BackgroundTransparency = math.min(prevBg, 0.22)
            Tween.Create(targetFrame, { BackgroundTransparency = prevBg }, 0.75)
        end)
    end
end

function Window:_OpenSpotlightSearch()
    if self._destroyed or not self._spotlightOverlay or self._spotlightOpen then
        return
    end

    self._spotlightOpen = true
    self._clickingSpotlightResult = false
    self._spotlightOverlay.Visible = true
    self._spotlightBackdrop.BackgroundColor3 = Colors.Background
    self._spotlightBackdrop.BackgroundTransparency = 1
    self._spotlightCaret.BackgroundColor3 = Colors.Accent
    self._spotlightUnderline.BackgroundColor3 = Colors.Accent
    self._spotlightInput.Text = ""
    self._spotlightTypedLabel.Text = ""
    self._spotlightPlaceholder.Visible = true
    self._spotlightPlaceholder.TextTransparency = 1
    self._spotlightHint.TextTransparency = 1
    self._spotlightCenter.Position = UDim2.new(0.5, 0, 0.45, 8)
    if self._spotlightCenterScale then
        self._spotlightCenterScale.Scale = 0.94
    end
    self:_RefreshSpotlightResults("")

    if not self._spotlightBlur or not self._spotlightBlur.Parent then
        local ok, blurInst = pcall(function()
            return Create.Instance("BlurEffect", {
                Name = "AcrylicSpotlightBlur",
                Size = 0,
                Enabled = true,
                Parent = Services.Lighting,
            })
        end)
        if ok and blurInst then
            self._spotlightBlur = blurInst
        end
    end
    if self._spotlightBlur then
        Tween.Create(self._spotlightBlur, { Size = 18 }, 0.22)
    end

    Tween.Create(self._spotlightBackdrop, { BackgroundTransparency = 0.04 }, 0.2)
    Tween.Create(self._spotlightHint, { TextTransparency = 0 }, 0.2)
    Tween.Create(self._spotlightPlaceholder, { TextTransparency = 0 }, 0.2)
    Tween.Create(
        self._spotlightCenter,
        { Position = UDim2.fromScale(0.5, 0.45) },
        0.24,
        Enum.EasingStyle.Quart,
        Enum.EasingDirection.Out
    )
    if self._spotlightCenterScale then
        Tween.Create(
            self._spotlightCenterScale,
            { Scale = 1 },
            0.24,
            Enum.EasingStyle.Back,
            Enum.EasingDirection.Out
        )
    end

    if self._startSpotlightCaret then
        self._startSpotlightCaret()
    end

    task.defer(function()
        if self._spotlightOpen and self._spotlightInput and self._spotlightInput.Parent then
            self._spotlightInput:CaptureFocus()
        end
    end)
end

function Window:_CloseSpotlightSearch(_navigating: boolean?)
    if not self._spotlightOpen then
        return
    end
    self._spotlightOpen = false
    self._clickingSpotlightResult = false

    if self._stopSpotlightCaret then
        self._stopSpotlightCaret()
    end
    if self._spotlightInput and self._spotlightInput:IsFocused() then
        self._spotlightInput:ReleaseFocus()
    end

    if self._spotlightBlur then
        Tween.Create(self._spotlightBlur, { Size = 0 }, 0.18)
    end
    if self._spotlightBackdrop then
        Tween.Create(self._spotlightBackdrop, { BackgroundTransparency = 1 }, 0.18)
    end
    if self._spotlightHint then
        Tween.Create(self._spotlightHint, { TextTransparency = 1 }, 0.14)
    end
    if self._spotlightPlaceholder then
        Tween.Create(self._spotlightPlaceholder, { TextTransparency = 1 }, 0.14)
    end
    if self._spotlightCenterScale then
        Tween.Create(self._spotlightCenterScale, { Scale = 0.95 }, 0.16)
    end

    task.delay(0.19, function()
        if not self._spotlightOpen and self._spotlightOverlay and self._spotlightOverlay.Parent then
            self._spotlightOverlay.Visible = false
            self:_RefreshSpotlightResults("")
        end
    end)
end

function Window:OpenSearch()
    self:_OpenSpotlightSearch()
end

function Window:CloseSearch()
    self:_CloseSpotlightSearch(false)
end

function Window:_SyncTopBarLayout(logicalWinWidth: number?, animate: boolean?)
    if not self._searchFrame or not self._searchFrame.Parent then
        return
    end

    local w = logicalWinWidth or self._size.Width or 760
    if not logicalWinWidth and self._container and self._container.AbsoluteSize.X > 0 then
        local scale = math.max(0.1, self._baseScale or 1)
        w = self._container.AbsoluteSize.X / scale
    end

    local controlButtonWidth = WindowChromeSizes.ControlFrameButtonWidth or 28
    local controlFrameGap = WindowChromeSizes.ControlFrameGap or 4
    local controlFrameRightInset = WindowChromeSizes.ControlFrameRightInset or 14
    local controlsOccupied = controlFrameRightInset
        + (controlButtonWidth * 3)
        + (controlFrameGap * 2)
    local rightEdgePadding = 12
    local searchLeft = 174
    local availW = w - searchLeft - controlsOccupied - rightEdgePadding
    local readableMinSearchW = 165
    local isIconMode = availW < readableMinSearchW
    local isFocused = self._searchBox ~= nil and self._searchBox:IsFocused()
    local showCompactIcon = isIconMode
    local hasQuery = self._searchBox ~= nil and self._searchBox.Text ~= ""

    local compactRightOffset = controlsOccupied + controlFrameGap
    local titleRightGap = if isIconMode then (compactRightOffset + controlButtonWidth + 12) else 174
    local titleMaxW = if isIconMode then math.max(66, w - 62 - titleRightGap) else 106
    if self._welcomeLabel then
        self._welcomeLabel.Size = UDim2.new(0, math.min(130, titleMaxW), 0, 18)
    end
    if self._titleLabel then
        self._titleLabel.Size = UDim2.new(0, math.min(130, titleMaxW), 0, 15)
    end

    if self._topBarDragArea then
        local dragReserve = if isIconMode
            then (compactRightOffset + controlButtonWidth + 8)
            else (controlsOccupied + 6)
        self._topBarDragArea.Size =
            UDim2.new(1, -dragReserve, 0, WindowChromeSizes.HeaderHeight or 56)
    end

    local targetPos: UDim2
    local targetSize: UDim2
    local targetAnchor: Vector2

    if showCompactIcon then
        self._compactSearchOpen = false
        targetAnchor = Vector2.new(1, 0)
        targetPos = UDim2.new(1, -compactRightOffset, 0, WindowChromeSizes.ControlFrameTop or 14)
        targetSize =
            UDim2.fromOffset(controlButtonWidth, WindowChromeSizes.ControlFrameHeight or 28)

        if self._searchTrigger then
            self._searchTrigger.Visible = true
        end
        if self._searchBox then
            self._searchBox.Visible = false
        end
        if self._searchIcon then
            self._searchIcon.AnchorPoint = Vector2.new(0.5, 0.5)
            self._searchIcon.Position = UDim2.fromScale(0.5, 0.5)
            self._searchIcon.Size = UDim2.fromOffset(15, 15)
            self._searchIcon.ImageColor3 = if hasQuery
                then Colors.Accent
                elseif self._compactSearchHover then Colors.Text
                else Colors.TextDark
        end
        self._searchFrame.BackgroundTransparency = if self._compactSearchHover
            then 0.35
            elseif hasQuery then 0.15
            else 1
        if self._searchStroke then
            self._searchStroke.Transparency = if self._compactSearchHover or hasQuery
                then 0.25
                else 1
        end
        if self._searchShadow then
            (self._searchShadow :: any).Transparency = if self._compactSearchHover or hasQuery
                then 0.65
                else 1
        end
    else
        self._compactSearchOpen = false
        targetAnchor = Vector2.zero
        targetPos = UDim2.new(0, searchLeft, 0, 13)
        targetSize = UDim2.new(0, math.clamp(availW, readableMinSearchW, 250), 0, 30)

        if self._searchTrigger then
            self._searchTrigger.Visible = false
        end
        if self._searchBox then
            self._searchBox.Visible = true
        end
        if self._searchIcon then
            self._searchIcon.AnchorPoint = Vector2.new(0, 0.5)
            self._searchIcon.Position = UDim2.new(0, 11, 0.5, 0)
            self._searchIcon.Size = UDim2.fromOffset(14, 14)
        end
        self._searchFrame.BackgroundTransparency = 0.06
        if self._searchStroke then
            self._searchStroke.Transparency = if isFocused then 0 else 0.2
        end
        if self._searchShadow then
            (self._searchShadow :: any).Transparency = 0.52
        end
    end

    self._searchFrame.AnchorPoint = targetAnchor
    if animate then
        Tween.Create(self._searchFrame, {
            Position = targetPos,
            Size = targetSize,
        }, "Fast")
    else
        self._searchFrame.Position = targetPos
        self._searchFrame.Size = targetSize
    end
end

function Window:_SyncResponsivePadding(logicalWinWidth: number?)
    self:_SyncTopBarLayout(logicalWinWidth, false)
    if not self._contentPadding then
        return
    end
    local w = logicalWinWidth or self._size.Width or 760
    if not logicalWinWidth and self._container and self._container.AbsoluteSize.X > 0 then
        local scale = math.max(0.1, self._baseScale or 1)
        w = self._container.AbsoluteSize.X / scale
    end
    local padX = if w >= 660 then 18 elseif w >= 520 then 12 else 10
    local padTop = if w >= 660 then 10 else 8
    local padBottom = if w >= 660 then 12 else 10
    self._contentPadding.PaddingLeft = UDim.new(0, padX)
    self._contentPadding.PaddingRight = UDim.new(0, padX)
    self._contentPadding.PaddingTop = UDim.new(0, padTop)
    self._contentPadding.PaddingBottom = UDim.new(0, padBottom)
end

function Window:_UpdateViewportLayout(recenter: boolean?)
    if self._destroyed or not self._container or not self._container.Parent then
        return
    end

    local viewport = Device.GetViewportSize()
    local fitScale, marginX, topMargin, bottomMargin = self:_ComputeViewportScale()
    local prevScale = self._baseScale or 1
    self._baseScale = fitScale

    if self._containerScale and self._visible and not self._isAnimatingClose then
        self._containerScale.Scale = fitScale
    end

    local isMobile = Device.IsMobile()
    if self._resizeBtn then
        self._resizeBtn.Visible = not isMobile
    end
    if isMobile and not self._mobileToggle then
        self:_SetupMobileToggle()
        if self._mobileToggle then
            self._mobileToggle.Visible = self._minimized
        end
    end

    if self._mobileToggle then
        local isCompact = viewport.X < 960 or viewport.Y < 600
        local isLandscapeCompact = isCompact and viewport.X > viewport.Y
        local toggleSize = if isCompact then 40 else (WindowChromeSizes.MobileToggleSize or 50)
        local toggleX = if isLandscapeCompact then 54 else (WindowChromeSizes.MobileToggleX or 15)
        self._mobileToggle.Size = UDim2.fromOffset(toggleSize, toggleSize)
        self._mobileToggle.Position = UDim2.new(0, toggleX, 0.3, 0)
    end

    local scaledW = math.round(self._size.Width * fitScale)
    local scaledH = math.round(self._size.Height * fitScale)

    if recenter or math.abs(fitScale - prevScale) > 0.01 then
        local centerX = math.round((viewport.X - scaledW) * 0.5)
        local centerY =
            math.round(topMargin + (viewport.Y - topMargin - bottomMargin - scaledH) * 0.5)
        local finalX =
            math.clamp(centerX, marginX, math.max(marginX, viewport.X - scaledW - marginX))
        local finalY =
            math.clamp(centerY, topMargin, math.max(topMargin, viewport.Y - scaledH - bottomMargin))
        local targetPos = UDim2.fromOffset(finalX, finalY)
        self._container.Position = targetPos
        if self._restorePos then
            self._restorePos = targetPos
        end
    else
        local curPos = self._container.Position
        local parentSize = if self._screenGui and self._screenGui.AbsoluteSize.X > 0
            then self._screenGui.AbsoluteSize
            else viewport
        local curX = curPos.X.Scale * parentSize.X + curPos.X.Offset
        local curY = curPos.Y.Scale * parentSize.Y + curPos.Y.Offset
        local clampedX =
            math.clamp(curX, marginX, math.max(marginX, viewport.X - scaledW - marginX))
        local clampedY =
            math.clamp(curY, topMargin, math.max(topMargin, viewport.Y - scaledH - bottomMargin))
        if math.abs(clampedX - curX) >= 1 or math.abs(clampedY - curY) >= 1 then
            self._container.Position = UDim2.fromOffset(math.round(clampedX), math.round(clampedY))
        end
    end

    if self._trackerCard and type(self._trackerCard.SyncDockedLayout) == "function" then
        self._trackerCard:SyncDockedLayout()
    end
    self:_SyncResponsivePadding()
end

function Window:_SetupViewportWatcher()
    local function bindCamera(cam: Camera?)
        if self._cameraViewportConn then
            self._cameraViewportConn:Disconnect()
            self._cameraViewportConn = nil
        end
        if cam then
            self._cameraViewportConn = cam:GetPropertyChangedSignal("ViewportSize")
                :Connect(function()
                    self:_UpdateViewportLayout(true)
                end)
        end
    end

    bindCamera(workspace.CurrentCamera)
    table.insert(
        self._connections,
        workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
            bindCamera(workspace.CurrentCamera)
            self:_UpdateViewportLayout(true)
        end)
    )

    if self._screenGui then
        table.insert(
            self._connections,
            self._screenGui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
                self:_UpdateViewportLayout(true)
            end)
        )
    end
end

function Window:_RestoreMinimizeHiddenChildren()
    if not self._minimizeHiddenChildren then
        return
    end
    for _, child in ipairs(self._minimizeHiddenChildren) do
        if child and child.Parent then
            child.Visible = true
        end
    end
    table.clear(self._minimizeHiddenChildren)
end

function Window:_SetOpenState(shouldShow: boolean)
    if self._destroyed or not self._container or not self._container.Parent then
        return
    end

    self._visAnimToken += 1
    local token = self._visAnimToken
    local isClosing = not shouldShow

    self._visible = shouldShow
    self._minimized = isClosing
    if self._minimizedChangedEvent then
        self._minimizedChangedEvent:Fire(self._minimized)
    end

    if self._acrylicBlur then
        self._acrylicBlur:SetEnabled(shouldShow)
    end

    if isClosing then
        if self._spotlightOpen then
            self:_CloseSpotlightSearch(false)
        end
        self:_ApplyMouseUnlockState(false)
    else
        self:_ApplyMouseUnlockState(true)
    end

    if self._mobileToggle then
        self._mobileToggle.Visible = isClosing
    end

    local baseScale = self._baseScale or 1
    local width = self._size.Width
    local height = self._size.Height

    local function offsetForScale(basePos: UDim2, scale: number, liftY: number): UDim2
        local dx = math.floor(width * (baseScale - scale) * 0.5 + 0.5)
        local dy = math.floor(height * (baseScale - scale) * 0.5 + 0.5) + liftY
        return UDim2.new(
            basePos.X.Scale,
            basePos.X.Offset + dx,
            basePos.Y.Scale,
            basePos.Y.Offset + dy
        )
    end

    if isClosing then
        if not self._isAnimatingClose then
            self._restorePos = self._container.Position
        end
        self._isAnimatingClose = true

        local basePos = self._restorePos or self._container.Position
        local targetScale = baseScale * 0.86
        local closedPos = offsetForScale(basePos, targetScale, math.round(-24 * baseScale))

        if self._minimizeVeil then
            self._minimizeVeil.BackgroundColor3 = Colors.Background
            self._minimizeVeil.BackgroundTransparency = 1
            self._minimizeVeil.Visible = true
            Tween.Create(
                self._minimizeVeil,
                { BackgroundTransparency = 0.04 },
                0.13,
                Enum.EasingStyle.Quad,
                Enum.EasingDirection.In
            )
        end

        if self._containerScale then
            Tween.Create(
                self._containerScale,
                { Scale = targetScale },
                0.28,
                Enum.EasingStyle.Quint,
                Enum.EasingDirection.InOut
            )
        end
        Tween.Create(
            self._container,
            { Position = closedPos },
            0.28,
            Enum.EasingStyle.Quint,
            Enum.EasingDirection.InOut
        )
        if self._shadow then
            Tween.Create(
                self._shadow,
                { ImageTransparency = 1 },
                0.2,
                Enum.EasingStyle.Quad,
                Enum.EasingDirection.Out
            )
        end
        if self._containerStroke then
            Tween.Create(
                self._containerStroke,
                { Transparency = 1 },
                0.24,
                Enum.EasingStyle.Quad,
                Enum.EasingDirection.In
            )
        end

        -- Stage 2: once the veil dissolves internal elements, fade the clean card out smoothly
        task.delay(0.13, function()
            if self._destroyed or self._visAnimToken ~= token or self._visible then
                return
            end

            self:_RestoreMinimizeHiddenChildren()
            for _, child in ipairs(self._container:GetChildren()) do
                if
                    child:IsA("GuiObject")
                    and child ~= self._shadow
                    and child ~= self._minimizeVeil
                    and child.Visible
                then
                    child.Visible = false
                    table.insert(self._minimizeHiddenChildren, child)
                end
            end

            Tween.Create(
                self._container,
                { BackgroundTransparency = 1 },
                0.15,
                Enum.EasingStyle.Quad,
                Enum.EasingDirection.Out
            )
            if self._minimizeVeil then
                Tween.Create(
                    self._minimizeVeil,
                    { BackgroundTransparency = 1 },
                    0.15,
                    Enum.EasingStyle.Quad,
                    Enum.EasingDirection.Out
                )
            end
        end)

        task.delay(0.29, function()
            if not self._destroyed and self._visAnimToken == token and not self._visible then
                self._isAnimatingClose = false
                if self._container and self._container.Parent then
                    self._container.Visible = false
                    self._container.BackgroundTransparency = 0.02
                    if self._restorePos then
                        self._container.Position = self._restorePos
                    end
                end
                self:_RestoreMinimizeHiddenChildren()
                if self._minimizeVeil then
                    self._minimizeVeil.Visible = false
                    self._minimizeVeil.BackgroundTransparency = 1
                end
                if self._containerScale then
                    self._containerScale.Scale = self._baseScale or 1
                end
                if self._containerStroke then
                    self._containerStroke.Transparency = 0.15
                end
                if self._shadow then
                    self._shadow.ImageTransparency = 0.55
                end
            end
        end)
    else
        local targetPos = self._restorePos or self._container.Position
        self._restorePos = nil
        self._isAnimatingClose = false
        self:_RestoreMinimizeHiddenChildren()

        local startScale = baseScale * 0.88
        local startPos = offsetForScale(targetPos, startScale, math.round(-18 * baseScale))

        self._container.Position = startPos
        self._container.Visible = true
        self._container.BackgroundTransparency = 0.35
        if self._containerScale then
            self._containerScale.Scale = startScale
        end
        if self._containerStroke then
            self._containerStroke.Transparency = 0.85
        end
        if self._shadow then
            self._shadow.ImageTransparency = 1
        end
        if self._minimizeVeil then
            self._minimizeVeil.BackgroundColor3 = Colors.Background
            self._minimizeVeil.BackgroundTransparency = 0.14
            self._minimizeVeil.Visible = true
            Tween.Create(
                self._minimizeVeil,
                { BackgroundTransparency = 1 },
                0.24,
                Enum.EasingStyle.Quad,
                Enum.EasingDirection.Out
            )
        end

        Tween.Create(self._container, {
            BackgroundTransparency = 0.02,
            Position = targetPos,
        }, 0.34, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
        if self._containerScale then
            Tween.Create(
                self._containerScale,
                { Scale = baseScale },
                0.36,
                Enum.EasingStyle.Quint,
                Enum.EasingDirection.Out
            )
        end
        if self._containerStroke then
            Tween.Create(
                self._containerStroke,
                { Transparency = 0.15 },
                0.28,
                Enum.EasingStyle.Quad,
                Enum.EasingDirection.Out
            )
        end
        if self._shadow then
            Tween.Create(
                self._shadow,
                { ImageTransparency = 0.55 },
                0.3,
                Enum.EasingStyle.Quad,
                Enum.EasingDirection.Out
            )
        end

        task.delay(0.25, function()
            if not self._destroyed and self._visAnimToken == token and self._visible then
                if self._minimizeVeil then
                    self._minimizeVeil.Visible = false
                    self._minimizeVeil.BackgroundTransparency = 1
                end
            end
        end)
    end
end

function Window:_ToggleMinimize()
    self:_SetOpenState(false)
end

function Window:_SetupKeybinds()
    table.insert(
        self._connections,
        Services.UserInputService.InputBegan:Connect(function(input, gameProcessed)
            if gameProcessed then
                return
            end

            if input.KeyCode == self._toggleKey then
                self:Toggle()
            end

            for _, keybindData in pairs(self._keybinds) do
                if input.KeyCode == keybindData.key then
                    keybindData.callback()
                end
            end
        end)
    )
end

function Window:_SetupMobileToggle()
    self._mobileToggle = Create.Instance("ImageButton", {
        Name = "MobileToggle",
        ImageColor3 = Colors.Text,
        BackgroundColor3 = Colors.Background,
        BackgroundTransparency = 0.1,
        Position = UDim2.new(
            0,
            WindowChromeSizes.MobileToggleX or 15,
            0.5,
            WindowChromeSizes.MobileToggleYOffset or -25
        ),
        Size = UDim2.new(
            0,
            WindowChromeSizes.MobileToggleSize or 50,
            0,
            WindowChromeSizes.MobileToggleSize or 50
        ),
        AnchorPoint = Vector2.new(0, 0.5),
        Visible = false,
        Parent = self._screenGui,
    })
    Create.ApplyIcon(self._mobileToggle, nil, WindowIcons.MobileToggle)
    self._mobileToggle.Visible = self._minimized

    Create.Corner(self._mobileToggle, WindowChromeSizes.MobileToggleCorner or 25)
    Create.Stroke(self._mobileToggle)

    local dragging = false
    local dragStart: Vector3?
    local startPos: UDim2?

    table.insert(
        self._connections,
        self._mobileToggle.InputBegan:Connect(function(input)
            if
                input.UserInputType == Enum.UserInputType.Touch
                or input.UserInputType == Enum.UserInputType.MouseButton1
            then
                dragging = true
                dragStart = input.Position
                startPos = self._mobileToggle.Position
            end
        end)
    )

    table.insert(
        self._connections,
        self._mobileToggle.InputEnded:Connect(function(input)
            if
                input.UserInputType == Enum.UserInputType.Touch
                or input.UserInputType == Enum.UserInputType.MouseButton1
            then
                if dragging and dragStart then
                    local delta = input.Position - dragStart
                    if delta.Magnitude < (WindowChromeSizes.MobileTapThreshold or 10) then
                        self:Toggle()
                    end
                end
                dragging = false
            end
        end)
    )

    table.insert(
        self._connections,
        Services.UserInputService.InputChanged:Connect(function(input)
            if
                dragging
                and dragStart
                and startPos
                and (
                    input.UserInputType == Enum.UserInputType.Touch
                    or input.UserInputType == Enum.UserInputType.MouseMovement
                )
            then
                local delta = input.Position - dragStart
                self._mobileToggle.Position = UDim2.new(
                    startPos.X.Scale,
                    startPos.X.Offset + delta.X,
                    startPos.Y.Scale,
                    startPos.Y.Offset + delta.Y
                )
            end
        end)
    )
end

--[[
    Toggles window visibility
]]
function Window:Toggle()
    self:_SetOpenState(not self._visible)
end

--[[
    Sets the toggle key for showing/hiding the window

    @param keyCode Enum.KeyCode - The key to use
]]
function Window:SetToggleKey(keyCode: Enum.KeyCode)
    self._toggleKey = keyCode
end

--[[
    Sets the topbar logo image.

    @param assetId string? - Roblox asset ID. Defaults to the built-in logo.
]]
function Window:Logo(assetId: string?)
    if self._logoIcon then
        self._logo = assetId or WindowIcons.Logo or "rbxassetid://72589331068814"
        Create.ApplyIcon(self._logoIcon, self._logo)
    end
end

--[[
    Shows a notification

    @param config NotificationConfig - Notification configuration
]]
function Window:Notify(config)
    return Notification.Show(config, self._screenGui, self._title)
end

--[[
    Creates (or returns) the top-center Dynamic Island HUD linked to this window.

    @param config DynamicIslandConfig? - Optional island overrides
    @return DynamicIsland
]]
function Window:CreateDynamicIsland(config: DynamicIsland.DynamicIslandConfig?)
    if self._dynamicIsland then
        return self._dynamicIsland
    end

    local resolvedConfig = if config then table.clone(config) else {}
    resolvedConfig.Window = self
    resolvedConfig.Parent = resolvedConfig.Parent or self._screenGui
    resolvedConfig.Title = resolvedConfig.Title or self._title
    resolvedConfig.Icon = resolvedConfig.Icon or self._logo
    if resolvedConfig.Visible == nil and self._dynamicIslandVisible ~= nil then
        resolvedConfig.Visible = self._dynamicIslandVisible
    end

    self._dynamicIsland = DynamicIsland.new(resolvedConfig)
    if self._dynamicIslandToggle and type(self._dynamicIslandToggle.SetValue) == "function" then
        self._dynamicIslandToggle:SetValue(self._dynamicIsland:GetVisible())
    end
    return self._dynamicIsland
end

function Window:GetDynamicIsland()
    return self._dynamicIsland
end

--[[
    Displays a status/telemetry update inside the window's Dynamic Island drawer
    (creating the island automatically if not yet created).

    @param statusConfig DynamicIsland.StatusConfig
    @return DynamicIsland
]]
function Window:ShowIslandStatus(statusConfig: DynamicIsland.StatusConfig)
    local island = self:CreateDynamicIsland()
    island:ShowStatus(statusConfig)
    return island
end

--[[
    Creates (or returns) an external floating TrackerCard HUD linked to this window.

    @param config TrackerCardConfig? - Optional tracker card configuration
    @return TrackerCard
]]
function Window:CreateTrackerCard(config: TrackerCard.TrackerCardConfig?)
    if self._trackerCard then
        return self._trackerCard
    end

    local resolvedConfig = if config then table.clone(config) else {}
    resolvedConfig.Window = self
    resolvedConfig.Parent = resolvedConfig.Parent or self._screenGui

    self._trackerCard = TrackerCard.new(resolvedConfig)
    return self._trackerCard
end

function Window:GetTrackerCard()
    return self._trackerCard
end

--[[
    Creates a new section in the sidebar

    @param name string - Section name
    @return Section - Section instance
]]
function Window:_SyncSettingsButtonVisual()
    if self._settingsBtn and self._settingsBtn.Parent then
        Tween.Create(self._settingsBtn, {
            ImageColor3 = if self._settingsOpen
                then Colors.Accent
                elseif self._settingsHovered then Colors.Text
                else Colors.TextDark,
        }, "Fast")
    end
    if self._settingsControlFrame and self._settingsControlFrame.Parent then
        Tween.Create(self._settingsControlFrame, {
            BackgroundTransparency = if self._settingsOpen or self._settingsHovered
                then 0.55
                else 1,
        }, "Fast")
    end
end

function Window:_CreateDashboardTab()
    local Section = require(script.Parent.Parent.Components.Section)
    local dashSection = Section.new(self, "")
    table.insert(self._sections, dashSection)

    local dashTab = dashSection:CreateTab(
        "Dashboard",
        WindowIcons.MobileToggle or "rbxassetid://112235310154264"
    )
    local dashRoot = dashTab._content

    local function detectExecutorName(): string
        for _, fnName in ipairs({ "identifyexecutor", "getexecutorname" }) do
            local fn = safeGet(fnName)
            if fn then
                local ok, res = pcall(fn)
                if ok and type(res) == "string" and res ~= "" then
                    return res
                end
            end
        end
        return if Services.RunService:IsStudio() then "Studio" else "Roblox"
    end

    local function formatClockHms(totalSeconds: number): string
        local clamped = math.max(0, math.floor(totalSeconds))
        local hrs = math.floor(clamped / 3600)
        local mins = math.floor((clamped % 3600) / 60)
        local secs = clamped % 60
        return string.format("%02dh %02dm %02ds", hrs, mins, secs)
    end

    local localPlayer = Services.Players.LocalPlayer
    local executorName = detectExecutorName()
    local initialGameName = if game.PlaceId > 0
        then ("Place #" .. tostring(game.PlaceId))
        else "Place1 (Studio)"

    -- 1. Hero Welcome Banner
    local heroWrapper = Create.Instance("Frame", {
        Name = "HubWelcomeWrapper",
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Size = UDim2.new(1, 0, 0, 174),
        ClipsDescendants = false,
        Parent = dashRoot,
    })

    local heroCard = Create.Instance("Frame", {
        Name = "HubWelcomeCard",
        BackgroundColor3 = Colors.Background,
        BackgroundTransparency = 0.02,
        BorderSizePixel = 0,
        Position = UDim2.fromOffset(0, 26),
        Size = UDim2.new(1, 0, 0, 148),
        ClipsDescendants = false,
        Parent = heroWrapper,
    })
    Create.Corner(heroCard, Sizes.Corner.Window or 14)
    local heroStroke = Create.Stroke(heroCard, Colors.Border, 0.15, 1, {
        BorderStrokePosition = Enum.BorderStrokePosition.Inner,
        LineJoinMode = Enum.LineJoinMode.Round,
    })
    Create.Gradient(heroStroke, {
        Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(185, 185, 185)),
        Rotation = 90,
    })
    Create.Shadow(heroCard, {
        Transparency = 0.42,
        BlurRadius = 12,
        Offset = UDim2.fromOffset(0, 4),
        ShowBehindParent = false,
    })

    local heroGlowClip = Create.Instance("Frame", {
        Name = "HeroGlowClip",
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Size = UDim2.fromScale(1, 1),
        ClipsDescendants = true,
        ZIndex = 1,
        Parent = heroCard,
    })
    Create.Corner(heroGlowClip, Sizes.Corner.Window or 14)

    local heroAmbientWash = Create.Instance("Frame", {
        Name = "AmbientWash",
        BackgroundColor3 = Color3.fromRGB(255, 255, 255),
        BackgroundTransparency = 0,
        BorderSizePixel = 0,
        Size = UDim2.fromScale(1, 1),
        ZIndex = 1,
        Parent = heroGlowClip,
    })
    Create.Corner(heroAmbientWash, Sizes.Corner.Window or 14)
    Create.Instance("UIGradient", {
        Color = ColorSequence.new(Color3.fromRGB(220, 228, 240), Color3.fromRGB(255, 255, 255)),
        Transparency = NumberSequence.new({
            NumberSequenceKeypoint.new(0, 1),
            NumberSequenceKeypoint.new(0.38, 0.99),
            NumberSequenceKeypoint.new(0.62, 0.95),
            NumberSequenceKeypoint.new(0.82, 0.89),
            NumberSequenceKeypoint.new(1, 0.94),
        }),
        Rotation = 0,
        Parent = heroAmbientWash,
    })

    local playerAvatarImg = Create.Instance("ImageLabel", {
        Name = "PlayerAvatar",
        BackgroundTransparency = 1,
        AnchorPoint = Vector2.new(1, 1),
        Position = UDim2.new(1, -14, 1, -1),
        Size = UDim2.fromOffset(180, 180),
        ScaleType = Enum.ScaleType.Fit,
        ZIndex = 4,
        Parent = heroCard,
    })

    if localPlayer then
        task.spawn(function()
            local ok, thumb = pcall(function()
                return Services.Players:GetUserThumbnailAsync(
                    localPlayer.UserId,
                    Enum.ThumbnailType.AvatarBust,
                    Enum.ThumbnailSize.Size420x420
                )
            end)
            if ok and thumb and thumb ~= "" and playerAvatarImg.Parent then
                playerAvatarImg.Image = thumb
            end
        end)
    end

    local displayName = if localPlayer and localPlayer.DisplayName ~= ""
        then localPlayer.DisplayName
        elseif localPlayer then localPlayer.Name
        else "Player"
    local userIdText = if localPlayer then tostring(localPlayer.UserId) else "0"
    local accountAgeText = if localPlayer then (tostring(localPlayer.AccountAge) .. "d") else "0d"

    local heroLeft = Create.Instance("Frame", {
        Name = "HeroContent",
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Position = UDim2.fromOffset(22, 16),
        Size = UDim2.new(1, -214, 1, -32),
        ZIndex = 3,
        Parent = heroCard,
    })

    local heroGameNameLbl = Create.Instance("TextLabel", {
        Name = "HeroGameName",
        FontFace = Fonts.Medium,
        Text = initialGameName,
        TextColor3 = Colors.TextDark,
        TextSize = 13,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
        BackgroundTransparency = 1,
        Position = UDim2.fromOffset(0, 0),
        Size = UDim2.new(1, 0, 0, 18),
        Parent = heroLeft,
    })

    local welcomeTitleLbl = Create.Instance("TextLabel", {
        Name = "WelcomeHubTitle",
        FontFace = Fonts.Bold,
        Text = "Welcome to Acrylic Hub,\n" .. displayName,
        TextColor3 = Colors.Text,
        TextSize = 21,
        LineHeight = 1.12,
        TextWrapped = true,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Top,
        BackgroundTransparency = 1,
        Position = UDim2.fromOffset(0, 26),
        Size = UDim2.new(1, 0, 0, 52),
        Parent = heroLeft,
    })

    local heroBottomRow = Create.Instance("Frame", {
        Name = "HeroBottomRow",
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        AnchorPoint = Vector2.new(0, 1),
        Position = UDim2.new(0, 0, 1, 0),
        Size = UDim2.new(1, 0, 0, 28),
        Parent = heroLeft,
    })
    local heroBottomLayout = Create.ListLayout(
        heroBottomRow,
        10,
        Enum.SortOrder.LayoutOrder,
        Enum.FillDirection.Horizontal
    )
    heroBottomLayout.VerticalAlignment = Enum.VerticalAlignment.Center

    local welcomeMetaLbl = Create.Instance("TextLabel", {
        Name = "PlayerMeta",
        FontFace = Fonts.Regular,
        Text = "ID: " .. userIdText .. "  •  Account: " .. accountAgeText,
        TextColor3 = Colors.TextDark,
        TextSize = 11,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Center,
        TextTruncate = Enum.TextTruncate.AtEnd,
        BackgroundTransparency = 1,
        AutomaticSize = Enum.AutomaticSize.X,
        Size = UDim2.fromOffset(0, 28),
        LayoutOrder = 1,
        Parent = heroBottomRow,
    })

    -- 2. Current Game & Server Info Row
    local envRow = Create.Instance("Frame", {
        Name = "EnvironmentRow",
        BackgroundTransparency = 1,
        Size = UDim2.new(1, 0, 0, 84),
        Parent = dashRoot,
    })

    local gameCard = Create.Instance("Frame", {
        Name = "ExperienceCard",
        BackgroundColor3 = Colors.Background,
        BackgroundTransparency = 0.02,
        BorderSizePixel = 0,
        Size = UDim2.new(0.52, -5, 1, 0),
        Parent = envRow,
    })
    Create.Corner(gameCard, Sizes.Corner.Window or 14)
    local gameCardStroke = Create.Stroke(gameCard, Colors.Border, 0.15, 1, {
        BorderStrokePosition = Enum.BorderStrokePosition.Inner,
        LineJoinMode = Enum.LineJoinMode.Round,
    })
    Create.Shadow(gameCard, {
        Transparency = 0.42,
        BlurRadius = 10,
        Offset = UDim2.fromOffset(0, 3),
        ShowBehindParent = false,
    })
    Create.Padding(gameCard, 12, 12, 14, 14)

    local gameThumbFrame = Create.Instance("Frame", {
        Name = "GameThumbBox",
        BackgroundColor3 = Colors.Secondary,
        BackgroundTransparency = 0.04,
        BorderSizePixel = 0,
        AnchorPoint = Vector2.new(0, 0.5),
        Position = UDim2.new(0, 0, 0.5, 0),
        Size = UDim2.fromOffset(58, 58),
        ClipsDescendants = true,
        Parent = gameCard,
    })
    Create.Corner(gameThumbFrame, Sizes.Corner.Large or 10)
    local gameThumbStroke = Create.Stroke(gameThumbFrame, Colors.Border, 0.15, 1)

    local fallbackThumb = self._logo or WindowIcons.Logo or "rbxassetid://72589331068814"
    local initialThumb = if game.GameId > 0
        then ("rbxthumb://type=GameIcon&id=" .. tostring(game.GameId) .. "&w=150&h=150")
        elseif game.PlaceId > 0 then (
            "rbxthumb://type=Asset&id="
            .. tostring(game.PlaceId)
            .. "&w=150&h=150"
        )
        else fallbackThumb

    local gameThumbImg = Create.Instance("ImageLabel", {
        Name = "GameIcon",
        BackgroundTransparency = 1,
        Size = UDim2.fromScale(1, 1),
        ScaleType = Enum.ScaleType.Crop,
        Image = initialThumb,
        Parent = gameThumbFrame,
    })

    Create.Instance("TextLabel", {
        Name = "Caption",
        FontFace = Fonts.Medium,
        Text = "CURRENT EXPERIENCE",
        TextColor3 = Colors.TextFade,
        TextSize = 9,
        TextXAlignment = Enum.TextXAlignment.Left,
        BackgroundTransparency = 1,
        Position = UDim2.fromOffset(70, 5),
        Size = UDim2.new(1, -70, 0, 13),
        Parent = gameCard,
    })

    local expTitle = Create.Instance("TextLabel", {
        Name = "GameName",
        FontFace = Fonts.Bold,
        Text = initialGameName,
        TextColor3 = Colors.Text,
        TextSize = 14,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
        BackgroundTransparency = 1,
        Position = UDim2.fromOffset(70, 20),
        Size = UDim2.new(1, -70, 0, 19),
        Parent = gameCard,
    })

    local runtimeEnvLabel = if Services.RunService:IsStudio()
        then "Roblox Studio"
        else "Roblox Client"
    local expMeta = Create.Instance("TextLabel", {
        Name = "GameMeta",
        FontFace = Fonts.Light,
        Text = "Place ID: " .. tostring(game.PlaceId) .. "  •  " .. runtimeEnvLabel,
        TextColor3 = Colors.TextDark,
        TextSize = 11,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
        BackgroundTransparency = 1,
        Position = UDim2.fromOffset(70, 41),
        Size = UDim2.new(1, -70, 0, 15),
        Parent = gameCard,
    })

    if game.PlaceId > 0 or game.GameId > 0 then
        task.spawn(function()
            local resolvedInfo = nil
            if game.PlaceId > 0 then
                local ok, info = pcall(function()
                    return game:GetService("MarketplaceService"):GetProductInfoAsync(game.PlaceId)
                end)
                if ok and type(info) == "table" then
                    resolvedInfo = info
                    if info.Name then
                        local resolvedName = tostring(info.Name)
                        if expTitle.Parent then
                            expTitle.Text = resolvedName
                        end
                        if heroGameNameLbl.Parent then
                            heroGameNameLbl.Text = resolvedName
                        end
                    end
                    if expMeta.Parent then
                        local creator = if info.Creator and info.Creator.Name
                            then tostring(info.Creator.Name)
                            else runtimeEnvLabel
                        expMeta.Text = "Place ID: "
                            .. tostring(game.PlaceId)
                            .. "  •  "
                            .. creator
                    end
                end
            end

            -- Verify primary thumbnail loaded; fall through icon candidates on failure
            local function tryAsset(url: string): boolean
                if not gameThumbImg.Parent or url == "" then
                    return false
                end
                gameThumbImg.Image = url
                local fetched = false
                pcall(function()
                    game:GetService("ContentProvider"):PreloadAsync({ url }, function(_, status)
                        if status == Enum.AssetFetchStatus.Success then
                            fetched = true
                        end
                    end)
                end)
                return fetched or gameThumbImg.IsLoaded
            end

            if gameThumbImg.Parent and not gameThumbImg.IsLoaded then
                local candidates = {}
                if game.GameId > 0 then
                    table.insert(
                        candidates,
                        "rbxthumb://type=GameIcon&id=" .. tostring(game.GameId) .. "&w=150&h=150"
                    )
                end
                local iconAssetId = resolvedInfo and tonumber(resolvedInfo.IconImageAssetId)
                if iconAssetId and iconAssetId > 0 then
                    table.insert(
                        candidates,
                        "rbxthumb://type=Asset&id=" .. tostring(iconAssetId) .. "&w=150&h=150"
                    )
                    table.insert(candidates, "rbxassetid://" .. tostring(iconAssetId))
                end
                if game.PlaceId > 0 then
                    table.insert(
                        candidates,
                        "rbxthumb://type=Asset&id=" .. tostring(game.PlaceId) .. "&w=150&h=150"
                    )
                end

                local loaded = false
                for _, url in ipairs(candidates) do
                    if tryAsset(url) then
                        loaded = true
                        break
                    end
                end
                if not loaded and gameThumbImg.Parent then
                    gameThumbImg.Image = fallbackThumb
                end
            end
        end)
    end

    local serverCard = Create.Instance("Frame", {
        Name = "ServerCard",
        BackgroundColor3 = Colors.Background,
        BackgroundTransparency = 0.02,
        BorderSizePixel = 0,
        AnchorPoint = Vector2.new(1, 0),
        Position = UDim2.fromScale(1, 0),
        Size = UDim2.new(0.48, -5, 1, 0),
        Parent = envRow,
    })
    Create.Corner(serverCard, Sizes.Corner.Window or 14)
    local serverCardStroke = Create.Stroke(serverCard, Colors.Border, 0.15, 1, {
        BorderStrokePosition = Enum.BorderStrokePosition.Inner,
        LineJoinMode = Enum.LineJoinMode.Round,
    })
    Create.Shadow(serverCard, {
        Transparency = 0.42,
        BlurRadius = 10,
        Offset = UDim2.fromOffset(0, 3),
        ShowBehindParent = false,
    })
    Create.Padding(serverCard, 8, 8, 14, 14)

    local function buildServerStatRow(
        order: number,
        labelTxt: string,
        initialVal: string,
        showDivider: boolean
    ): TextLabel
        local row = Create.Instance("Frame", {
            Name = "Row_" .. tostring(order),
            BackgroundTransparency = 1,
            Position = UDim2.new(0, 0, 0, (order - 1) * 23),
            Size = UDim2.new(1, 0, 0, 22),
            Parent = serverCard,
        })

        Create.Instance("TextLabel", {
            Name = "Key",
            FontFace = Fonts.Medium,
            Text = labelTxt,
            TextColor3 = Colors.TextDark,
            TextSize = 11,
            TextXAlignment = Enum.TextXAlignment.Left,
            BackgroundTransparency = 1,
            Size = UDim2.new(0.48, 0, 1, 0),
            Parent = row,
        })

        local valLbl = Create.Instance("TextLabel", {
            Name = "Value",
            FontFace = Fonts.Bold,
            Text = initialVal,
            TextColor3 = Colors.Text,
            TextSize = 12,
            TextXAlignment = Enum.TextXAlignment.Right,
            TextTruncate = Enum.TextTruncate.AtEnd,
            BackgroundTransparency = 1,
            AnchorPoint = Vector2.new(1, 0),
            Position = UDim2.fromScale(1, 0),
            Size = UDim2.new(0.52, 0, 1, 0),
            Parent = row,
        })

        if showDivider then
            Create.Instance("Frame", {
                Name = "Divider",
                BackgroundColor3 = Colors.Border,
                BackgroundTransparency = 0.3,
                BorderSizePixel = 0,
                Position = UDim2.new(0, 0, 1, -1),
                Size = UDim2.new(1, 0, 0, 1),
                Parent = row,
            })
        end

        return valLbl
    end

    local shortJob = if game.JobId ~= "" then string.sub(game.JobId, 1, 8) else "Local"
    local playersValLbl = buildServerStatRow(
        1,
        "Players Online",
        tostring(#Services.Players:GetPlayers()) .. " / " .. tostring(Services.Players.MaxPlayers),
        true
    )
    local uptimeValLbl =
        buildServerStatRow(2, "Server Uptime", formatClockHms(workspace.DistributedGameTime), true)
    local serverInfoValLbl = buildServerStatRow(
        3,
        "Server / Client",
        "#" .. shortJob .. "  •  " .. executorName,
        false
    )

    local function refreshPlayerCount()
        if playersValLbl and playersValLbl.Parent then
            playersValLbl.Text = tostring(#Services.Players:GetPlayers())
                .. " / "
                .. tostring(Services.Players.MaxPlayers)
        end
    end
    table.insert(self._connections, Services.Players.PlayerAdded:Connect(refreshPlayerCount))
    table.insert(self._connections, Services.Players.PlayerRemoving:Connect(refreshPlayerCount))

    task.spawn(function()
        while not self._destroyed and uptimeValLbl and uptimeValLbl.Parent do
            uptimeValLbl.Text = formatClockHms(workspace.DistributedGameTime)
            task.wait(1)
        end
    end)

    if type(Colors.OnThemeChanged) == "function" then
        table.insert(
            self._connections,
            Colors:OnThemeChanged(function()
                if heroCard and heroCard.Parent then
                    heroCard.BackgroundColor3 = Colors.Background
                    heroStroke.Color = Colors.Border
                    heroGameNameLbl.TextColor3 = Colors.TextDark
                    welcomeTitleLbl.TextColor3 = Colors.Text
                    welcomeMetaLbl.TextColor3 = Colors.TextDark
                end
                if gameCard and gameCard.Parent then
                    gameCard.BackgroundColor3 = Colors.Background
                    gameCardStroke.Color = Colors.Border
                    gameThumbFrame.BackgroundColor3 = Colors.Secondary
                    gameThumbStroke.Color = Colors.Border
                    expTitle.TextColor3 = Colors.Text
                    expMeta.TextColor3 = Colors.TextDark
                end
                if serverCard and serverCard.Parent then
                    serverCard.BackgroundColor3 = Colors.Background
                    serverCardStroke.Color = Colors.Border
                    playersValLbl.TextColor3 = Colors.Text
                    uptimeValLbl.TextColor3 = Colors.Text
                    serverInfoValLbl.TextColor3 = Colors.Text
                end
            end)
        )
    end

    -- Lock Dashboard so user scripts cannot mutate or append sections/elements
    local function lockImmutable()
        warn("[AcrylicUI] Dashboard is built-in and immutable.")
        return nil
    end
    for _, methodName in ipairs({
        "CreateSection",
        "CreateRow",
        "CreateColumns",
        "CreateCardRow",
        "ItemRow",
        "SectionHeader",
        "StatusCard",
        "TrackerCard",
        "Button",
        "Toggle",
        "Checkbox",
        "Slider",
        "Dropdown",
        "Keybind",
        "ColorPicker",
        "TextBox",
        "Paragraph",
        "CreateSubTab",
        "CreateConfigSection",
        "CreateSabotageSection",
        "GetContent",
    }) do
        dashTab[methodName] = lockImmutable
    end

    self._dashboardTab = dashTab
    return dashTab
end

function Window:GetDashboardTab()
    return self._dashboardTab
end

function Window:_CreateSettingsPage()
    local ContentSection = require(script.Parent.Parent.Components.ContentSection)
    local Bento = require(script.Parent.Parent.Components.Bento)

    local settingsFrame = Create.Instance("Frame", {
        Name = "BuiltInSettings_Content",
        BackgroundTransparency = 1,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        Visible = false,
        Parent = self._contentContainer,
    })
    Create.ListLayout(settingsFrame, Sizes.Tab.ContentPadding or 10)

    self._settingsGrid = Bento.SectionGrid(settingsFrame, self, { LayoutOrder = 1 })

    local hostProxy = {
        _content = settingsFrame,
        _sectionGrid = self._settingsGrid,
        _window = self,
    }
    local function trackSettingEl(el)
        table.insert(self._settingsElements, el)
        return el
    end

    -- 1. Interface & Window Keybind + Unload
    local uiSection = trackSettingEl(ContentSection.new(hostProxy, {
        Title = "UI Settings",
        Icon = WindowIcons.Settings or "rbxassetid://11293977610",
        Column = 1,
    }))

    uiSection:Keybind({
        Name = "Toggle UI Keybind",
        Description = "Show or hide the window",
        Default = self._toggleKey,
        RegisterGlobal = false,
        OnKeyChanged = function(newKey)
            self:SetToggleKey(newKey)
            self:Notify({
                Title = "Keybind Updated",
                Description = "Window toggle key set to " .. newKey.Name,
                Duration = 2,
            })
        end,
    })

    self._dynamicIslandToggle = uiSection:Toggle({
        Name = "Dynamic Island",
        Description = "Show or hide the Dynamic Island HUD",
        Default = if self._dynamicIsland
            then self._dynamicIsland:GetVisible()
            elseif self._dynamicIslandVisible ~= nil then self._dynamicIslandVisible
            else true,
        Callback = function(enabled)
            self._dynamicIslandVisible = enabled == true
            if self._dynamicIsland and type(self._dynamicIsland.SetVisible) == "function" then
                self._dynamicIsland:SetVisible(enabled == true)
            end
        end,
    })

    uiSection:Button({
        Name = "Unload UI",
        Description = "Destroy and close everything",
        Variant = "Primary",
        Icon = WindowIcons.Close or "rbxassetid://119943770201674",
        Callback = function()
            self:Destroy()
        end,
    })

    -- 2. Theme Area
    local themeSection = trackSettingEl(ContentSection.new(hostProxy, {
        Title = "Theme & Accent",
        Icon = ComponentIcons.Config or "rbxassetid://10723356507",
        Column = 2,
    }))

    local PRESETS = {
        Monochrome = Color3.fromRGB(255, 255, 255),
        Crimson = Color3.fromRGB(239, 68, 68),
        ["Ocean Blue"] = Color3.fromRGB(59, 130, 246),
        Emerald = Color3.fromRGB(34, 197, 94),
        Violet = Color3.fromRGB(168, 85, 247),
        Amber = Color3.fromRGB(245, 158, 11),
    }

    local accentPicker
    local themePresetDropdown

    themePresetDropdown = themeSection:Dropdown({
        Name = "Theme Preset",
        Options = { "Monochrome", "Crimson", "Ocean Blue", "Emerald", "Violet", "Amber" },
        Default = "Monochrome",
        Callback = function(selected)
            if type(selected) ~= "string" then
                return
            end
            if selected == "Monochrome" then
                Colors:ResetTheme()
            elseif PRESETS[selected] then
                Colors:SetTheme({ Accent = PRESETS[selected] })
            end
            if accentPicker and PRESETS[selected] then
                accentPicker:SetColor(PRESETS[selected], true)
            end
        end,
    })

    accentPicker = themeSection:ColorPicker({
        Name = "Accent Color",
        Default = Colors.Accent or Color3.fromRGB(255, 255, 255),
        Callback = function(color)
            Colors:SetTheme({ Accent = color })
        end,
    })

    themeSection:Button({
        Name = "Reset Theme to Default",
        Icon = ComponentIcons.Refresh or "rbxassetid://10723356507",
        Callback = function()
            Colors:ResetTheme()
            themePresetDropdown:SetValue("Monochrome", true)
            accentPicker:SetColor(Color3.fromRGB(255, 255, 255), true)
            self:Notify({
                Title = "Theme Reset",
                Description = "Restored factory monochrome palette.",
                Duration = 2,
            })
        end,
    })

    -- 3. Immutable Full Configuration Manager
    local configSection = trackSettingEl(ContentSection.new(hostProxy, {
        Title = "Configuration",
        Icon = ComponentIcons.Config or "rbxassetid://10723356507",
        Column = 2,
    }))
    local function getConfigOptions()
        local configs = self:GetConfigs()
        if #configs == 0 then
            return { CONFIG_DEFAULT_NAME }
        end
        return configs
    end

    local configNameBox = configSection:TextBox({
        Name = ConfigUIDefaults.ConfigName or "Config Name",
        Default = self._currentConfig,
        Placeholder = ConfigUIDefaults.ConfigPlaceholder or "Enter config name...",
        Callback = function(text)
            self._currentConfig = text
        end,
    })

    local configDropdown = configSection:Dropdown({
        Name = ConfigUIDefaults.SelectConfig or "Select Config",
        Options = getConfigOptions(),
        Default = self._currentConfig,
        Callback = function(selected)
            if type(selected) == "string" then
                configNameBox:SetText(selected)
                self._currentConfig = selected
            end
        end,
    })

    configSection:Button({
        Name = ConfigUIDefaults.SaveConfig or "Save Config",
        Callback = function()
            local configName = configNameBox:GetText()
            if configName ~= "" and self:SaveConfig(configName) then
                configDropdown:Refresh(getConfigOptions())
            end
        end,
    })
    configSection:Button({
        Name = ConfigUIDefaults.LoadConfig or "Load Config",
        Callback = function()
            local configName = configNameBox:GetText()
            if configName ~= "" then
                self:LoadConfig(configName)
            end
        end,
    })
    configSection:Button({
        Name = ConfigUIDefaults.DeleteConfig or "Delete Config",
        Callback = function()
            local configName = configNameBox:GetText()
            if configName ~= "" and self:DeleteConfig(configName) then
                configDropdown:Refresh(getConfigOptions())
            end
        end,
    })
    configSection:Button({
        Name = ConfigUIDefaults.RefreshConfigs or "Refresh Configs",
        Callback = function()
            configDropdown:Refresh(getConfigOptions())
            self:Notify({
                Title = MessageDefaults.ConfigsRefreshedTitle or "Configs Refreshed",
                Description = MessageDefaults.ConfigsRefreshedDescription or "Config list updated",
                Duration = NotificationDefaults.SuccessDuration or 2,
                Icon = NotificationIcons.Config
                    or ComponentIcons.Config
                    or "rbxassetid://10723356507",
            })
        end,
    })

    configSection:Toggle({
        Name = ConfigUIDefaults.AutoSave or "Auto Save",
        Default = false,
        Callback = function(enabled)
            self:SetAutoSave(enabled)
        end,
    })
    local autoLoadToggle
    autoLoadToggle = configSection:Toggle({
        Name = ConfigUIDefaults.AutoLoad or "Auto Load",
        Default = self:GetAutoLoad(),
        Callback = function(enabled)
            if not self:SetAutoLoad(enabled) then
                autoLoadToggle:SetValue(not enabled, true)
            end
        end,
    })

    self._settingsPage = settingsFrame
    return settingsFrame
end

function Window:OpenSettings()
    if self._destroyed or not self._settingsPage then
        return
    end

    if self._currentTab then
        self._previousTabBeforeSettings = self._currentTab
        self._currentTab:Deselect()
        self._currentTab = nil
    end

    if self._contentContainer then
        self._contentContainer.CanvasPosition = Vector2.zero
    end

    self._settingsOpen = true
    self._settingsPage.Visible = true
    self:_SyncSettingsButtonVisual()

    if self._searchBox and self._searchBox.Text ~= "" then
        self:_ApplySearchFilter(self._searchBox.Text)
    end
end

function Window:CloseSettings()
    if not self._settingsOpen then
        return
    end

    self._settingsOpen = false
    if self._settingsPage then
        self._settingsPage.Visible = false
    end
    self:_SyncSettingsButtonVisual()

    local restoreTab = self._previousTabBeforeSettings or self._dashboardTab
    if restoreTab then
        self:SelectTab(restoreTab)
    end
end

function Window:ToggleSettings()
    if self._settingsOpen then
        self:CloseSettings()
    else
        self:OpenSettings()
    end
end

function Window:CreateSection(name: string)
    local Section = require(script.Parent.Parent.Components.Section)
    local section = Section.new(self, name)
    table.insert(self._sections, section)
    return section
end

function Window:_CreateSabotageTab()
    local sabotageSection = self:CreateSection("Sabotage")
    local sabotageTab = sabotageSection:CreateTab("Sabotage", nil)
    sabotageTab:CreateSabotageSection()
    self._sabotageTab = sabotageTab
    return sabotageTab
end

--[[
    Selects a tab

    @param tab Tab - The tab to select
]]
function Window:_ApplySearchFilter(query: string)
    if not self._settingsOpen and (not self._currentTab or not self._currentTab._elements) then
        return
    end

    local needle = string.lower((query or ""):gsub("^%s+", ""):gsub("%s+$", ""))
    local function collectText(instance: Instance): string
        local parts = {}
        for _, desc in ipairs(instance:GetDescendants()) do
            if desc:IsA("TextLabel") then
                local clean = desc.Text:gsub("<[^>]+>", "")
                table.insert(parts, string.lower(clean))
            end
        end
        return table.concat(parts, "\n")
    end

    local function filterElement(element): boolean
        if not element or not element._frame then
            return true
        end

        if element._elements then
            local anyChildVisible = false
            for _, child in ipairs(element._elements) do
                if filterElement(child) then
                    anyChildVisible = true
                end
            end
            local sectionMatched = needle == ""
                or anyChildVisible
                or (
                    element._title ~= nil
                    and string.find(string.lower(element._title), needle, 1, true) ~= nil
                )
            element._frame.Visible = sectionMatched
            return sectionMatched
        end

        local matched = needle == ""
            or string.find(collectText(element._frame), needle, 1, true) ~= nil
        element._frame.Visible = matched
        return matched
    end

    local function filterElements(elements)
        for _, element in ipairs(elements) do
            if element and element._currentSubTab and element._subTabs then
                filterElements(element._currentSubTab._elements)
            else
                filterElement(element)
            end
        end
    end

    if self._settingsOpen then
        filterElements(self._settingsElements)
        if self._settingsGrid and type(self._settingsGrid.Reflow) == "function" then
            self._settingsGrid:Reflow()
        end
    elseif self._currentTab._currentSubTab then
        filterElements(self._currentTab._currentSubTab._elements)
        if
            self._currentTab._currentSubTab._sectionGrid
            and type(self._currentTab._currentSubTab._sectionGrid.Reflow) == "function"
        then
            self._currentTab._currentSubTab._sectionGrid:Reflow()
        end
    else
        filterElements(self._currentTab._elements)
        if
            self._currentTab._sectionGrid
            and type(self._currentTab._sectionGrid.Reflow) == "function"
        then
            self._currentTab._sectionGrid:Reflow()
        end
    end
end

function Window:SelectTab(tab)
    if self._settingsOpen then
        self._settingsOpen = false
        if self._settingsPage then
            self._settingsPage.Visible = false
        end
        self:_SyncSettingsButtonVisual()
    end

    if self._currentTab then
        self._currentTab:Deselect()
    end

    if self._contentContainer then
        self._contentContainer.CanvasPosition = Vector2.zero
    end

    self._currentTab = tab
    tab:Select()

    if self._searchBox and self._searchBox.Text ~= "" then
        self:_ApplySearchFilter(self._searchBox.Text)
    end
end

--[[
    Registers a keybind

    @param id string - Unique identifier
    @param key Enum.KeyCode - The key
    @param callback function - Callback function
]]
function Window:RegisterKeybind(id: string, key: Enum.KeyCode, callback: () -> ())
    self._keybinds[id] = {
        key = key,
        callback = callback,
    }
end

function Window:UnregisterKeybind(id: string)
    self._keybinds[id] = nil
end

--[[
    Updates a registered keybind

    @param id string - Keybind identifier
    @param key Enum.KeyCode - New key
]]
function Window:UpdateKeybind(id: string, key: Enum.KeyCode)
    if self._keybinds[id] then
        self._keybinds[id].key = key
    end
end

function Window:RegisterConfigElement(
    flag: string,
    elementType: string,
    getValue: () -> any,
    setValue: (any) -> ()
)
    local sanitizedFlag = SanitizeConfigName(flag)
    self._configElements[sanitizedFlag] = {
        type = elementType,
        getValue = getValue,
        setValue = setValue,
    }

    if self._pendingConfigData and self._pendingConfigData[sanitizedFlag] ~= nil then
        local success, err = pcall(function()
            setValue(DeserializeValue(self._pendingConfigData[sanitizedFlag]))
        end)
        if not success then
            warn(
                string.format(
                    "[AcrylicUI] Failed to apply pending config '%s': %s",
                    sanitizedFlag,
                    tostring(err)
                )
            )
        end
        self._pendingConfigData[sanitizedFlag] = nil
    end
end

function Window:UnregisterConfigElement(flag: string)
    self._configElements[SanitizeConfigName(flag)] = nil
end

function Window:SaveConfig(configName: string?): boolean
    if not writeFile then
        self:Notify({
            Title = MessageDefaults.ErrorTitle or "Error",
            Description = MessageDefaults.ConfigSystemUnsupported or "Config system not supported",
            Duration = NotificationDefaults.Duration or 3,
        })
        return false
    end

    local sanitizedName = SanitizeConfigName(configName or self._currentConfig)

    if sanitizedName == AUTOLOAD_CONFIG_NAME then
        self:Notify({
            Title = MessageDefaults.ErrorTitle or "Error",
            Description = MessageDefaults.ConfigReservedName or "Name reserved for internal use",
            Duration = NotificationDefaults.Duration or 3,
        })
        return false
    end

    EnsureConfigFolder(self._configFolder)

    local configData = {}
    for flag, element in pairs(self._configElements) do
        configData[flag] = SerializeValue(element.getValue())
    end

    local success = pcall(function()
        local jsonData = Services.HttpService:JSONEncode(configData)
        local encryptedData = ConfigEncryption.Encrypt(jsonData)
        writeFile(GetConfigPath(self._configFolder, sanitizedName), encryptedData)
    end)

    if success then
        self._currentConfig = sanitizedName
        if self._autoLoad then
            self._autoLoadConfigName = sanitizedName
            self:_SaveAutoLoadState()
        end
        self:Notify({
            Title = MessageDefaults.ConfigSavedTitle or "Config Saved",
            Description = (MessageDefaults.ConfigSavedDescriptionPrefix or "Saved as: ")
                .. sanitizedName,
            Duration = NotificationDefaults.SuccessDuration or 2,
            Icon = NotificationIcons.Config or "rbxassetid://10723356507",
        })
        return true
    end

    self:Notify({
        Title = MessageDefaults.ErrorTitle or "Error",
        Description = MessageDefaults.ConfigSaveFailed or "Failed to save config",
        Duration = NotificationDefaults.Duration or 3,
    })
    return false
end

function Window:LoadConfig(configName: string?): boolean
    if not readFile or not isFile then
        self:Notify({
            Title = MessageDefaults.ErrorTitle or "Error",
            Description = MessageDefaults.ConfigSystemUnsupported or "Config system not supported",
            Duration = NotificationDefaults.Duration or 3,
        })
        return false
    end

    local sanitizedName = SanitizeConfigName(configName or self._currentConfig)

    if sanitizedName == AUTOLOAD_CONFIG_NAME then
        self:Notify({
            Title = MessageDefaults.ErrorTitle or "Error",
            Description = MessageDefaults.ConfigReservedName or "Name reserved for internal use",
            Duration = NotificationDefaults.Duration or 3,
        })
        return false
    end

    local path = GetConfigPath(self._configFolder, sanitizedName)

    if not isFile(path) then
        self:Notify({
            Title = MessageDefaults.ErrorTitle or "Error",
            Description = (MessageDefaults.ConfigNotFoundPrefix or "Config not found: ")
                .. sanitizedName,
            Duration = NotificationDefaults.Duration or 3,
        })
        return false
    end

    local rawData = readFile(path)
    local isEncrypted = ConfigEncryption.IsEncrypted(rawData)
    local success, data

    if isEncrypted then
        success, data = pcall(function()
            local decrypted = ConfigEncryption.Decrypt(rawData)
            return Services.HttpService:JSONDecode(decrypted)
        end)
    else
        -- Plain JSON (legacy) - re-save as encrypted after a successful decode.
        success, data = pcall(function()
            return Services.HttpService:JSONDecode(rawData)
        end)
        if success and data then
            pcall(function()
                writeFile(
                    GetConfigPath(self._configFolder, sanitizedName),
                    ConfigEncryption.Encrypt(rawData)
                )
            end)
        end
    end

    if not success or type(data) ~= "table" then
        self:Notify({
            Title = MessageDefaults.ErrorTitle or "Error",
            Description = MessageDefaults.ConfigLoadFailed or "Failed to load config",
            Duration = NotificationDefaults.Duration or 3,
        })
        return false
    end

    for flag, value in pairs(data) do
        local element = self._configElements[flag]
        if element then
            local ok, err = pcall(function()
                element.setValue(DeserializeValue(value))
            end)
            if not ok then
                warn(
                    string.format(
                        "[AcrylicUI] Failed to apply config '%s' for element '%s': %s",
                        flag,
                        tostring(element.type or "?"),
                        tostring(err)
                    )
                )
            end
        else
            if not self._pendingConfigData then
                self._pendingConfigData = {}
            end
            self._pendingConfigData[flag] = value
        end
    end

    self._currentConfig = sanitizedName
    if self._autoLoad then
        self._autoLoadConfigName = sanitizedName
        self:_SaveAutoLoadState()
    end
    self:Notify({
        Title = MessageDefaults.ConfigLoadedTitle or "Config Loaded",
        Description = (MessageDefaults.ConfigLoadedDescriptionPrefix or "Loaded: ")
            .. sanitizedName,
        Duration = NotificationDefaults.SuccessDuration or 2,
        Icon = NotificationIcons.Config or "rbxassetid://10723356507",
    })
    return true
end

function Window:DeleteConfig(configName: string?): boolean
    if not deleteFile or not isFile then
        return false
    end

    local sanitizedName = SanitizeConfigName(configName or self._currentConfig)

    if sanitizedName == AUTOLOAD_CONFIG_NAME then
        return false
    end

    local path = GetConfigPath(self._configFolder, sanitizedName)

    if not isFile(path) then
        return false
    end

    deleteFile(path)
    self:Notify({
        Title = MessageDefaults.ConfigDeletedTitle or "Config Deleted",
        Description = (MessageDefaults.ConfigDeletedDescriptionPrefix or "Deleted: ")
            .. sanitizedName,
        Duration = NotificationDefaults.SuccessDuration or 2,
    })
    return true
end

function Window:GetConfigs(): { string }
    local configs = {}
    if not listFiles or not isFolder then
        return configs
    end

    EnsureConfigFolder(self._configFolder)

    local folder = GetConfigFolder(self._configFolder)
    if not isFolder(folder) then
        return configs
    end

    for _, file in ipairs(listFiles(folder)) do
        local fileName = file:match("[^/\\]+$") or file
        local configName = fileName:match("(.+)" .. CONFIG_EXTENSION_PATTERN .. "$")
        if configName and configName ~= AUTOLOAD_CONFIG_NAME then
            table.insert(configs, configName)
        end
    end

    table.sort(configs)
    return configs
end

function Window:SetAutoSave(enabled: boolean)
    self._autoSave = enabled

    if not enabled or self._autoSaveThreadRunning then
        return
    end

    self._autoSaveThreadRunning = true
    task.spawn(function()
        while
            self._autoSave
            and not self._destroyed
            and self._screenGui
            and self._screenGui.Parent
        do
            task.wait(WindowDefaults.AutoSaveInterval or 30)
            if self._autoSave and not self._destroyed then
                self:SaveConfig(self._currentConfig)
            end
        end
        self._autoSaveThreadRunning = false
    end)
end

--[[
    Enables or disables auto-load (persists config across sessions)

    @param enabled boolean - Whether to auto-load on startup
]]
function Window:SetAutoLoad(enabled: boolean): boolean
    if enabled then
        local sanitizedName = SanitizeConfigName(self._currentConfig)
        if sanitizedName == AUTOLOAD_CONFIG_NAME then
            sanitizedName = CONFIG_DEFAULT_NAME
        end

        local path = GetConfigPath(self._configFolder, sanitizedName)
        if readFile and isFile and not isFile(path) then
            self:Notify({
                Title = MessageDefaults.ErrorTitle or "Error",
                Description = MessageDefaults.ConfigAutoLoadNeedsConfig
                    or "Save or load a config before enabling Auto Load",
                Duration = NotificationDefaults.Duration or 3,
            })
            return false
        end

        self._autoLoadConfigName = sanitizedName
    end

    self._autoLoad = enabled
    self:_SaveAutoLoadState()
    return true
end

--[[
    Returns whether auto-load is enabled

    @return boolean - Current auto-load state
]]
function Window:GetAutoLoad(): boolean
    return self._autoLoad
end

--[[
    Applies auto-load: loads the last saved config if auto-load is enabled
]]
function Window:ApplyAutoLoad()
    if not self._autoLoad or not readFile or not isFile then
        return
    end

    local path = GetConfigPath(self._configFolder, self._autoLoadConfigName)
    if isFile(path) then
        self:LoadConfig(self._autoLoadConfigName)
    end
end

--[[
    Saves the current auto-load state to a file
]]
function Window:_SaveAutoLoadState()
    if not writeFile then
        return
    end

    EnsureConfigFolder(self._configFolder)
    local path = GetAutoLoadPath(self._configFolder)

    local data = {
        enabled = self._autoLoad,
        lastConfig = self._autoLoadConfigName,
    }

    pcall(function()
        writeFile(path, Services.HttpService:JSONEncode(data))
    end)
end

--[[
    Loads the auto-load state from file
]]
function Window:_LoadAutoLoadState()
    if not readFile or not isFile then
        return
    end

    local path = GetAutoLoadPath(self._configFolder)
    if not isFile(path) then
        return
    end

    local success, data = pcall(function()
        return Services.HttpService:JSONDecode(readFile(path))
    end)

    if success and type(data) == "table" then
        self._autoLoad = if data.enabled == true then true else false
        self._autoLoadConfigName = tostring(data.lastConfig or CONFIG_DEFAULT_NAME)
    end
end

--[[
    Gets the content container for tabs

    @return ScrollingFrame
]]
function Window:GetContentContainer(): ScrollingFrame
    return self._contentContainer
end

--[[
    Gets the sections container

    @return ScrollingFrame
]]
function Window:GetSectionsContainer(): ScrollingFrame
    return self._sectionsContainer
end

function Window:GetPopupLayer(): Frame
    return self._popupLayer
end

function Window:GetMinimizedSignal(): RBXScriptSignal
    return self._minimizedChangedEvent.Event
end

--[[
    Destroys the window and cleans up resources
]]
function Window:Destroy()
    if self._destroyed then
        return
    end

    self._destroyed = true
    self._autoSave = false
    self:_ApplyMouseUnlockState(false)
    if self._spotlightBlur then
        pcall(function()
            self._spotlightBlur:Destroy()
        end)
        self._spotlightBlur = nil
    end

    for _, section in ipairs(self._sections) do
        if section.Destroy then
            pcall(function()
                section:Destroy()
            end)
        end
    end
    table.clear(self._sections)

    for _, el in ipairs(self._settingsElements) do
        if el and el.Destroy then
            pcall(function()
                el:Destroy()
            end)
        end
    end
    table.clear(self._settingsElements)

    if self._settingsGrid and self._settingsGrid.Destroy then
        pcall(function()
            self._settingsGrid:Destroy()
        end)
        self._settingsGrid = nil
    end

    for _, connection in ipairs(self._connections) do
        if typeof(connection) == "RBXScriptConnection" then
            connection:Disconnect()
        end
    end
    table.clear(self._connections)

    if self._cameraViewportConn then
        self._cameraViewportConn:Disconnect()
        self._cameraViewportConn = nil
    end

    if self._dragConnection then
        self._dragConnection.Disconnect()
    end

    if self._screenGui then
        SmartAlign.Cleanup(self._screenGui)
        Tooltip.Cleanup(self._screenGui)
    end

    if self._acrylicBlur then
        self._acrylicBlur:Destroy()
    end

    if self._themeConnection and type(self._themeConnection.Disconnect) == "function" then
        self._themeConnection:Disconnect()
        self._themeConnection = nil
    end

    if self._dynamicIsland then
        self._dynamicIsland:Destroy()
        self._dynamicIsland = nil
    end

    if self._trackerCard then
        self._trackerCard:Destroy()
        self._trackerCard = nil
    end

    if self._minimizedChangedEvent then
        self._minimizedChangedEvent:Destroy()
        self._minimizedChangedEvent = nil
    end

    if self._screenGui then
        Notification.DestroyContainer(self._screenGui)
    end

    if self._usesSharedScreenGui then
        Window._sharedScreenGuiCount = math.max(0, Window._sharedScreenGuiCount - 1)
        if Window._sharedScreenGuiCount == 0 then
            if Window._sharedScreenGui then
                Window._sharedScreenGui:Destroy()
            end
            Window._sharedScreenGui = nil
            Window._sharedScreenGuiParent = nil
        end
    else
        if self._screenGui then
            self._screenGui:Destroy()
        end
    end

    table.clear(self._keybinds)
    table.clear(self._configElements)
end

return Window
