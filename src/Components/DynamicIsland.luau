--[[
    AcrylicUI - Dynamic Island Component

    Adaptive monochrome HUD supporting:
      - Smooth dragging anywhere on screen + magnetic Top/Bottom window docking
      - Phase 01 — Compact single top bar (icon, title, live FPS/Ping/Playtime/Executor chips, status dot, time)
      - Phase 02 — Seamless downward vertical expansion with 1px hairline divider & slide/fade transitions
      - Phase 03 — Status/info-only expanded drawer with live resettable countdown badge
      - Full runtime mutability for every telemetry field, visibility toggle, duration, and theme token
]]

local Create = require(script.Parent.Parent.Utils.Create)
local Services = require(script.Parent.Parent.Utils.Services)
local Tween = require(script.Parent.Parent.Utils.Tween)
local RandomString = require(script.Parent.Parent.Utils.RandomString)
local SmartAlign = require(script.Parent.Parent.Utils.SmartAlign)
local Colors = require(script.Parent.Parent.Constants.Colors)
local Sizes = require(script.Parent.Parent.Constants.Sizes)
local Fonts = require(script.Parent.Parent.Constants.Fonts)
local Defaults = require(script.Parent.Parent.Constants.Defaults)
local Checkbox = require(script.Parent.Checkbox)
local Icons = require(script.Parent.Parent.Constants.Icons)
local Layers = require(script.Parent.Parent.Constants.Layers)

local DynamicIsland = {}
DynamicIsland.__index = DynamicIsland

local IslandSizes = Sizes.DynamicIsland or {}
local IslandDefaults = Defaults.DynamicIsland or {}
local IslandLayers = Layers.DynamicIsland or {}
local WindowIcons = Icons.Window or {}
local WindowChromeSizes = Sizes.WindowChrome or {}

export type StatusState = "Idle" | "Active" | "Working" | "Success" | "Warning"
export type DockEdge = "Top"

export type DynamicIslandConfig = {
    Title: string?,
    Icon: (string | number)?,
    Executor: string?,
    CustomChip: string?,
    Fps: (number | string)?,
    Ping: (number | string)?,
    Playtime: (number | string)?,
    PlaytimeOffset: number?,
    Duration: number?,
    AnimationDuration: number?,
    Width: number?,
    CompactHeight: number?,
    CornerRadius: number?,
    Position: UDim2?,
    ShowTime: boolean?,
    TimeFormat: string?,
    TimeText: string?,
    ShowFps: boolean?,
    ShowPing: boolean?,
    ShowPlaytime: boolean?,
    ShowExecutor: boolean?,
    AutoTelemetry: boolean?,
    Draggable: boolean?,
    MagneticDocking: boolean?,
    MagneticGap: number?,
    DockEdge: DockEdge?,
    IndicatorState: (StatusState | Color3)?,
    Sticky: boolean?,
    Visible: boolean?,
    Parent: Instance?,
    Window: any?,
}

export type StatusConfig = {
    Title: string?,
    Details: string?,
    Description: string?,
    Desc: string?,
    Message: string?,
    Counters: { string }?,
    Metrics: { string }?,
    Zone: string?,
    Multiplier: string?,
    Rate: string?,
    Items: (string | number)?,
    Npc: string?,
    Duration: number?,
    Sticky: boolean?,
    State: (StatusState | Color3)?,
    IndicatorColor: Color3?,
}

local function safeGetGlobalFn(name: string): ((...any) -> ...any)?
    local sources = {}

    local ok, genv = pcall(function()
        local genvFn = rawget(_G, "getgenv")
        if type(genvFn) == "function" then
            return genvFn()
        end
        return nil
    end)
    if ok and type(genv) == "table" then
        table.insert(sources, genv)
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

local function detectExecutorName(): string
    local identify = safeGetGlobalFn("identifyexecutor") or safeGetGlobalFn("getexecutorname")
    if type(identify) == "function" then
        local ok, result = pcall(identify)
        if ok and type(result) == "string" and result ~= "" then
            return result
        end
    end

    if Services.RunService:IsStudio() then
        return IslandDefaults.StudioExecutor or "Studio"
    end

    return IslandDefaults.UnknownExecutor or "Roblox"
end

local function readLocalTime(formatPattern: string?): string
    if formatPattern == nil then
        local ok, formatted = pcall(function()
            return DateTime.now():FormatLocalTime("HH:mm", "en-us")
        end)
        if ok and type(formatted) == "string" and formatted ~= "" then
            return formatted
        end
    end

    local okOs, osFormatted = pcall(os.date, formatPattern or "%H:%M")
    if okOs and type(osFormatted) == "string" and osFormatted ~= "" then
        return osFormatted
    end

    return "00:00"
end

local function readPingMs(): number
    local okStats, pingValue = pcall(function()
        local stats = game:GetService("Stats")
        local network = stats and stats:FindFirstChild("Network")
        local serverStats = network and network:FindFirstChild("ServerStatsItem")
        local dataPing = serverStats and serverStats:FindFirstChild("Data Ping")
        if dataPing then
            return (dataPing :: any):GetValue()
        end
        return nil
    end)
    if okStats and type(pingValue) == "number" then
        return math.max(0, math.round(pingValue))
    end

    local okPlayer, playerPing = pcall(function()
        local lp = Services.Players.LocalPlayer
        return if lp then lp:GetNetworkPing() * 1000 else 0
    end)
    if okPlayer and type(playerPing) == "number" then
        return math.max(0, math.round(playerPing))
    end

    return 0
end

local function formatPlaytime(totalSeconds: number): string
    local clamped = math.max(0, math.floor(totalSeconds))
    local hours = math.floor(clamped / 3600)
    local minutes = math.floor((clamped % 3600) / 60)
    local seconds = clamped % 60

    if hours > 0 then
        return string.format("%dh %02dm", hours, minutes)
    end

    return string.format("%dm %02ds", minutes, seconds)
end

local function formatPlaytimeChip(totalSeconds: number): string
    return "Play: " .. formatPlaytime(totalSeconds)
end

local function normalizeDockEdge(edge: any): DockEdge?
    if type(edge) ~= "string" then
        return nil
    end
    if string.lower(edge) == "top" then
        return "Top"
    end
    return nil
end

local function formatMetricsText(status: StatusConfig): string
    local direct = status.Details or status.Description or status.Desc or status.Message
    if type(direct) == "string" and direct ~= "" then
        return direct
    end

    local parts: { string } = {}
    local list = status.Counters or status.Metrics
    if type(list) == "table" then
        for _, entry in ipairs(list) do
            if entry ~= nil and tostring(entry) ~= "" then
                table.insert(parts, tostring(entry))
            end
        end
    end

    if status.Zone and status.Zone ~= "" then
        table.insert(parts, tostring(status.Zone))
    end
    if status.Multiplier and status.Multiplier ~= "" then
        table.insert(parts, tostring(status.Multiplier))
    end
    if status.Rate and status.Rate ~= "" then
        table.insert(parts, tostring(status.Rate))
    end
    if status.Items ~= nil then
        table.insert(parts, "Items: " .. tostring(status.Items))
    end
    if status.Npc and status.Npc ~= "" then
        table.insert(parts, "NPC: " .. tostring(status.Npc))
    end

    if #parts > 0 then
        return table.concat(parts, "  •  ")
    end

    return IslandDefaults.DefaultCounters or "Active  •  Ready"
end

function DynamicIsland.new(config: DynamicIslandConfig?)
    local self = setmetatable({}, DynamicIsland)
    config = config or {}

    self._destroyed = false
    self._window = config.Window
    self._title = config.Title
        or (if self._window and self._window._title then self._window._title else nil)
        or IslandDefaults.Title
        or "Acrylic UI"
    self._icon = config.Icon
        or (if self._window and self._window._logo then self._window._logo else nil)
        or WindowIcons.Logo
        or "rbxassetid://94586681223401"
    self._executorName = config.CustomChip or config.Executor or detectExecutorName()
    self._baseWidth = config.Width or IslandSizes.Width or 516
    self._compactHeight = config.CompactHeight or IslandSizes.CompactHeight or 46
    self._cornerRadius = config.CornerRadius
        or IslandSizes.CornerRadius
        or Sizes.Corner.Window
        or 14
    self._defaultDuration = math.max(0.5, config.Duration or IslandDefaults.StatusDuration or 4)
    self._animationDuration =
        math.max(0.05, config.AnimationDuration or IslandDefaults.AnimationDuration or 0.30)

    self._showTime = if config.ShowTime ~= nil then config.ShowTime else true
    self._timeFormat = config.TimeFormat
    self._timeOverride = config.TimeText
    self._showFps = if config.ShowFps ~= nil then config.ShowFps else true
    self._showPing = if config.ShowPing ~= nil then config.ShowPing else true
    self._showPlaytime = if config.ShowPlaytime ~= nil then config.ShowPlaytime else true
    self._showExecutor = if config.ShowExecutor ~= nil then config.ShowExecutor else true
    self._autoTelemetry = if config.AutoTelemetry ~= nil then config.AutoTelemetry else true

    self._draggable = if config.Draggable ~= nil then config.Draggable else true
    self._magneticDocking = if config.MagneticDocking ~= nil then config.MagneticDocking else true
    self._magneticGap = config.MagneticGap or IslandSizes.MagneticGap or 6

    self._fpsOverride = if config.Fps ~= nil then config.Fps else nil
    self._pingOverride = if config.Ping ~= nil then config.Ping else nil
    self._playtimeOverride = if type(config.Playtime) == "string" then config.Playtime else nil
    self._playtimeOffset = if type(config.Playtime) == "number"
        then config.Playtime
        else (config.PlaytimeOffset or 0)
    self._playtimeStartedAt = os.clock()

    self._sticky = config.Sticky == true
    self._expanded = false
    self._drawerMode = "Status"
    self._hovered = false
    self._controlsHovered = false
    self._dragging = false
    self._indicatorState = config.IndicatorState or "Idle"
    self._sessionId = 0
    self._fps = if type(config.Fps) == "number" then config.Fps else 60
    self._pingMs = if type(config.Ping) == "number" then config.Ping else 0
    self._lastStatus = nil
    self._activeTweens = {}
    self._connections = {}
    self._windowDockConnections = {}
    self._countdownThread = nil
    self._pulseTween = nil
    self._ownsScreenGui = false

    self._hasCustomPosition = config.Position ~= nil
    self._explicitPosition = config.Position
    self._dockedWindow = nil
    self._dockedEdge = nil :: DockEdge?

    self:_ResolveParent(config.Parent)
    self:_BuildGui()
    self:_SetupInteraction()
    self:_StartTelemetry()
    self:_BindTheme()

    if config.Visible ~= nil then
        self:SetVisible(config.Visible)
    end

    local initialDock = normalizeDockEdge(config.DockEdge)
    if initialDock and self._window then
        self:DockTo(self._window, initialDock, true)
    end

    return self
end

function DynamicIsland:_ResolveParent(explicitParent: Instance?)
    if explicitParent then
        self._parent = explicitParent
        return
    end

    if self._window and self._window._screenGui then
        self._parent = self._window._screenGui
        return
    end

    local Protection = Services.Protection or {}
    local guiParent: Instance? = nil
    if Protection.GetSafeParent then
        guiParent = Protection.GetSafeParent()
    end
    if not guiParent then
        guiParent = Services.Players.LocalPlayer:WaitForChild("PlayerGui")
    end

    local screenGui = Create.Instance("ScreenGui", {
        Name = RandomString.new(),
        IgnoreGuiInset = true,
        ZIndexBehavior = Enum.ZIndexBehavior.Global,
        DisplayOrder = 1000,
        ResetOnSpawn = false,
    })
    if Protection.ProtectGui then
        Protection.ProtectGui(screenGui)
    end
    screenGui.Parent = guiParent
    self._ownedScreenGui = screenGui
    self._ownsScreenGui = true
    self._parent = screenGui
end

