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
    Parent: Instance?,
}

local WindowDefaults = Defaults.Window or {}
local ConfigDefaults = Defaults.Config or {}
local NotificationDefaults = Defaults.Notification or {}
local MessageDefaults = Defaults.Messages or {}
local CommonDefaults = Defaults.Components and Defaults.Components.Common or {}
local WindowIcons = Icons.Window or {}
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
    self._logo = config.Logo or "rbxassetid://94586681223401"
    self._clampToViewport = clampToViewport
    self._size = resolvedSize
    self._minSize = minSize
    self._maxSize = maxSize
    self._toggleKey = config.ToggleKey or WindowDefaults.ToggleKey or Enum.KeyCode.RightControl
    self._parent = config.Parent
    self._configFolder = SanitizeConfigName(config.ConfigFolder or self._title)
    self._visible = true
    self._minimized = false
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
    self:_SetupKeybinds()

    if Device.IsMobile() then
        self:_SetupMobileToggle()
    end

    self:_UpdateViewportLayout(true)
    self:_SetupViewportWatcher()

    if self._autoLoad then
        self:ApplyAutoLoad()
    end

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

    -- Top-left library logo icon + library title block
    local resolvedSubtitle = self._subtitle or "acrylic.library"

    local logoHolder = Create.Instance("Frame", {
        Name = "HeaderLogoFrame",
        BackgroundColor3 = Colors.Secondary,
        BackgroundTransparency = 0.05,
        BorderSizePixel = 0,
        Position = UDim2.new(0, 14, 0, 11),
        Size = UDim2.new(0, 34, 0, 34),
        ZIndex = (WindowLayers.TopBarControls or 6) + 1,
        Parent = self._container,
    })
    Create.Corner(logoHolder, Sizes.Corner.Large or 10)
    Create.Stroke(logoHolder, Colors.Border, 0.12, 1, {
        BorderStrokePosition = Enum.BorderStrokePosition.Inner,
        LineJoinMode = Enum.LineJoinMode.Round,
    })

    self._logoIcon = Create.Instance("ImageLabel", {
        Name = "HeaderLogo",
        BackgroundTransparency = 1,
        Image = "",
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.new(0.5, 0, 0.5, 0),
        Size = UDim2.new(1, -10, 1, -10),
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
        Position = UDim2.new(0, 56, 0, 11),
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
        TextSize = 14,
        Size = UDim2.new(0, 112, 0, 18),
        ZIndex = (WindowLayers.TopBarControls or 6) + 1,
        Parent = self._container,
    })

    self._titleLabel = Create.Instance("TextLabel", {
        Name = "SubtitleLabel",
        FontFace = Fonts.Light,
        TextColor3 = Colors.TextDark,
        Text = resolvedSubtitle,
        BackgroundTransparency = 1,
        Position = UDim2.new(0, 56, 0, 29),
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
        TextSize = 11,
        Size = UDim2.new(0, 112, 0, 15),
        ZIndex = (WindowLayers.TopBarControls or 6) + 1,
        Parent = self._container,
    })

    -- Topbar pill search bar
    local searchFrame = Create.Instance("Frame", {
        Name = "HeaderSearchFrame",
        Active = true,
        BackgroundColor3 = Colors.Canvas or Colors.Secondary,
        BackgroundTransparency = 0.06,
        BorderSizePixel = 0,
        Position = UDim2.new(0, 174, 0, 13),
        Size = UDim2.new(0, 250, 0, 30),
        ZIndex = (WindowLayers.TopBarControls or 6) + 1,
        Parent = self._container,
    })
    Create.Corner(searchFrame, Sizes.Corner.Full)
    local searchStroke = Create.Stroke(searchFrame, Colors.Border, 0.2, 1)
    Create.Shadow(searchFrame, {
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
        ZIndex = (WindowLayers.TopBarControls or 6) + 2,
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
        ZIndex = (WindowLayers.TopBarControls or 6) + 2,
        Parent = searchFrame,
    })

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
            Tween.Create(searchIcon, { ImageColor3 = Colors.TextDark }, "Fast")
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

    -- Settings icon button (matches top-right gear icon in reference)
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

    local settingsClick = Create.Instance("TextButton", {
        Name = "ClickArea",
        Text = CommonDefaults.EmptyText or "",
        BackgroundTransparency = 1,
        Size = UDim2.new(1, 0, 1, 0),
        ZIndex = (WindowLayers.TopBarControls or 6) + 2,
        Parent = settingsControlFrame,
    })

    settingsClick.MouseButton1Click:Connect(function()
        if type(self._onSettings) == "function" then
            self._onSettings()
        elseif type(self._onHelp) == "function" then
            self._onHelp()
        else
            self:Notify({
                Title = "Settings",
                Description = "Press " .. self._toggleKey.Name .. " to toggle the window.",
                Duration = 2,
            })
        end
    end)

    settingsClick.MouseEnter:Connect(function()
        Tween.Create(settingsBtn, { ImageColor3 = Colors.Text }, "Fast")
        Tween.Create(settingsControlFrame, { BackgroundTransparency = 0.55 }, "Fast")
    end)

    settingsClick.MouseLeave:Connect(function()
        Tween.Create(settingsBtn, { ImageColor3 = Colors.TextDark }, "Fast")
        Tween.Create(settingsControlFrame, { BackgroundTransparency = 1 }, "Fast")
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
    Create.Padding(self._contentContainer, 10, 12, 18, 18)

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
        self._logo = assetId or "rbxassetid://94586681223401"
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

    self._dynamicIsland = DynamicIsland.new(resolvedConfig)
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
    if not self._currentTab or not self._currentTab._elements then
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

    if self._currentTab._currentSubTab then
        filterElements(self._currentTab._currentSubTab._elements)
    else
        filterElements(self._currentTab._elements)
    end
end

function Window:SelectTab(tab)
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

    for _, section in ipairs(self._sections) do
        if section.Destroy then
            pcall(function()
                section:Destroy()
            end)
        end
    end
    table.clear(self._sections)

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