function DynamicIsland:_TrackTween(
    instance: Instance,
    tweenInfo: TweenInfo,
    properties: { [string]: any }
): Tween?
    if not instance or not instance.Parent then
        return nil
    end

    local prev = self._activeTweens[instance]
    if prev then
        prev:Cancel()
    end

    local ok, tween = pcall(function()
        return Services.TweenService:Create(instance, tweenInfo, properties)
    end)
    if not ok or not tween then
        for prop, val in pairs(properties) do
            (instance :: any)[prop] = val
        end
        return nil
    end

    self._activeTweens[instance] = tween
    tween.Completed:Connect(function()
        if self._activeTweens[instance] == tween then
            self._activeTweens[instance] = nil
        end
    end)
    tween:Play()
    return tween
end

function DynamicIsland:_GetViewportSize(): Vector2
    local camera = workspace.CurrentCamera
    if camera and camera.ViewportSize.X > 1 and camera.ViewportSize.Y > 1 then
        return camera.ViewportSize
    end
    return Vector2.new(1280, 720)
end

function DynamicIsland:_GetParentAbsPos(): Vector2
    if self._parent and self._parent:IsA("GuiBase2d") then
        return self._parent.AbsolutePosition
    end
    return Vector2.zero
end

function DynamicIsland:_ComputeViewportScale(): number
    local viewport = self:_GetViewportSize()
    if viewport.X >= 960 and viewport.Y >= 600 then
        return 1
    end
    -- Below 580px (portrait phones / narrow panes), island sits just under CoreGui topbar so full width is available
    local maxVisualW = if viewport.X < 580
        then math.max(200, viewport.X - 24)
        else math.max(180, viewport.X - 240)
    local scaleW = maxVisualW / math.max(1, self._baseWidth)
    local scaleH = (viewport.Y - 40) / 560
    return math.clamp(math.min(1, scaleW, scaleH), 0.48, 0.84)
end

function DynamicIsland:_ApplyViewportScale(): number
    local nextScale = self:_ComputeViewportScale()
    self._baseScale = nextScale
    if self._islandScale then
        self._islandScale.Scale = nextScale
    end
    return nextScale
end

function DynamicIsland:_ResolveWidth(forWindow: any?): number
    local viewport = self:_GetViewportSize()
    local minWidth = IslandSizes.MinWidth or 320
    local scale = self._baseScale or self:_ComputeViewportScale()
    local margin = WindowChromeSizes.DesktopViewportMargin or 40
    local maxAllowed = math.max(minWidth, math.floor((viewport.X - margin) / math.max(0.25, scale)))

    local targetWin = forWindow or self._dockedWindow
    if targetWin and targetWin._container and targetWin._container.Parent then
        local winWidth = targetWin._container.AbsoluteSize.X
        local winAllowed = math.floor((winWidth - 16) / math.max(0.25, scale))
        if winAllowed > minWidth then
            maxAllowed = math.min(maxAllowed, winAllowed)
        end
    end

    return math.clamp(self._baseWidth, minWidth, maxAllowed)
end

function DynamicIsland:_GetCurrentHeight(): number
    if self._island and self._island.Parent and self._island.Size.Y.Offset > 0 then
        return self._island.Size.Y.Offset
    end
    return self._compactHeight
end

function DynamicIsland:_GetRenderedSize(rawWidth: number, rawHeight: number): (number, number)
    local scale = self._baseScale or 1
    return math.round(rawWidth * scale), math.round(rawHeight * scale)
end

function DynamicIsland:_ClampFreePosition(
    x: number,
    y: number,
    width: number,
    height: number
): (number, number)
    local viewport = self:_GetViewportSize()
    local renderedW, renderedH = self:_GetRenderedSize(width, height)
    local maxX = math.max(8, viewport.X - renderedW - 8)
    local maxY = math.max(8, viewport.Y - renderedH - 8)
    return math.clamp(x, 8, maxX), math.clamp(y, 8, maxY)
end

function DynamicIsland:_GetDefaultPosition(width: number): (number, number)
    local viewport = self:_GetViewportSize()
    local renderedW, _ = self:_GetRenderedSize(width, self._compactHeight)
    local isCompact = viewport.X < 960 or viewport.Y < 600
    local isNarrowPortrait = viewport.X < 580
    local x = math.round((viewport.X - renderedW) * 0.5)
    if isCompact and not isNarrowPortrait then
        local safeLeft = math.min(184, math.max(8, viewport.X - renderedW - 12))
        x = math.max(x, safeLeft)
    end
    local y = if isNarrowPortrait then 64 elseif isCompact then 8 else (IslandSizes.TopOffset or 12)
    return self:_ClampFreePosition(x, y, width, self._compactHeight)
end

function DynamicIsland:_GetSlotPosition(
    targetWindow: any,
    _edge: DockEdge?,
    width: number
): Vector2?
    local container = targetWindow and targetWindow._container
    if not container or not container.Parent then
        return nil
    end

    local parentAbs = self:_GetParentAbsPos()
    local winLeft = container.AbsolutePosition.X - parentAbs.X
    local winTop = container.AbsolutePosition.Y - parentAbs.Y
    local winW = container.AbsoluteSize.X
    local renderedW, renderedH = self:_GetRenderedSize(width, self._compactHeight)

    local dockX = winLeft + math.round((winW - renderedW) * 0.5)
    local dockY = math.max(6, winTop - renderedH - self._magneticGap)

    return Vector2.new(dockX, dockY)
end

-- Evaluates ONLY the Top magnetic zone of the target window.
function DynamicIsland:_EvaluateMagneticZone(
    candidateX: number,
    candidateY: number,
    width: number
): (any?, DockEdge?, Vector2?, boolean)
    local targetWin = self._window or self._dockedWindow
    if not self._magneticDocking or not targetWin then
        return nil, nil, nil, false
    end

    local container = targetWin._container
    if not container or not container.Parent or not container.Visible then
        return targetWin, nil, nil, false
    end

    local parentAbs = self:_GetParentAbsPos()
    local winLeft = container.AbsolutePosition.X - parentAbs.X
    local winW = container.AbsoluteSize.X
    local renderedW, _ = self:_GetRenderedSize(width, self._compactHeight)

    local islandCenterX = candidateX + renderedW * 0.5
    local winCenterX = winLeft + winW * 0.5
    local horizOffset = math.abs(islandCenterX - winCenterX)

    local approachDist = IslandSizes.MagneticApproachDistance or 82
    local snapDist = IslandSizes.MagneticSnapDistance or 44

    local maxHorizRange = math.max(winW * 0.48, 175)
    if horizOffset > maxHorizRange then
        return targetWin, nil, nil, false
    end

    local topSlot = self:_GetSlotPosition(targetWin, "Top", width)
    if not topSlot then
        return targetWin, nil, nil, false
    end

    local dyTop = math.abs(candidateY - topSlot.Y)
    if dyTop <= snapDist and horizOffset <= math.max(winW * 0.42, 165) then
        return targetWin, "Top", topSlot, true
    elseif dyTop <= approachDist then
        return targetWin, "Top", topSlot, false
    end

    return targetWin, nil, nil, false
end

function DynamicIsland:_CreateChip(
    name: string,
    text: string,
    order: number,
    isPrimaryText: boolean,
    maxWidth: number?,
    visible: boolean?
)
    local chip = Create.Instance("Frame", {
        Name = name,
        BackgroundColor3 = Colors.Secondary,
        BackgroundTransparency = 0.04,
        BorderSizePixel = 0,
        AutomaticSize = Enum.AutomaticSize.X,
        Size = UDim2.fromOffset(0, IslandSizes.ChipHeight or 18),
        Visible = if visible ~= nil then visible else true,
        LayoutOrder = order,
        ZIndex = (IslandLayers.Container or 3000) + 2,
        Parent = self._chipsContainer,
    })
    Create.Corner(chip, IslandSizes.ChipCorner or 5)
    local chipStroke = Create.Stroke(chip, Colors.Border, 0.15, 1, {
        BorderStrokePosition = Enum.BorderStrokePosition.Inner,
        LineJoinMode = Enum.LineJoinMode.Round,
    })
    Create.Padding(chip, 0, 0, 6, 6)

    if maxWidth then
        Create.Instance("UISizeConstraint", {
            MaxSize = Vector2.new(maxWidth, IslandSizes.ChipHeight or 18),
            Parent = chip,
        })
    end

    local label = Create.Instance("TextLabel", {
        Name = "Value",
        FontFace = Fonts.Medium,
        Text = text,
        TextColor3 = if isPrimaryText then Colors.Text else Colors.TextDark,
        TextSize = 10,
        TextTruncate = if maxWidth then Enum.TextTruncate.AtEnd else Enum.TextTruncate.None,
        BackgroundTransparency = 1,
        AutomaticSize = Enum.AutomaticSize.X,
        Size = UDim2.fromOffset(0, IslandSizes.ChipHeight or 18),
        ZIndex = (IslandLayers.Container or 3000) + 3,
        Parent = chip,
    })

    if maxWidth then
        Create.Instance("UISizeConstraint", {
            MaxSize = Vector2.new(maxWidth - 12, IslandSizes.ChipHeight or 18),
            Parent = label,
        })
    end

    return chip, chipStroke, label
end

function DynamicIsland:_BuildGui()
    local baseZ = IslandLayers.Container or 3000
    self._baseScale = self:_ComputeViewportScale()
    local resolvedWidth = self:_ResolveWidth()
    local initX, initY = self:_GetDefaultPosition(resolvedWidth)

    -- Outer shell uses AnchorPoint(0, 0) + ClipsDescendants = false so UIShadow,
    -- UIScale press/snap polish, and dragging math stay exact.
    self._island = Create.Instance("Frame", {
        Name = IslandDefaults.InstanceName or "DynamicIsland",
        PreserveName = true,
        AnchorPoint = Vector2.zero,
        Position = self._explicitPosition or UDim2.fromOffset(initX, initY),
        Size = UDim2.fromOffset(resolvedWidth, self._compactHeight),
        BackgroundColor3 = Colors.Background,
        BackgroundTransparency = 0.02,
        BorderSizePixel = 0,
        ClipsDescendants = false,
        ZIndex = baseZ,
        Parent = self._parent,
    })
    self._corner = Create.Corner(self._island, self._cornerRadius)
    self._islandStroke = Create.Stroke(self._island, Colors.Border, 0.15, 1, {
        BorderStrokePosition = Enum.BorderStrokePosition.Inner,
        LineJoinMode = Enum.LineJoinMode.Round,
    })
    Create.Gradient(self._islandStroke, {
        Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(185, 185, 185)),
        Rotation = 90,
    })
    self._islandScale = Create.Instance("UIScale", {
        Scale = self._baseScale or 1,
        Parent = self._island,
    })
    self._shadow = Create.Shadow(self._island, {
        Transparency = 0.35,
        BlurRadius = 16,
        Offset = UDim2.fromOffset(0, 6),
        ShowBehindParent = false,
    })

    -- Phase 01: Persistent compact single horizontal top bar
    self._topBar = Create.Instance("Frame", {
        Name = "TopBar",
        BackgroundTransparency = 1,
        Position = UDim2.fromOffset(0, 0),
        Size = UDim2.new(1, 0, 0, self._compactHeight),
        ZIndex = baseZ + 1,
        Parent = self._island,
    })
    Create.Padding(self._topBar, 0, 0, IslandSizes.PaddingX or 12, IslandSizes.PaddingX or 12)

    local initialRightW = if self._showTime then 88 else 34
    self._leftRow = Create.Instance("Frame", {
        Name = "LeftRow",
        BackgroundTransparency = 1,
        AnchorPoint = Vector2.new(0, 0.5),
        Position = UDim2.fromScale(0, 0.5),
        Size = UDim2.new(1, -initialRightW, 0, 32),
        ClipsDescendants = true,
        ZIndex = baseZ + 1,
        Parent = self._topBar,
    })
    local leftLayout = Create.ListLayout(
        self._leftRow,
        8,
        Enum.SortOrder.LayoutOrder,
        Enum.FillDirection.Horizontal
    )
    leftLayout.VerticalAlignment = Enum.VerticalAlignment.Center

    -- Library icon tile + status indicator dot
    local iconSize = IslandSizes.IconSize or 28
    self._iconTile = Create.Instance("Frame", {
        Name = "IconTile",
        BackgroundColor3 = Colors.Secondary,
        BackgroundTransparency = 0.04,
        BorderSizePixel = 0,
        Size = UDim2.fromOffset(iconSize, iconSize),
        LayoutOrder = 1,
        ZIndex = baseZ + 2,
        Parent = self._leftRow,
    })
    Create.Corner(self._iconTile, IslandSizes.IconCorner or 8)
    self._iconStroke = Create.Stroke(self._iconTile, Colors.Border, 0.15, 1, {
        BorderStrokePosition = Enum.BorderStrokePosition.Inner,
        LineJoinMode = Enum.LineJoinMode.Round,
    })

    self._iconImage = Create.Instance("ImageLabel", {
        Name = "Icon",
        BackgroundTransparency = 1,
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromScale(0.5, 0.5),
        Size = UDim2.fromOffset(18, 18),
        ScaleType = Enum.ScaleType.Fit,
        ZIndex = baseZ + 3,
        Parent = self._iconTile,
    })
    Create.ApplyIcon(self._iconImage, self._icon, "rbxassetid://94586681223401")

    self._indicatorCutout = Create.Instance("Frame", {
        Name = "StatusCutout",
        BackgroundColor3 = Colors.Background,
        BorderSizePixel = 0,
        AnchorPoint = Vector2.new(0.65, 0.65),
        Position = UDim2.fromScale(1, 1),
        Size = UDim2.fromOffset(9, 9),
        ZIndex = baseZ + 4,
        Parent = self._iconTile,
    })
    Create.Corner(self._indicatorCutout, Sizes.Corner.Full or 100)

    self._indicatorDot = Create.Instance("Frame", {
        Name = "StatusDot",
        BackgroundColor3 = self:_ResolveIndicatorColor(self._indicatorState),
        BorderSizePixel = 0,
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromScale(0.5, 0.5),
        Size = UDim2.fromOffset(5, 5),
        ZIndex = baseZ + 5,
        Parent = self._indicatorCutout,
    })
    Create.Corner(self._indicatorDot, Sizes.Corner.Full or 100)

    -- Library name
    self._titleLabel = Create.Instance("TextLabel", {
        Name = "LibraryName",
        FontFace = Fonts.Bold,
        Text = self._title,
        TextColor3 = Colors.Text,
        TextSize = 13,
        TextXAlignment = Enum.TextXAlignment.Left,
        BackgroundTransparency = 1,
        AutomaticSize = Enum.AutomaticSize.X,
        Size = UDim2.fromOffset(0, 20),
        LayoutOrder = 2,
        ZIndex = baseZ + 2,
        Parent = self._leftRow,
    })

    -- Crisp vertical hairline divider before telemetry chips
    self._barDivider1 = Create.Instance("Frame", {
        Name = "Divider1",
        BackgroundColor3 = Colors.Border,
        BackgroundTransparency = 0,
        BorderSizePixel = 0,
        Size = UDim2.fromOffset(1, 14),
        LayoutOrder = 3,
        ZIndex = baseZ + 2,
        Parent = self._leftRow,
    })

    -- Telemetry chips container (FPS, Ping, Playtime, Executor)
    self._chipsContainer = Create.Instance("Frame", {
        Name = "TelemetryChips",
        BackgroundTransparency = 1,
        AutomaticSize = Enum.AutomaticSize.X,
        Size = UDim2.fromOffset(0, IslandSizes.ChipHeight or 18),
        LayoutOrder = 4,
        ZIndex = baseZ + 2,
        Parent = self._leftRow,
    })
    local chipsLayout = Create.ListLayout(
        self._chipsContainer,
        IslandSizes.ChipGap or 5,
        Enum.SortOrder.LayoutOrder,
        Enum.FillDirection.Horizontal
    )
    chipsLayout.VerticalAlignment = Enum.VerticalAlignment.Center

    local initialFpsText = if self._fpsOverride ~= nil
        then (if type(self._fpsOverride) == "number"
            then (tostring(math.round(self._fpsOverride)) .. " FPS")
            else tostring(self._fpsOverride))
        else (tostring(self._fps) .. " FPS")
    local initialPingText = if self._pingOverride ~= nil
        then (if type(self._pingOverride) == "number"
            then (tostring(math.round(self._pingOverride)) .. "ms")
            else tostring(self._pingOverride))
        else (tostring(readPingMs()) .. "ms")
    local initialPlaytimeText = self._playtimeOverride
        or formatPlaytimeChip(self._playtimeOffset + (os.clock() - self._playtimeStartedAt))

    self._fpsChip, self._fpsChipStroke, self._fpsLabel =
        self:_CreateChip("FpsChip", initialFpsText, 1, true, nil, self._showFps)
    self._pingChip, self._pingChipStroke, self._pingLabel =
        self:_CreateChip("PingChip", initialPingText, 2, false, nil, self._showPing)
    self._playtimeChip, self._playtimeChipStroke, self._playtimeLabel =
        self:_CreateChip("PlaytimeChip", initialPlaytimeText, 3, false, nil, self._showPlaytime)

    -- Right cluster: hairline divider + IRL clock (left of button) + HUD controls button (far right)
    self._rightGroup = Create.Instance("Frame", {
        Name = "RightGroup",
        BackgroundTransparency = 1,
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.fromScale(1, 0.5),
        AutomaticSize = Enum.AutomaticSize.X,
        Size = UDim2.fromOffset(0, 26),
        Visible = true,
        ZIndex = baseZ + 7,
        Parent = self._topBar,
    })
    local rightLayout = Create.ListLayout(
        self._rightGroup,
        8,
        Enum.SortOrder.LayoutOrder,
        Enum.FillDirection.Horizontal
    )
    rightLayout.VerticalAlignment = Enum.VerticalAlignment.Center

    self._barDivider2 = Create.Instance("Frame", {
        Name = "Divider2",
        BackgroundColor3 = Colors.Border,
        BackgroundTransparency = 0,
        BorderSizePixel = 0,
        Size = UDim2.fromOffset(1, 14),
        Visible = self._showTime,
        LayoutOrder = 1,
        ZIndex = baseZ + 7,
        Parent = self._rightGroup,
    })

    self._timeLabel = Create.Instance("TextLabel", {
        Name = "Clock",
        FontFace = Fonts.Bold,
        Text = self._timeOverride or readLocalTime(self._timeFormat),
        TextColor3 = Colors.Text,
        TextSize = 13,
        TextXAlignment = Enum.TextXAlignment.Right,
        BackgroundTransparency = 1,
        AutomaticSize = Enum.AutomaticSize.X,
        Size = UDim2.fromOffset(0, 20),
        Visible = self._showTime,
        LayoutOrder = 2,
        ZIndex = baseZ + 7,
        Parent = self._rightGroup,
    })

    self._controlsBtn = Create.Instance("TextButton", {
        Name = "HudControlsButton",
        Text = "",
        AutoButtonColor = false,
        Active = true,
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Size = UDim2.fromOffset(24, 24),
        LayoutOrder = 3,
        ZIndex = baseZ + 8,
        Parent = self._rightGroup,
    })

    self._controlsIcon = Create.Instance("ImageLabel", {
        Name = "GearIcon",
        BackgroundTransparency = 1,
        ImageColor3 = Colors.TextDark,
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromScale(0.5, 0.5),
        Size = UDim2.fromOffset(14, 14),
        ScaleType = Enum.ScaleType.Fit,
        ZIndex = baseZ + 9,
        Parent = self._controlsBtn,
    })
    Create.ApplyIcon(self._controlsIcon, nil, WindowIcons.Settings or "rbxassetid://11293977610")

    local function syncLeftRowRightMargin()
        if not self._leftRow or not self._rightGroup then
            return
        end
        local scale = math.max(0.1, self._baseScale or 1)
        local rightW = math.round(self._rightGroup.AbsoluteSize.X / scale)
        if rightW > 0 then
            self._leftRow.Size = UDim2.new(1, -(rightW + 10), 0, 32)
        end
    end
    table.insert(
        self._connections,
        self._rightGroup:GetPropertyChangedSignal("AbsoluteSize"):Connect(syncLeftRowRightMargin)
    )
    task.defer(syncLeftRowRightMargin)

    -- TopBar interactive surface (hover feedback, drag, + click to toggle last/collapse status)
    self._topButton = Create.Instance("TextButton", {
        Name = "TopBarTrigger",
        Text = "",
        Active = true,
        AutoButtonColor = false,
        BackgroundTransparency = 1,
        Size = UDim2.fromScale(1, 1),
        ZIndex = baseZ + 6,
        Parent = self._topBar,
    })

    -- Phase 02 & 03: Downward expanding drawer supporting Status telemetry & HUD Controls modes
    self._drawerClip = Create.Instance("Frame", {
        Name = "DrawerClip",
        BackgroundTransparency = 1,
        Position = UDim2.fromOffset(0, self._compactHeight),
        Size = UDim2.new(1, 0, 0, 0),
        ClipsDescendants = true,
        Visible = false,
        ZIndex = baseZ + 1,
        Parent = self._island,
    })

    self._drawerDivider = Create.Instance("Frame", {
        Name = "DrawerDivider",
        BackgroundColor3 = Colors.Border,
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Position = UDim2.fromOffset(0, 0),
        Size = UDim2.new(1, 0, 0, 1),
        ZIndex = baseZ + 2,
        Parent = self._drawerClip,
    })

    self._drawerContent = Create.Instance("Frame", {
        Name = "DrawerContent",
        BackgroundTransparency = 1,
        Position = UDim2.fromOffset(0, 1),
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        ZIndex = baseZ + 2,
        Parent = self._drawerClip,
    })
    Create.Padding(
        self._drawerContent,
        IslandSizes.DrawerTopPadding or 10,
        IslandSizes.DrawerBottomPadding or 12,
        14,
        14
    )
    self._drawerLayout = Create.ListLayout(self._drawerContent, 6, Enum.SortOrder.LayoutOrder)

    self._statusPanel = Create.Instance("Frame", {
        Name = "StatusPanel",
        BackgroundTransparency = 1,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        LayoutOrder = 1,
        Visible = true,
        ZIndex = baseZ + 2,
        Parent = self._drawerContent,
    })
    Create.ListLayout(self._statusPanel, 6, Enum.SortOrder.LayoutOrder)

    local drawerHeader = Create.Instance("Frame", {
        Name = "DrawerHeader",
        BackgroundTransparency = 1,
        Size = UDim2.new(1, 0, 0, 20),
        LayoutOrder = 1,
        ZIndex = baseZ + 2,
        Parent = self._statusPanel,
    })

    self._drawerTitle = Create.Instance("TextLabel", {
        Name = "StatusTitle",
        FontFace = Fonts.Bold,
        Text = "Status",
        TextColor3 = Colors.Text,
        TextSize = 13,
        TextTransparency = 1,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
        BackgroundTransparency = 1,
        Position = UDim2.fromOffset(0, 0),
        Size = UDim2.new(1, -58, 1, 0),
        ZIndex = baseZ + 3,
        Parent = drawerHeader,
    })

    self._countdownBadge = Create.Instance("Frame", {
        Name = "CountdownBadge",
        BackgroundColor3 = Colors.Secondary,
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, 0, 0.5, 0),
        AutomaticSize = Enum.AutomaticSize.X,
        Size = UDim2.fromOffset(0, IslandSizes.CountdownHeight or 20),
        ZIndex = baseZ + 3,
        Parent = drawerHeader,
    })
    Create.Corner(self._countdownBadge, 6)
    self._countdownStroke = Create.Stroke(self._countdownBadge, Colors.Border, 1, 1, {
        BorderStrokePosition = Enum.BorderStrokePosition.Inner,
        LineJoinMode = Enum.LineJoinMode.Round,
    })
    Create.Padding(self._countdownBadge, 0, 0, 7, 7)
    self._countdownScale = Create.Instance("UIScale", {
        Scale = 1,
        Parent = self._countdownBadge,
    })

    local badgeLayout = Create.ListLayout(
        self._countdownBadge,
        5,
        Enum.SortOrder.LayoutOrder,
        Enum.FillDirection.Horizontal
    )
    badgeLayout.VerticalAlignment = Enum.VerticalAlignment.Center

    self._countdownRing = Create.Instance("Frame", {
        Name = "TimerRing",
        BackgroundTransparency = 1,
        Size = UDim2.fromOffset(10, 10),
        LayoutOrder = 1,
        ZIndex = baseZ + 4,
        Parent = self._countdownBadge,
    })
    Create.Corner(self._countdownRing, Sizes.Corner.Full or 100)
    self._countdownRingStroke = Create.Stroke(self._countdownRing, Colors.TextDark, 1, 1.2)

    self._countdownRingDot = Create.Instance("Frame", {
        Name = "TimerCenter",
        BackgroundColor3 = Colors.Accent,
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromScale(0.5, 0.5),
        Size = UDim2.fromOffset(3, 3),
        ZIndex = baseZ + 5,
        Parent = self._countdownRing,
    })
    Create.Corner(self._countdownRingDot, Sizes.Corner.Full or 100)

    self._countdownLabel = Create.Instance("TextLabel", {
        Name = "CountdownText",
        FontFace = Fonts.Bold,
        Text = tostring(math.ceil(self._defaultDuration)) .. "s",
        TextColor3 = Colors.Text,
        TextSize = 11,
        TextTransparency = 1,
        BackgroundTransparency = 1,
        AutomaticSize = Enum.AutomaticSize.X,
        Size = UDim2.fromOffset(0, IslandSizes.CountdownHeight or 20),
        LayoutOrder = 2,
        ZIndex = baseZ + 4,
        Parent = self._countdownBadge,
    })

    local metricsRow = Create.Instance("Frame", {
        Name = "MetricsRow",
        BackgroundTransparency = 1,
        Size = UDim2.new(1, 0, 0, 16),
        AutomaticSize = Enum.AutomaticSize.Y,
        LayoutOrder = 2,
        ZIndex = baseZ + 2,
        Parent = self._statusPanel,
    })

    self._metricsGlyph = Create.Instance("Frame", {
        Name = "MetricsGlyph",
        BackgroundTransparency = 1,
        Position = UDim2.fromOffset(0, 3),
        Size = UDim2.fromOffset(10, 10),
        ZIndex = baseZ + 3,
        Parent = metricsRow,
    })
    Create.Corner(self._metricsGlyph, Sizes.Corner.Full or 100)
    self._metricsGlyphStroke = Create.Stroke(self._metricsGlyph, Colors.TextDark, 1, 1.2)

    self._metricsGlyphDot = Create.Instance("Frame", {
        Name = "Dot",
        BackgroundColor3 = Colors.Accent,
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromScale(0.5, 0.5),
        Size = UDim2.fromOffset(4, 4),
        ZIndex = baseZ + 4,
        Parent = self._metricsGlyph,
    })
    Create.Corner(self._metricsGlyphDot, Sizes.Corner.Full or 100)

    self._drawerDetails = Create.Instance("TextLabel", {
        Name = "MetricsText",
        FontFace = Fonts.Light,
        Text = "",
        TextColor3 = Colors.TextDark,
        TextSize = 12,
        TextTransparency = 1,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextWrapped = true,
        BackgroundTransparency = 1,
        Position = UDim2.fromOffset(17, 0),
        Size = UDim2.new(1, -17, 0, 16),
        AutomaticSize = Enum.AutomaticSize.Y,
        ZIndex = baseZ + 3,
        Parent = metricsRow,
    })

    -- Interactive HUD Quick Controls panel (toggled by the top-right gear button)
    self._controlsPanel = Create.Instance("Frame", {
        Name = "HudControlsPanel",
        BackgroundTransparency = 1,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        LayoutOrder = 2,
        Visible = false,
        ZIndex = baseZ + 2,
        Parent = self._drawerContent,
    })
    Create.ListLayout(self._controlsPanel, 8, Enum.SortOrder.LayoutOrder)

    local controlsHeader = Create.Instance("Frame", {
        Name = "ControlsHeader",
        BackgroundTransparency = 1,
        Size = UDim2.new(1, 0, 0, 20),
        LayoutOrder = 1,
        ZIndex = baseZ + 3,
        Parent = self._controlsPanel,
    })

    self._controlsHeaderTitle = Create.Instance("TextLabel", {
        Name = "ControlsTitle",
        FontFace = Fonts.Bold,
        Text = "EXTERNAL HUD CONTROLS",
        TextColor3 = Colors.Text,
        TextSize = 11,
        TextXAlignment = Enum.TextXAlignment.Left,
        BackgroundTransparency = 1,
        Size = UDim2.fromScale(1, 1),
        ZIndex = baseZ + 3,
        Parent = controlsHeader,
    })

    local controlsRow1 = Create.Instance("Frame", {
        Name = "CheckboxesRow",
        BackgroundTransparency = 1,
        Size = UDim2.new(1, 0, 0, Sizes.Button.Height or 40),
        LayoutOrder = 2,
        ZIndex = baseZ + 3,
        Parent = self._controlsPanel,
    })

    local leftSlot = Create.Instance("Frame", {
        Name = "LeftSlot",
        BackgroundTransparency = 1,
        Size = UDim2.new(0.5, -4, 1, 0),
        ZIndex = baseZ + 3,
        Parent = controlsRow1,
    })
    local rightSlot = Create.Instance("Frame", {
        Name = "RightSlot",
        BackgroundTransparency = 1,
        AnchorPoint = Vector2.new(1, 0),
        Position = UDim2.fromScale(1, 0),
        Size = UDim2.new(0.5, -4, 1, 0),
        ZIndex = baseZ + 3,
        Parent = controlsRow1,
    })

    local function resolveTracker()
        local win = self._window or self._dockedWindow
        if win and type(win.GetTrackerCard) == "function" then
            return win:GetTrackerCard()
        end
        return nil
    end

    self._trackerCheck = Checkbox.new(leftSlot, {
        Name = "External Tracker",
        Default = true,
        Callback = function(checked)
            local tracker = resolveTracker()
            if tracker and type(tracker.SetVisible) == "function" then
                tracker:SetVisible(checked)
            end
            self:_SyncControlsState()
        end,
    }, self._window)

    self._dockIslandCheck = Checkbox.new(rightSlot, {
        Name = "Dock Island",
        Default = false,
        Callback = function(checked)
            local win = self._window or self._dockedWindow
            if checked then
                if win then
                    self:DockTo(win, "Top")
                end
            else
                self:ReturnToTopCenter(true)
            end
        end,
    }, self._window)

    local controlsRow2 = Create.Instance("Frame", {
        Name = "VisibilityRow",
        BackgroundTransparency = 1,
        Size = UDim2.new(1, 0, 0, Sizes.Button.Height or 40),
        LayoutOrder = 3,
        ZIndex = baseZ + 3,
        Parent = self._controlsPanel,
    })

    self._islandVisibleCheck = Checkbox.new(controlsRow2, {
        Name = "Show Island",
        Default = true,
        Callback = function(checked)
            if not checked and self._expanded then
                self:Collapse()
            end
            self:SetVisible(checked)
        end,
    }, self._window)

    -- ScreenGui uses ZIndexBehavior.Global, so elevate child components above DynamicIsland's ZIndex
    local function elevateTreeZIndex(rootObj: Instance?, offset: number)
        if not rootObj then
            return
        end
        if rootObj:IsA("GuiObject") then
            rootObj.ZIndex += offset
        end
        for _, desc in ipairs(rootObj:GetDescendants()) do
            if desc:IsA("GuiObject") then
                desc.ZIndex += offset
            end
        end
    end
    elevateTreeZIndex(self._trackerCheck and self._trackerCheck._frame, baseZ + 3)
    elevateTreeZIndex(self._dockIslandCheck and self._dockIslandCheck._frame, baseZ + 3)
    elevateTreeZIndex(self._islandVisibleCheck and self._islandVisibleCheck._frame, baseZ + 3)

    local dockRow = Create.Instance("Frame", {
        Name = "TrackerDockRow",
        BackgroundColor3 = Colors.Secondary,
        BackgroundTransparency = 0.22,
        BorderSizePixel = 0,
        Size = UDim2.new(1, 0, 0, 34),
        LayoutOrder = 4,
        ZIndex = baseZ + 3,
        Parent = self._controlsPanel,
    })
    Create.Corner(dockRow, Sizes.Corner.Medium or 8)
    self._dockRow = dockRow
    self._dockRowStroke = Create.Stroke(dockRow, Colors.Border, 0.25, 1)
    self._dockRowLock = {}
    Create.Blockable(self._dockRowLock, dockRow)
    if self._dockRowLock._blocker then
        self._dockRowLock._blocker.ZIndex = baseZ + 10
    end
    if self._dockRowLock._blockerLabel then
        self._dockRowLock._blockerLabel.ZIndex = baseZ + 11
    end

    self._dockRowLabel = Create.Instance("TextLabel", {
        Name = "Label",
        FontFace = Fonts.Regular,
        Text = "Tracker Dock",
        TextColor3 = Colors.Text,
        TextSize = 12,
        TextXAlignment = Enum.TextXAlignment.Left,
        BackgroundTransparency = 1,
        Position = UDim2.new(0, 10, 0, 0),
        Size = UDim2.new(1, -158, 1, 0),
        ZIndex = baseZ + 4,
        Parent = dockRow,
    })

    local dockPills = Create.Instance("Frame", {
        Name = "DockOptions",
        BackgroundTransparency = 1,
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, -6, 0.5, 0),
        AutomaticSize = Enum.AutomaticSize.X,
        Size = UDim2.fromOffset(0, 24),
        ZIndex = baseZ + 4,
        Parent = dockRow,
    })
    local dockPillsLayout =
        Create.ListLayout(dockPills, 4, Enum.SortOrder.LayoutOrder, Enum.FillDirection.Horizontal)
    dockPillsLayout.VerticalAlignment = Enum.VerticalAlignment.Center

    self._dockButtons = {}
    for i, mode in ipairs({ "Left", "Right", "Float" }) do
        local pill = Create.Instance("TextButton", {
            Name = "Dock_" .. mode,
            FontFace = Fonts.Medium,
            Text = mode,
            TextColor3 = Colors.TextDark,
            TextSize = 11,
            AutoButtonColor = false,
            Active = true,
            BackgroundColor3 = Colors.Canvas or Colors.Background,
            BackgroundTransparency = 0.08,
            BorderSizePixel = 0,
            Size = UDim2.fromOffset(44, 22),
            LayoutOrder = i,
            ZIndex = baseZ + 5,
            Parent = dockPills,
        })
        Create.Corner(pill, Sizes.Corner.Small or 6)
        local pStroke = Create.Stroke(pill, Colors.Border, 0.25, 1)
        self._dockButtons[mode] = { Button = pill, Stroke = pStroke }
    end

    self:_BindControlsEvents()

    -- Responsive viewport scaling & clamping
    local function handleViewportChange()
        if self._destroyed or not self._island or not self._island.Parent then
            return
        end
        self:_ApplyViewportScale()
        if self._dockedWindow and self._dockedEdge then
            self:_SyncToDockedWindow(false)
            return
        end

        local nextWidth = self:_ResolveWidth()
        local nextH = if self._expanded then self._island.Size.Y.Offset else self._compactHeight
        self._island.Size = UDim2.fromOffset(nextWidth, nextH)
        if not self._hasCustomPosition then
            local defX, defY = self:_GetDefaultPosition(nextWidth)
            self._island.Position = UDim2.fromOffset(defX, defY)
        else
            local clampedX, clampedY = self:_ClampFreePosition(
                self._island.Position.X.Offset,
                self._island.Position.Y.Offset,
                nextWidth,
                nextH
            )
            self._island.Position = UDim2.fromOffset(clampedX, clampedY)
        end
    end

    local camera = workspace.CurrentCamera
    if camera then
        table.insert(
            self._connections,
            camera:GetPropertyChangedSignal("ViewportSize"):Connect(handleViewportChange)
        )
    end
    if self._parent and self._parent:IsA("GuiBase2d") then
        table.insert(
            self._connections,
            self._parent:GetPropertyChangedSignal("AbsoluteSize"):Connect(handleViewportChange)
        )
    end
end

function DynamicIsland:_SyncControlsState()
    local win = self._window or self._dockedWindow
    local tracker = if win and type(win.GetTrackerCard) == "function"
        then win:GetTrackerCard()
        else nil

    local isTrackerVisible = if tracker and type(tracker.GetVisible) == "function"
        then tracker:GetVisible()
        else false

    if self._trackerCheck then
        self._trackerCheck:SetValue(isTrackerVisible, true)
    end

    if self._dockIslandCheck then
        self._dockIslandCheck:SetValue(self._dockedEdge == "Top", true)
    end

    if self._islandVisibleCheck then
        self._islandVisibleCheck:SetValue(self:GetVisible(), true)
    end

    local dockMode = "Float"
    if tracker and type(tracker.GetDockedEdge) == "function" then
        dockMode = tracker:GetDockedEdge() or "Float"
    end

    if self._dockRowLock then
        if isTrackerVisible then
            self._dockRowLock:Unblock()
        else
            self._dockRowLock:Block("Activate the tracker card option")
        end
    end

    if self._dockRow then
        self._dockRow.BackgroundTransparency = if isTrackerVisible then 0.22 else 0.5
    end
    if self._dockRowLabel then
        self._dockRowLabel.TextColor3 = if isTrackerVisible then Colors.Text else Colors.TextDark
        self._dockRowLabel.TextTransparency = if isTrackerVisible then 0 else 0.45
    end

    if self._dockButtons then
        for mode, entry in pairs(self._dockButtons) do
            local active = isTrackerVisible and (mode == dockMode)
            entry.Button.Active = isTrackerVisible
            entry.Button.TextColor3 = if active then Colors.Text else Colors.TextDark
            entry.Button.TextTransparency = if isTrackerVisible then 0 else 0.55
            entry.Button.BackgroundColor3 = if active
                then (Colors.AccentSurface or Colors.Secondary)
                else (Colors.Canvas or Colors.Background)
            entry.Stroke.Color = if active
                then (Colors.AccentBorder or Colors.Accent)
                else Colors.Border
            entry.Stroke.Transparency = if isTrackerVisible then 0.25 else 0.65
        end
    end
end

function DynamicIsland:_BindControlsEvents()
    local function resolveTracker()
        local win = self._window or self._dockedWindow
        if win and type(win.GetTrackerCard) == "function" then
            return win:GetTrackerCard()
        end
        return nil
    end

    table.insert(
        self._connections,
        self._controlsBtn.MouseEnter:Connect(function()
            self._controlsHovered = true
            Tween.Create(self._controlsIcon, { ImageColor3 = Colors.Text }, "Fast")
            if self._controlsBtnStroke then
                Tween.Create(
                    self._controlsBtnStroke,
                    { Color = Colors.AccentBorder or Colors.Border },
                    "Fast"
                )
            end
        end)
    )

    table.insert(
        self._connections,
        self._controlsBtn.MouseLeave:Connect(function()
            self._controlsHovered = false
            local isOpen = self._expanded and self._drawerMode == "Controls"
            Tween.Create(
                self._controlsIcon,
                { ImageColor3 = if isOpen then Colors.Accent else Colors.TextDark },
                "Fast"
            )
            if self._controlsBtnStroke then
                Tween.Create(self._controlsBtnStroke, {
                    Color = if isOpen
                        then (Colors.AccentBorder or Colors.Border)
                        else Colors.Border,
                }, "Fast")
            end
        end)
    )

    table.insert(
        self._connections,
        self._controlsBtn.MouseButton1Click:Connect(function()
            self:ToggleControls()
        end)
    )

    if self._dockButtons then
        for mode, entry in pairs(self._dockButtons) do
            table.insert(
                self._connections,
                entry.Button.MouseButton1Click:Connect(function()
                    local win = self._window or self._dockedWindow
                    local tracker = resolveTracker()
                    if
                        not tracker
                        or (type(tracker.GetVisible) == "function" and not tracker:GetVisible())
                    then
                        return
                    end
                    if mode == "Left" then
                        tracker:DockTo(win, "Left")
                    elseif mode == "Right" then
                        tracker:DockTo(win, "Right")
                    else
                        tracker:Undock()
                    end
                    self:_SyncControlsState()
                end)
            )
        end
    end
end

function DynamicIsland:ShowControls()
    if self._destroyed or not self._island or not self._island.Parent then
        return
    end

    self._sessionId += 1
    local sessionId = self._sessionId
    if self._countdownThread then
        pcall(task.cancel, self._countdownThread)
        self._countdownThread = nil
    end

    self._drawerMode = "Controls"
    if self._statusPanel then
        self._statusPanel.Visible = false
    end
    if self._controlsPanel then
        self._controlsPanel.Visible = true
    end
    self:_SyncControlsState()

    if not self._expanded and self._drawerContent then
        self._drawerContent.Position = UDim2.fromOffset(0, -10)
    end
    self._drawerClip.Visible = true
    self._expanded = true
    self:SetIndicatorState("Active")
    if self._controlsIcon then
        Tween.Create(self._controlsIcon, { ImageColor3 = Colors.Accent }, "Fast")
    end
    if self._controlsBtnStroke then
        Tween.Create(
            self._controlsBtnStroke,
            { Color = Colors.AccentBorder or Colors.Border },
            "Fast"
        )
    end

    task.defer(function()
        if
            self._destroyed
            or self._sessionId ~= sessionId
            or not self._island
            or not self._island.Parent
        then
            return
        end

        local drawerHeight = self:_MeasureDrawerHeight()
        local targetWidth = self:_ResolveWidth()
        local animDuration = self._animationDuration
        local expandInfo =
            TweenInfo.new(animDuration, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out)

        self:_TrackTween(
            self._island,
            expandInfo,
            { Size = UDim2.fromOffset(targetWidth, self._compactHeight + drawerHeight) }
        )
        self:_TrackTween(self._drawerClip, expandInfo, { Size = UDim2.new(1, 0, 0, drawerHeight) })
        self:_SetDrawerVisualState(1, math.min(animDuration, 0.24))
    end)
end

function DynamicIsland:ToggleControls()
    if self._expanded and self._drawerMode == "Controls" then
        self:Collapse()
    else
        self:ShowControls()
    end
end

function DynamicIsland:_SetupInteraction()
    table.insert(
        self._connections,
        self._topButton.MouseEnter:Connect(function()
            self._hovered = true
            self:_TrackTween(
                self._islandStroke,
                TweenInfo.new(0.14, Enum.EasingStyle.Quart, Enum.EasingDirection.Out),
                { Color = Colors.AccentBorder or Colors.Border }
            )
        end)
    )

    table.insert(
        self._connections,
        self._topButton.MouseLeave:Connect(function()
            self._hovered = false
            if not self._dragging then
                self:_TrackTween(
                    self._islandStroke,
                    TweenInfo.new(0.16, Enum.EasingStyle.Quart, Enum.EasingDirection.Out),
                    { Color = Colors.Border }
                )
            end
        end)
    )

    table.insert(
        self._connections,
        self._topButton.InputBegan:Connect(function(input: InputObject)
            if
                input.UserInputType ~= Enum.UserInputType.MouseButton1
                and input.UserInputType ~= Enum.UserInputType.Touch
            then
                return
            end

            local isMouse = input.UserInputType == Enum.UserInputType.MouseButton1
            local dragInputRef = input
            local startPointer = if isMouse
                then Services.UserInputService:GetMouseLocation()
                else Vector2.new(input.Position.X, input.Position.Y)
            local startPos =
                Vector2.new(self._island.Position.X.Offset, self._island.Position.Y.Offset)
            local startDockedEdge = self._dockedEdge
            local startDockedWindow = self._dockedWindow
            local movedPastThreshold = false
            local activeMagneticWindow: any = nil
            local activeMagneticEdge: DockEdge? = nil
            local activeMagneticCaptured = false

            local renderConn: RBXScriptConnection? = nil
            local touchConn: RBXScriptConnection? = nil
            local endConn: RBXScriptConnection? = nil

            local function updateDragPosition(pointer: Vector2)
                if self._destroyed or not self._island or not self._island.Parent then
                    return
                end

                local delta = pointer - startPointer
                if not movedPastThreshold then
                    if not self._draggable or delta.Magnitude <= 5 then
                        return
                    end
                    movedPastThreshold = true
                    self._dragging = true

                    -- Cancel active position tween before live tracking
                    local activePosTween = self._activeTweens[self._island]
                    if activePosTween then
                        activePosTween:Cancel()
                        self._activeTweens[self._island] = nil
                    end
                end

                local rawX = startPos.X + delta.X
                local rawY = startPos.Y + delta.Y

                if
                    startDockedEdge
                    and startDockedWindow
                    and (rawX - startPos.X) ^ 2 + (rawY - startPos.Y) ^ 2 > 18 ^ 2
                then
                    if self._dockedEdge then
                        self:_ClearWindowDockBindings()
                        self._dockedEdge = nil
                        self._dockedWindow = nil
                    end
                elseif self._dockedEdge then
                    -- Hold gently in dock until user pulls past breakaway distance
                    return
                end

                local width = self:_ResolveWidth()
                local height = self:_GetCurrentHeight()
                rawX, rawY = self:_ClampFreePosition(rawX, rawY, width, height)

                local candWin, candEdge, candSlot, candCaptured =
                    self:_EvaluateMagneticZone(rawX, rawY, width)

                activeMagneticWindow = candWin
                activeMagneticEdge = candEdge
                activeMagneticCaptured = candCaptured

                if candWin and type(candWin.SetMagneticGuide) == "function" then
                    candWin:SetMagneticGuide(candEdge, candCaptured)
                end

                local appliedX, appliedY = rawX, rawY
                local renderedW, renderedH = self:_GetRenderedSize(width, height)
                if candCaptured and candSlot then
                    SmartAlign.Hide(self._island)
                    -- Tactile magnetic pull toward Window top dock slot
                    appliedX = math.round(rawX + (candSlot.X - rawX) * 0.35)
                    appliedY = math.round(rawY + (candSlot.Y - rawY) * 0.35)
                else
                    appliedX, appliedY =
                        SmartAlign.Resolve(self._island, rawX, rawY, renderedW, renderedH, {
                            SnapThreshold = 13,
                            EdgeMargin = 16,
                            TopMargin = 12,
                            BottomMargin = 16,
                            UseQuarters = true,
                        })
                end

                self._island.Position = UDim2.fromOffset(appliedX, appliedY)
                if self._island.Size.X.Offset ~= width then
                    self._island.Size = UDim2.fromOffset(width, self._island.Size.Y.Offset)
                end
            end

            local function finishInteraction()
                if renderConn then
                    renderConn:Disconnect()
                    renderConn = nil
                end
                if touchConn then
                    touchConn:Disconnect()
                    touchConn = nil
                end
                if endConn then
                    endConn:Disconnect()
                    endConn = nil
                end

                local wasDragging = self._dragging
                self._dragging = false

                SmartAlign.Hide(self._island)

                if
                    activeMagneticWindow
                    and type(activeMagneticWindow.SetMagneticGuide) == "function"
                then
                    activeMagneticWindow:SetMagneticGuide(nil, false)
                end

                if not self._hovered and self._islandStroke then
                    self:_TrackTween(
                        self._islandStroke,
                        TweenInfo.new(0.16, Enum.EasingStyle.Quart, Enum.EasingDirection.Out),
                        { Color = Colors.Border }
                    )
                end

                if wasDragging then
                    if activeMagneticCaptured and activeMagneticWindow and activeMagneticEdge then
                        self:DockTo(activeMagneticWindow, activeMagneticEdge)
                    else
                        self._hasCustomPosition = true
                    end
                    return
                end

                -- Crisp click feedback & toggle status drawer
                if self._islandScale then
                    local baseScale = self._baseScale or 1
                    self._islandScale.Scale = baseScale * 0.985
                    self:_TrackTween(
                        self._islandScale,
                        TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
                        { Scale = baseScale }
                    )
                end

                if self._expanded then
                    self:Collapse()
                elseif self._lastStatus then
                    self:ShowStatus(self._lastStatus)
                else
                    self:ShowStatus({
                        Title = "Telemetry Status",
                        Metrics = {
                            tostring(self._fps) .. " FPS",
                            tostring(self._pingMs) .. "ms",
                            "Playtime: " .. self:GetFormattedPlaytime(),
                            self._executorName,
                        },
                        Duration = self._defaultDuration,
                        State = "Active",
                    })
                end
            end

            if isMouse then
                renderConn = Services.RunService.RenderStepped:Connect(function()
                    if
                        not Services.UserInputService:IsMouseButtonPressed(
                            Enum.UserInputType.MouseButton1
                        )
                    then
                        finishInteraction()
                        return
                    end
                    updateDragPosition(Services.UserInputService:GetMouseLocation())
                end)
            else
                touchConn = Services.UserInputService.InputChanged:Connect(function(changedInput)
                    if
                        changedInput == dragInputRef
                        and changedInput.UserInputType == Enum.UserInputType.Touch
                    then
                        updateDragPosition(
                            Vector2.new(changedInput.Position.X, changedInput.Position.Y)
                        )
                    end
                end)
            end

            endConn = Services.UserInputService.InputEnded:Connect(function(endedInput)
                if endedInput == dragInputRef then
                    finishInteraction()
                end
            end)
        end)
    )
end

function DynamicIsland:_ClearWindowDockBindings()
    for _, conn in ipairs(self._windowDockConnections) do
        if typeof(conn) == "RBXScriptConnection" then
            conn:Disconnect()
        end
    end
    table.clear(self._windowDockConnections)
end

function DynamicIsland:_SyncToDockedWindow(animated: boolean)
    if self._destroyed or not self._dockedWindow or not self._dockedEdge then
        return
    end

    local targetWin = self._dockedWindow
    local resolvedWidth = self:_ResolveWidth(targetWin)
    local slot = self:_GetSlotPosition(targetWin, self._dockedEdge, resolvedWidth)
    if not slot or not self._island or not self._island.Parent then
        return
    end

    local targetHeight = if self._expanded then self._island.Size.Y.Offset else self._compactHeight
    if animated then
        local snapInfo = TweenInfo.new(0.24, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
        self:_TrackTween(self._island, snapInfo, {
            Position = UDim2.fromOffset(slot.X, slot.Y),
            Size = UDim2.fromOffset(resolvedWidth, targetHeight),
        })
    else
        self._island.Position = UDim2.fromOffset(slot.X, slot.Y)
        if self._island.Size.X.Offset ~= resolvedWidth then
            self._island.Size = UDim2.fromOffset(resolvedWidth, targetHeight)
        end
    end
end

function DynamicIsland:ReturnToTopCenter(animated: boolean?)
    self:Undock()
    self._hasCustomPosition = false
    if self._destroyed or not self._island or not self._island.Parent then
        return
    end

    local resolvedWidth = self:_ResolveWidth()
    local defX, defY = self:_GetDefaultPosition(resolvedWidth)
    local targetHeight = if self._expanded then self._island.Size.Y.Offset else self._compactHeight

    if animated ~= false then
        local returnInfo =
            TweenInfo.new(0.36, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out)
        self:_TrackTween(self._island, returnInfo, {
            Position = UDim2.fromOffset(defX, defY),
            Size = UDim2.fromOffset(resolvedWidth, targetHeight),
        })
    else
        self._island.Position = UDim2.fromOffset(defX, defY)
        self._island.Size = UDim2.fromOffset(resolvedWidth, targetHeight)
    end
end

function DynamicIsland:DockTo(targetWindow: any?, _edge: DockEdge?, instant: boolean?)
    local win = targetWindow or self._window
    local resolvedEdge: DockEdge = "Top"
    if not win or not win._container or not win._container.Parent then
        return false
    end

    self:_ClearWindowDockBindings()
    self._dockedWindow = win
    self._dockedEdge = resolvedEdge
    self._hasCustomPosition = true

    local container = win._container
    local syncImmediate = function()
        if not self._dragging and self._dockedWindow == win then
            self:_SyncToDockedWindow(false)
        end
    end

    local handleWindowHidden = function(isHidden: boolean)
        if isHidden and self._dockedWindow == win then
            self:ReturnToTopCenter(true)
        end
    end

    table.insert(
        self._windowDockConnections,
        container:GetPropertyChangedSignal("Position"):Connect(syncImmediate)
    )
    table.insert(
        self._windowDockConnections,
        container:GetPropertyChangedSignal("Size"):Connect(syncImmediate)
    )
    table.insert(
        self._windowDockConnections,
        container:GetPropertyChangedSignal("Visible"):Connect(function()
            if not container.Visible then
                handleWindowHidden(true)
            end
        end)
    )

    if type(win.GetMinimizedSignal) == "function" then
        local sig = win:GetMinimizedSignal()
        if sig then
            table.insert(
                self._windowDockConnections,
                sig:Connect(function(minimized: boolean)
                    if minimized then
                        handleWindowHidden(true)
                    end
                end)
            )
        end
    end

    self:_SyncToDockedWindow(not instant)
    return true
end

function DynamicIsland:Undock()
    local prevWin = self._dockedWindow
    self:_ClearWindowDockBindings()
    self._dockedWindow = nil
    self._dockedEdge = nil
    if prevWin and type(prevWin.SetMagneticGuide) == "function" then
        prevWin:SetMagneticGuide(nil, false)
    end
end

function DynamicIsland:GetDockedEdge(): DockEdge?
    return self._dockedEdge
end

function DynamicIsland:GetPlaytime(): number
    return math.max(0, self._playtimeOffset + (os.clock() - self._playtimeStartedAt))
end

function DynamicIsland:GetFormattedPlaytime(): string
    if self._playtimeOverride ~= nil then
        return self._playtimeOverride
    end
    return formatPlaytime(self:GetPlaytime())
end

function DynamicIsland:_StartTelemetry()
    local frameCount = 0
    local accumulated = 0
    local interval = IslandDefaults.TelemetryInterval or 0.5

    table.insert(
        self._connections,
        Services.RunService.RenderStepped:Connect(function(dt)
            if self._destroyed then
                return
            end
            frameCount += 1
            accumulated += dt
            if accumulated >= interval then
                if self._autoTelemetry and self._fpsOverride == nil then
                    self._fps = math.max(1, math.round(frameCount / accumulated))
                end
                if self._autoTelemetry and self._pingOverride == nil then
                    self._pingMs = readPingMs()
                end
                frameCount = 0
                accumulated = 0

                if self._fpsLabel and self._fpsLabel.Parent and self._fpsOverride == nil then
                    self._fpsLabel.Text = tostring(self._fps) .. " FPS"
                end
                if self._pingLabel and self._pingLabel.Parent and self._pingOverride == nil then
                    self._pingLabel.Text = tostring(self._pingMs) .. "ms"
                end
                if
                    self._playtimeLabel
                    and self._playtimeLabel.Parent
                    and self._playtimeOverride == nil
                then
                    self._playtimeLabel.Text = formatPlaytimeChip(self:GetPlaytime())
                end
                if
                    self._showTime
                    and self._timeLabel
                    and self._timeLabel.Parent
                    and self._timeOverride == nil
                then
                    self._timeLabel.Text = readLocalTime(self._timeFormat)
                end
            end
        end)
    )
end

function DynamicIsland:_BindTheme()
    if type(Colors.OnThemeChanged) == "function" then
        self._themeConnection = Colors:OnThemeChanged(function()
            self:ApplyTheme()
        end)
    end
end

function DynamicIsland:_ResolveIndicatorColor(stateOrColor: (StatusState | Color3)?): Color3
    if typeof(stateOrColor) == "Color3" then
        return stateOrColor
    end

    if stateOrColor == "Active" or stateOrColor == "Working" or stateOrColor == "Success" then
        return Colors.Accent
    elseif stateOrColor == "Warning" then
        return Colors.Link or Colors.Accent
    end

    return Colors.TextDark
end

function DynamicIsland:_UpdateIndicatorPulse(stateOrColor: (StatusState | Color3)?)
    if self._pulseTween then
        self._pulseTween:Cancel()
        self._pulseTween = nil
    end

    if not self._indicatorDot or not self._indicatorDot.Parent then
        return
    end

    self._indicatorDot.BackgroundTransparency = 0
    local shouldPulse = stateOrColor == "Active"
        or stateOrColor == "Working"
        or typeof(stateOrColor) == "Color3"
    if not shouldPulse then
        return
    end

    local pulseInfo =
        TweenInfo.new(0.85, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)
    local ok, tween = pcall(function()
        return Services.TweenService:Create(
            self._indicatorDot,
            pulseInfo,
            { BackgroundTransparency = 0.48 }
        )
    end)
    if ok and tween then
        self._pulseTween = tween
        tween:Play()
    end
end

function DynamicIsland:ApplyTheme()
    if self._destroyed or not self._island or not self._island.Parent then
        return
    end

    self._island.BackgroundColor3 = Colors.Background
    self._islandStroke.Color = if self._hovered
        then (Colors.AccentBorder or Colors.Border)
        else Colors.Border

    self._iconTile.BackgroundColor3 = Colors.Secondary
    self._iconStroke.Color = Colors.Border
    self._indicatorCutout.BackgroundColor3 = Colors.Background
    self._indicatorDot.BackgroundColor3 = self:_ResolveIndicatorColor(self._indicatorState)

    self._titleLabel.TextColor3 = Colors.Text
    self._timeLabel.TextColor3 = Colors.Text
    self._barDivider1.BackgroundColor3 = Colors.Border
    self._barDivider2.BackgroundColor3 = Colors.Border
    self._drawerDivider.BackgroundColor3 = Colors.Border

    self._fpsChip.BackgroundColor3 = Colors.Secondary
    self._fpsChipStroke.Color = Colors.Border
    self._fpsLabel.TextColor3 = Colors.Text

    self._pingChip.BackgroundColor3 = Colors.Secondary
    self._pingChipStroke.Color = Colors.Border
    self._pingLabel.TextColor3 = Colors.TextDark

    self._playtimeChip.BackgroundColor3 = Colors.Secondary
    self._playtimeChipStroke.Color = Colors.Border
    self._playtimeLabel.TextColor3 = Colors.TextDark

    self._drawerTitle.TextColor3 = Colors.Text
    self._drawerDetails.TextColor3 = Colors.TextDark
    self._countdownBadge.BackgroundColor3 = Colors.Secondary
    self._countdownStroke.Color = Colors.Border
    self._countdownLabel.TextColor3 = Colors.Text
    self._countdownRingStroke.Color = Colors.TextDark
    self._countdownRingDot.BackgroundColor3 = Colors.Accent
    self._metricsGlyphStroke.Color = Colors.TextDark
    self._metricsGlyphDot.BackgroundColor3 = Colors.Accent

    if self._controlsBtn then
        local isOpen = self._expanded and self._drawerMode == "Controls"
        if self._controlsIcon then
            self._controlsIcon.ImageColor3 = if isOpen
                then Colors.Accent
                elseif self._controlsHovered then Colors.Text
                else Colors.TextDark
        end
    end
    if self._controlsHeaderTitle then
        self._controlsHeaderTitle.TextColor3 = Colors.Text
    end
    if self._dockRow then
        self._dockRow.BackgroundColor3 = Colors.Secondary
        if self._dockRowStroke then
            self._dockRowStroke.Color = Colors.Border
        end
        if self._dockRowLabel then
            self._dockRowLabel.TextColor3 = Colors.Text
        end
        if self._dockRowLock then
            if self._dockRowLock._blocker then
                self._dockRowLock._blocker.BackgroundColor3 = Colors.Background
            end
            if self._dockRowLock._blockerLabel then
                self._dockRowLock._blockerLabel.TextColor3 = Colors.Text
            end
        end
    end
    if self._expanded and self._drawerMode == "Controls" then
        self:_SyncControlsState()
    end
end

function DynamicIsland:_SetDrawerVisualState(visibleFactor: number, duration: number)
    local isShowing = visibleFactor > 0
    local info = TweenInfo.new(duration, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)

    local targetBgAlpha = if isShowing then 0.04 else 1
    local targetStrokeAlpha = if isShowing then 0.15 else 1
    local targetAlpha = if isShowing then 0 else 1

    self:_TrackTween(self._drawerDivider, info, { BackgroundTransparency = targetAlpha })
    self:_TrackTween(self._drawerTitle, info, { TextTransparency = targetAlpha })
    self:_TrackTween(self._drawerDetails, info, { TextTransparency = targetAlpha })
    self:_TrackTween(self._countdownBadge, info, { BackgroundTransparency = targetBgAlpha })
    self:_TrackTween(self._countdownStroke, info, { Transparency = targetStrokeAlpha })
    self:_TrackTween(self._countdownLabel, info, { TextTransparency = targetAlpha })
    self:_TrackTween(
        self._countdownRingStroke,
        info,
        { Transparency = if isShowing then 0.1 else 1 }
    )
    self:_TrackTween(self._countdownRingDot, info, { BackgroundTransparency = targetAlpha })
    self:_TrackTween(
        self._metricsGlyphStroke,
        info,
        { Transparency = if isShowing then 0.1 else 1 }
    )
    self:_TrackTween(self._metricsGlyphDot, info, { BackgroundTransparency = targetAlpha })

    if self._drawerContent and self._drawerContent.Parent then
        self:_TrackTween(
            self._drawerContent,
            info,
            { Position = UDim2.fromOffset(0, if isShowing then 1 else -8) }
        )
    end
    if self._countdownScale and self._countdownScale.Parent and isShowing then
        self._countdownScale.Scale = 0.88
        self:_TrackTween(
            self._countdownScale,
            TweenInfo.new(math.max(0.18, duration), Enum.EasingStyle.Back, Enum.EasingDirection.Out),
            { Scale = 1 }
        )
    end
end

function DynamicIsland:_MeasureDrawerHeight(): number
    local topPad = IslandSizes.DrawerTopPadding or 10
    local bottomPad = IslandSizes.DrawerBottomPadding or 12
    if self._drawerMode == "Controls" then
        local btnH = Sizes.Button.Height or 40
        local minControlsH = 20 + 8 + btnH + 8 + btnH + 8 + 34
        local panelH = if self._controlsPanel and self._controlsPanel.Parent
            then self._controlsPanel.AbsoluteSize.Y
            else 0
        return math.ceil(math.max(panelH, minControlsH)) + topPad + bottomPad + 2
    end
    local contentY = if self._drawerLayout then self._drawerLayout.AbsoluteContentSize.Y else 0
    if contentY <= 0 then
        return 64
    end
    return math.max(58, math.ceil(contentY) + topPad + bottomPad + 1)
end

function DynamicIsland:_StartCountdownLoop(sessionId: number, duration: number)
    if self._countdownThread then
        pcall(task.cancel, self._countdownThread)
        self._countdownThread = nil
    end

    if self._sticky then
        if self._countdownBadge then
            self._countdownBadge.Visible = false
        end
        return
    end

    local totalSeconds = math.max(1, math.ceil(duration))
    if self._countdownBadge then
        self._countdownBadge.Visible = true
    end
    if self._countdownLabel and self._countdownLabel.Parent then
        self._countdownLabel.Text = tostring(totalSeconds) .. "s"
    end

    self._countdownThread = task.spawn(function()
        local startedAt = os.clock()
        for remaining = totalSeconds - 1, 1, -1 do
            local targetElapsed = duration - remaining
            local waitTime = math.max(0, targetElapsed - (os.clock() - startedAt))
            if waitTime > 0 then
                task.wait(waitTime)
            end
            if self._destroyed or self._sessionId ~= sessionId or self._sticky then
                return
            end
            if self._countdownLabel and self._countdownLabel.Parent then
                self._countdownLabel.Text = tostring(remaining) .. "s"
            end
        end

        local finalWait = math.max(0, duration - (os.clock() - startedAt))
        if finalWait > 0 then
            task.wait(finalWait)
        end
        if self._destroyed or self._sessionId ~= sessionId or self._sticky then
            return
        end
        self:Collapse()
    end)
end

function DynamicIsland:ShowStatus(statusConfig: StatusConfig)
    if self._destroyed or not self._island or not self._island.Parent then
        return
    end

    local status = statusConfig or {}
    self._lastStatus = status
    self._sessionId += 1
    local sessionId = self._sessionId

    self._drawerMode = "Status"
    if self._controlsPanel then
        self._controlsPanel.Visible = false
    end
    if self._statusPanel then
        self._statusPanel.Visible = true
    end
    if self._controlsIcon then
        self._controlsIcon.ImageColor3 = if self._controlsHovered
            then Colors.Text
            else Colors.TextDark
    end
    if self._controlsBtnStroke then
        self._controlsBtnStroke.Color = Colors.Border
    end

    if status.Sticky ~= nil then
        self._sticky = status.Sticky == true
    end

    local title = status.Title or "Status Update"
    local details = formatMetricsText(status)
    local duration = if status.Duration ~= nil
        then math.max(0.5, status.Duration)
        else self._defaultDuration

    local wasCollapsed = not self._expanded
    self._drawerTitle.Text = title
    self._drawerDetails.Text = details

    self:SetIndicatorState(status.IndicatorColor or status.State or "Active")

    if wasCollapsed and self._drawerContent then
        self._drawerContent.Position = UDim2.fromOffset(0, -10)
    end
    self._drawerClip.Visible = true
    self._expanded = true

    -- Defer 1 tick after text update so AutomaticSize.Y resolves wrapped counter height cleanly.
    task.defer(function()
        if
            self._destroyed
            or self._sessionId ~= sessionId
            or not self._island
            or not self._island.Parent
        then
            return
        end

        local drawerHeight = self:_MeasureDrawerHeight()
        local targetWidth = self:_ResolveWidth()
        local animDuration = self._animationDuration
        local expandInfo =
            TweenInfo.new(animDuration, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out)

        self:_TrackTween(
            self._island,
            expandInfo,
            { Size = UDim2.fromOffset(targetWidth, self._compactHeight + drawerHeight) }
        )
        self:_TrackTween(self._drawerClip, expandInfo, { Size = UDim2.new(1, 0, 0, drawerHeight) })
        self:_SetDrawerVisualState(1, math.min(animDuration, 0.24))
    end)

    self:_StartCountdownLoop(sessionId, duration)
end

function DynamicIsland:SetStatus(statusConfig: StatusConfig)
    self:ShowStatus(statusConfig)
end

function DynamicIsland:Collapse()
    if self._destroyed or not self._island or not self._island.Parent then
        return
    end

    self._sessionId += 1
    local sessionId = self._sessionId

    if self._countdownThread then
        pcall(task.cancel, self._countdownThread)
        self._countdownThread = nil
    end

    self._expanded = false
    self._drawerMode = "Status"
    self:SetIndicatorState("Idle")
    if self._controlsIcon then
        Tween.Create(
            self._controlsIcon,
            { ImageColor3 = if self._controlsHovered then Colors.Text else Colors.TextDark },
            "Fast"
        )
    end
    if self._controlsBtnStroke then
        Tween.Create(self._controlsBtnStroke, { Color = Colors.Border }, "Fast")
    end

    local animDuration = self._animationDuration
    self:_SetDrawerVisualState(0, math.min(0.18, animDuration * 0.6))

    local collapseInfo =
        TweenInfo.new(animDuration, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)
    local targetWidth = self:_ResolveWidth()

    self:_TrackTween(
        self._island,
        collapseInfo,
        { Size = UDim2.fromOffset(targetWidth, self._compactHeight) }
    )
    self:_TrackTween(self._drawerClip, collapseInfo, { Size = UDim2.new(1, 0, 0, 0) })

    task.delay(animDuration, function()
        if not self._destroyed and self._sessionId == sessionId and not self._expanded then
            if self._drawerClip and self._drawerClip.Parent then
                self._drawerClip.Visible = false
            end
        end
    end)
end

-- ── Mutable Field Setters (All Fields Configurable at Runtime) ─────────────────

function DynamicIsland:SetTitle(title: string)
    self._title = tostring(title or "")
    if self._titleLabel and self._titleLabel.Parent then
        self._titleLabel.Text = self._title
    end
end

function DynamicIsland:SetIcon(icon: (string | number)?)
    self._icon = icon
    if self._iconImage and self._iconImage.Parent then
        Create.ApplyIcon(self._iconImage, icon, "rbxassetid://94586681223401")
    end
end

function DynamicIsland:SetExecutor(name: string)
    self._executorName = tostring(name or "")
    if self._execLabel and self._execLabel.Parent then
        self._execLabel.Text = self._executorName
    end
end

function DynamicIsland:SetCustomChip(text: string?)
    local resolved = if text and text ~= "" then text else detectExecutorName()
    self:SetExecutor(resolved)
end

function DynamicIsland:SetFps(valueOrText: (number | string)?)
    self._fpsOverride = valueOrText
    if not self._fpsLabel or not self._fpsLabel.Parent then
        return
    end
    if type(valueOrText) == "number" then
        self._fps = math.round(valueOrText)
        self._fpsLabel.Text = tostring(self._fps) .. " FPS"
    elseif type(valueOrText) == "string" then
        self._fpsLabel.Text = valueOrText
    else
        self._fpsLabel.Text = tostring(self._fps) .. " FPS"
    end
end

function DynamicIsland:SetPing(valueOrText: (number | string)?)
    self._pingOverride = valueOrText
    if not self._pingLabel or not self._pingLabel.Parent then
        return
    end
    if type(valueOrText) == "number" then
        self._pingMs = math.max(0, math.round(valueOrText))
        self._pingLabel.Text = tostring(self._pingMs) .. "ms"
    elseif type(valueOrText) == "string" then
        self._pingLabel.Text = valueOrText
    else
        self._pingLabel.Text = tostring(readPingMs()) .. "ms"
    end
end

function DynamicIsland:SetPlaytime(secondsOrText: (number | string)?)
    if type(secondsOrText) == "string" then
        self._playtimeOverride = secondsOrText
        if self._playtimeLabel and self._playtimeLabel.Parent then
            self._playtimeLabel.Text = secondsOrText
        end
        return
    end

    self._playtimeOverride = nil
    if type(secondsOrText) == "number" then
        self._playtimeOffset = math.max(0, secondsOrText)
        self._playtimeStartedAt = os.clock()
    end

    if self._playtimeLabel and self._playtimeLabel.Parent then
        self._playtimeLabel.Text = formatPlaytimeChip(self:GetPlaytime())
    end
end

function DynamicIsland:ResetPlaytime()
    self:SetPlaytime(0)
end

function DynamicIsland:SetShowFps(visible: boolean)
    self._showFps = visible == true
    if self._fpsChip and self._fpsChip.Parent then
        self._fpsChip.Visible = self._showFps
    end
end

function DynamicIsland:SetShowPing(visible: boolean)
    self._showPing = visible == true
    if self._pingChip and self._pingChip.Parent then
        self._pingChip.Visible = self._showPing
    end
end

function DynamicIsland:SetShowPlaytime(visible: boolean)
    self._showPlaytime = visible == true
    if self._playtimeChip and self._playtimeChip.Parent then
        self._playtimeChip.Visible = self._showPlaytime
    end
end

function DynamicIsland:SetShowExecutor(visible: boolean)
    self._showExecutor = visible == true
    if self._execChip and self._execChip.Parent then
        self._execChip.Visible = self._showExecutor
    end
end

function DynamicIsland:SetAutoTelemetry(enabled: boolean)
    self._autoTelemetry = enabled == true
end

function DynamicIsland:SetShowTime(visible: boolean)
    self._showTime = visible == true
    if self._barDivider2 and self._barDivider2.Parent then
        self._barDivider2.Visible = self._showTime
    end
    if self._timeLabel and self._timeLabel.Parent then
        self._timeLabel.Visible = self._showTime
    end
end

function DynamicIsland:SetTimeFormat(formatPattern: string?)
    self._timeFormat = formatPattern
    if self._timeOverride == nil and self._timeLabel and self._timeLabel.Parent then
        self._timeLabel.Text = readLocalTime(self._timeFormat)
    end
end

function DynamicIsland:SetTimeText(overrideText: string?)
    self._timeOverride = overrideText
    if self._timeLabel and self._timeLabel.Parent then
        self._timeLabel.Text = overrideText or readLocalTime(self._timeFormat)
    end
end

function DynamicIsland:SetDuration(seconds: number)
    self._defaultDuration = math.max(0.5, tonumber(seconds) or 4)
end

function DynamicIsland:SetRemainingTime(seconds: number)
    local remaining = math.max(0.5, tonumber(seconds) or self._defaultDuration)
    if not self._expanded then
        if self._lastStatus then
            local nextStatus = table.clone(self._lastStatus)
            nextStatus.Duration = remaining
            nextStatus.Sticky = false
            self:ShowStatus(nextStatus)
        end
        return
    end

    self._sticky = false
    self._sessionId += 1
    self:_StartCountdownLoop(self._sessionId, remaining)
end

function DynamicIsland:SetSticky(sticky: boolean)
    self._sticky = sticky == true
    if not self._expanded then
        return
    end

    if self._sticky then
        if self._countdownThread then
            pcall(task.cancel, self._countdownThread)
            self._countdownThread = nil
        end
        if self._countdownBadge then
            self._countdownBadge.Visible = false
        end
    else
        self:SetRemainingTime(self._defaultDuration)
    end
end

function DynamicIsland:SetAnimationDuration(seconds: number)
    self._animationDuration = math.max(0.05, tonumber(seconds) or 0.30)
end

function DynamicIsland:SetStatusTitle(title: string)
    if self._drawerTitle and self._drawerTitle.Parent then
        self._drawerTitle.Text = tostring(title or "")
    end
    if self._lastStatus then
        self._lastStatus.Title = title
    end
end

function DynamicIsland:SetStatusDetails(detailsOrStatus: string | StatusConfig)
    local text = if type(detailsOrStatus) == "table"
        then formatMetricsText(detailsOrStatus)
        else tostring(detailsOrStatus or "")
    if self._drawerDetails and self._drawerDetails.Parent then
        self._drawerDetails.Text = text
    end
    if self._lastStatus then
        self._lastStatus.Details = text
    end
    if self._expanded and self._island and self._island.Parent then
        local sessionId = self._sessionId
        task.defer(function()
            if self._destroyed or not self._expanded or self._sessionId ~= sessionId then
                return
            end
            local drawerHeight = self:_MeasureDrawerHeight()
            local targetWidth = self:_ResolveWidth()
            self:_TrackTween(
                self._island,
                TweenInfo.new(0.18, Enum.EasingStyle.Quart, Enum.EasingDirection.Out),
                { Size = UDim2.fromOffset(targetWidth, self._compactHeight + drawerHeight) }
            )
            self:_TrackTween(
                self._drawerClip,
                TweenInfo.new(0.18, Enum.EasingStyle.Quart, Enum.EasingDirection.Out),
                { Size = UDim2.new(1, 0, 0, drawerHeight) }
            )
        end)
    end
end

function DynamicIsland:SetIndicatorState(stateOrColor: StatusState | Color3)
    self._indicatorState = stateOrColor
    if self._indicatorDot and self._indicatorDot.Parent then
        self:_TrackTween(
            self._indicatorDot,
            TweenInfo.new(0.18, Enum.EasingStyle.Quart, Enum.EasingDirection.Out),
            { BackgroundColor3 = self:_ResolveIndicatorColor(stateOrColor) }
        )
        self:_UpdateIndicatorPulse(stateOrColor)
    end
end

function DynamicIsland:SetWidth(width: number)
    self._baseWidth = math.max(IslandSizes.MinWidth or 320, tonumber(width) or 480)
    if self._island and self._island.Parent then
        local resolvedWidth = self:_ResolveWidth()
        local currentH = if self._expanded then self._island.Size.Y.Offset else self._compactHeight
        self._island.Size = UDim2.fromOffset(resolvedWidth, currentH)
        if self._dockedWindow and self._dockedEdge then
            self:_SyncToDockedWindow(false)
        elseif not self._hasCustomPosition then
            local defX, defY = self:_GetDefaultPosition(resolvedWidth)
            self._island.Position = UDim2.fromOffset(defX, defY)
        end
    end
end

function DynamicIsland:SetCompactHeight(height: number)
    self._compactHeight = math.max(36, tonumber(height) or 46)
    if self._topBar and self._topBar.Parent then
        self._topBar.Size = UDim2.new(1, 0, 0, self._compactHeight)
    end
    if self._drawerClip and self._drawerClip.Parent then
        self._drawerClip.Position = UDim2.fromOffset(0, self._compactHeight)
    end
    if self._island and self._island.Parent and not self._expanded then
        self._island.Size = UDim2.fromOffset(self._island.Size.X.Offset, self._compactHeight)
    end
    if self._dockedWindow and self._dockedEdge then
        self:_SyncToDockedWindow(false)
    end
end

function DynamicIsland:SetCornerRadius(radius: number)
    self._cornerRadius = math.max(0, tonumber(radius) or 14)
    if self._corner and self._corner.Parent then
        self._corner.CornerRadius = UDim.new(0, self._cornerRadius)
    end
end

function DynamicIsland:SetPosition(position: UDim2)
    self:Undock()
    self._hasCustomPosition = true
    self._explicitPosition = position
    if self._island and self._island.Parent then
        self._island.Position = position
    end
end

function DynamicIsland:SetDraggable(enabled: boolean)
    self._draggable = enabled == true
end

function DynamicIsland:SetMagneticDocking(enabled: boolean)
    self._magneticDocking = enabled == true
    if not self._magneticDocking and self._dockedWindow then
        self:Undock()
    end
end

function DynamicIsland:SetMagneticGap(gap: number)
    self._magneticGap = tonumber(gap) or 6
    if self._dockedWindow and self._dockedEdge then
        self:_SyncToDockedWindow(true)
    end
end

function DynamicIsland:SetWindow(window: any)
    self._window = window
end

function DynamicIsland:SetVisible(visible: boolean)
    local isVisible = visible == true
    if self._island and self._island.Parent then
        self._island.Visible = isVisible
    end
    if self._islandVisibleCheck then
        self._islandVisibleCheck:SetValue(isVisible, true)
    end
    local win = self._window or self._dockedWindow
    if win then
        win._dynamicIslandVisible = isVisible
        if win._dynamicIslandToggle and type(win._dynamicIslandToggle.SetValue) == "function" then
            win._dynamicIslandToggle:SetValue(isVisible, true)
        end
    end
end

function DynamicIsland:GetVisible(): boolean
    return self._island ~= nil and self._island.Visible == true
end

function DynamicIsland:Configure(updates: DynamicIslandConfig)
    if type(updates) ~= "table" then
        return
    end
    if updates.Title ~= nil then
        self:SetTitle(updates.Title)
    end
    if updates.Icon ~= nil then
        self:SetIcon(updates.Icon)
    end
    if updates.Executor ~= nil then
        self:SetExecutor(updates.Executor)
    end
    if updates.CustomChip ~= nil then
        self:SetCustomChip(updates.CustomChip)
    end
    if updates.Fps ~= nil then
        self:SetFps(updates.Fps)
    end
    if updates.Ping ~= nil then
        self:SetPing(updates.Ping)
    end
    if updates.Playtime ~= nil then
        self:SetPlaytime(updates.Playtime)
    elseif updates.PlaytimeOffset ~= nil then
        self:SetPlaytime(updates.PlaytimeOffset)
    end
    if updates.ShowFps ~= nil then
        self:SetShowFps(updates.ShowFps)
    end
    if updates.ShowPing ~= nil then
        self:SetShowPing(updates.ShowPing)
    end
    if updates.ShowPlaytime ~= nil then
        self:SetShowPlaytime(updates.ShowPlaytime)
    end
    if updates.ShowExecutor ~= nil then
        self:SetShowExecutor(updates.ShowExecutor)
    end
    if updates.AutoTelemetry ~= nil then
        self:SetAutoTelemetry(updates.AutoTelemetry)
    end
    if updates.ShowTime ~= nil then
        self:SetShowTime(updates.ShowTime)
    end
    if updates.TimeFormat ~= nil then
        self:SetTimeFormat(updates.TimeFormat)
    end
    if updates.TimeText ~= nil then
        self:SetTimeText(updates.TimeText)
    end
    if updates.Duration ~= nil then
        self:SetDuration(updates.Duration)
    end
    if updates.AnimationDuration ~= nil then
        self:SetAnimationDuration(updates.AnimationDuration)
    end
    if updates.Sticky ~= nil then
        self:SetSticky(updates.Sticky)
    end
    if updates.IndicatorState ~= nil then
        self:SetIndicatorState(updates.IndicatorState)
    end
    if updates.Width ~= nil then
        self:SetWidth(updates.Width)
    end
    if updates.CompactHeight ~= nil then
        self:SetCompactHeight(updates.CompactHeight)
    end
    if updates.CornerRadius ~= nil then
        self:SetCornerRadius(updates.CornerRadius)
    end
    if updates.Position ~= nil then
        self:SetPosition(updates.Position)
    end
    if updates.Draggable ~= nil then
        self:SetDraggable(updates.Draggable)
    end
    if updates.MagneticDocking ~= nil then
        self:SetMagneticDocking(updates.MagneticDocking)
    end
    if updates.MagneticGap ~= nil then
        self:SetMagneticGap(updates.MagneticGap)
    end
    if updates.Window ~= nil then
        self:SetWindow(updates.Window)
    end
    if updates.DockEdge ~= nil then
        self:DockTo(updates.Window or self._window, updates.DockEdge)
    end
    if updates.Visible ~= nil then
        self:SetVisible(updates.Visible)
    end
end

function DynamicIsland:IsExpanded(): boolean
    return self._expanded == true
end

function DynamicIsland:Destroy()
    if self._destroyed then
        return
    end

    self._destroyed = true
    self._sessionId += 1

    if self._countdownThread then
        pcall(task.cancel, self._countdownThread)
        self._countdownThread = nil
    end

    if self._trackerCheck and self._trackerCheck.Destroy then
        self._trackerCheck:Destroy()
        self._trackerCheck = nil
    end
    if self._dockIslandCheck and self._dockIslandCheck.Destroy then
        self._dockIslandCheck:Destroy()
        self._dockIslandCheck = nil
    end

    if self._pulseTween then
        self._pulseTween:Cancel()
        self._pulseTween = nil
    end

    self:_ClearWindowDockBindings()

    for _, tween in pairs(self._activeTweens) do
        tween:Cancel()
    end
    table.clear(self._activeTweens)

    for _, connection in ipairs(self._connections) do
        if typeof(connection) == "RBXScriptConnection" then
            connection:Disconnect()
        end
    end
    table.clear(self._connections)

    if self._themeConnection and type(self._themeConnection.Disconnect) == "function" then
        self._themeConnection:Disconnect()
        self._themeConnection = nil
    end

    if self._dockedWindow and type(self._dockedWindow.SetMagneticGuide) == "function" then
        pcall(function()
            self._dockedWindow:SetMagneticGuide(nil, false)
        end)
    end

    if self._island and self._island.Parent then
        self._island:Destroy()
    end

    if self._ownsScreenGui and self._ownedScreenGui then
        SmartAlign.Cleanup(self._ownedScreenGui)
        if self._ownedScreenGui.Parent then
            self._ownedScreenGui:Destroy()
        end
    end
end

return DynamicIsland
