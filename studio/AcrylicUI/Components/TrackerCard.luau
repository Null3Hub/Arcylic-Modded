--[[
    AcrylicUI - External Tracker Card Component

    Standalone monochrome 3-band telemetry tracker HUD inheriting Window surface,
    corner radius, 1px hairline stroke, shadow, smart alignment guides, and reactive theme tokens:
      - Draggable anywhere on screen + magnetic Left/Right window docking
      - Header Bar: Rounded icon box, title, subtitle, compact status pill (no side controls)
      - 2x2 Stat Grid: 4 equal mini cards with ambient bottom backlight UIGradient + trend lines
      - Footer Bar: Thin hairline divider + 3 aligned status readouts
]]

local Create = require(script.Parent.Parent.Utils.Create)
local Services = require(script.Parent.Parent.Utils.Services)
local RandomString = require(script.Parent.Parent.Utils.RandomString)
local SmartAlign = require(script.Parent.Parent.Utils.SmartAlign)
local Colors = require(script.Parent.Parent.Constants.Colors)
local Sizes = require(script.Parent.Parent.Constants.Sizes)
local Fonts = require(script.Parent.Parent.Constants.Fonts)
local Icons = require(script.Parent.Parent.Constants.Icons)
local Layers = require(script.Parent.Parent.Constants.Layers)

local TrackerCard = {}
TrackerCard.__index = TrackerCard

local TrackerSizes = Sizes.TrackerCard or {}
local TrackerLayers = Layers.TrackerCard or {}
local WindowChromeSizes = Sizes.WindowChrome or {}

export type TrackerDockEdge = "Left" | "Right"

export type TrackerMetricConfig = {
    Label: string?,
    Value: (string | number)?,
    Trend: string?,
    TrendPrefix: string?,
}

export type TrackerFooterConfig = {
    Left: string?,
    Center: string?,
    Right: string?,
    Uptime: string?,
    Inventory: string?,
    Status: string?,
}

export type TrackerCardConfig = {
    Title: string?,
    Subtitle: string?,
    Icon: (string | number)?,
    StatusText: string?,
    StatusState: (string | Color3)?,
    Metrics: { TrackerMetricConfig }?,
    Footer: TrackerFooterConfig?,
    UptimeText: string?,
    InventoryText: string?,
    RightFooterText: string?,
    Width: number?,
    CornerRadius: number?,
    Position: UDim2?,
    Draggable: boolean?,
    MagneticDocking: boolean?,
    MagneticGap: number?,
    DockEdge: TrackerDockEdge?,
    Visible: boolean?,
    Parent: Instance?,
    Window: any?,
}

local DEFAULT_METRICS: { TrackerMetricConfig } = {
    { Label = "Farm Rate", Value = "14.2k/h", Trend = "+2.4k vs avg", TrendPrefix = "↗ " },
    { Label = "EXP Gained", Value = "3.82M", Trend = "+18% 2x Multiplier", TrendPrefix = "↗ " },
    { Label = "Ping / Latency", Value = "18ms", Trend = "Stable", TrendPrefix = "• " },
    { Label = "Total Items", Value = "4,528", Trend = "+842 this session", TrendPrefix = "↗ " },
}

local function escapeRichText(str: string): string
    return (str:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;"))
end

local function colorToHex(color: Color3): string
    return string.format(
        "#%02X%02X%02X",
        math.clamp(math.round(color.R * 255), 0, 255),
        math.clamp(math.round(color.G * 255), 0, 255),
        math.clamp(math.round(color.B * 255), 0, 255)
    )
end

local function formatFooterRichText(raw: string): (string, boolean)
    local label, value = raw:match("^([^:]+:)%s*(.+)$")
    if label and value then
        local mutedHex = colorToHex(Colors.TextDark or Color3.fromRGB(115, 115, 115))
        local brightHex = colorToHex(Colors.Text or Color3.fromRGB(255, 255, 255))
        return string.format(
            '<font color="%s">%s </font><font color="%s">%s</font>',
            mutedHex,
            escapeRichText(label),
            brightHex,
            escapeRichText(value)
        ),
            true
    end
    return raw, false
end

local function normalizeSideDockEdge(edge: any): TrackerDockEdge?
    if type(edge) ~= "string" then
        return nil
    end
    local lower = string.lower(edge)
    if lower == "left" then
        return "Left"
    elseif lower == "right" then
        return "Right"
    end
    return nil
end

local function buildAmbientBacklight(miniCard: Frame, baseZ: number): (Frame, Frame)
    local verticalBacklight = Create.Instance("Frame", {
        Name = "SurfaceBacklight",
        BackgroundColor3 = Colors.Accent or Color3.new(1, 1, 1),
        BackgroundTransparency = 0,
        BorderSizePixel = 0,
        Size = UDim2.fromScale(1, 1),
        ZIndex = baseZ + 1,
        Parent = miniCard,
    })
    Create.Corner(verticalBacklight, Sizes.Corner.Large or 10)
    Create.Gradient(verticalBacklight, {
        Transparency = NumberSequence.new({
            NumberSequenceKeypoint.new(0, 0.89),
            NumberSequenceKeypoint.new(0.45, 0.96),
            NumberSequenceKeypoint.new(1, 1),
        }),
        Rotation = -90,
    })

    local centerBloom = Create.Instance("Frame", {
        Name = "AmbientGlow",
        BackgroundColor3 = Colors.Accent or Color3.new(1, 1, 1),
        BackgroundTransparency = 0,
        BorderSizePixel = 0,
        AnchorPoint = Vector2.new(0.5, 0.6),
        Position = UDim2.new(0.5, 0, 1, 0),
        Size = UDim2.new(0.72, 0, 0.88, 0),
        ZIndex = baseZ + 1,
        Parent = miniCard,
    })
    Create.Corner(centerBloom, Sizes.Corner.Full or 100)
    Create.Gradient(centerBloom, {
        Transparency = NumberSequence.new({
            NumberSequenceKeypoint.new(0, 0.88),
            NumberSequenceKeypoint.new(0.55, 0.96),
            NumberSequenceKeypoint.new(1, 1),
        }),
        Rotation = -90,
    })

    return verticalBacklight, centerBloom
end

function TrackerCard.new(configOrParent: any?, maybeConfig: TrackerCardConfig?, maybeWindow: any?)
    local cfg: TrackerCardConfig
    local explicitParent: Instance? = nil
    local linkedWindow: any = maybeWindow

    if typeof(configOrParent) == "Instance" then
        explicitParent = configOrParent
        cfg = maybeConfig or {}
    else
        cfg = if type(configOrParent) == "table" then configOrParent else {}
        explicitParent = cfg.Parent
        linkedWindow = cfg.Window or linkedWindow
    end

    local self = setmetatable({}, TrackerCard)
    self._destroyed = false
    self._window = linkedWindow
    self._isExternal = explicitParent == nil or explicitParent:IsA("ScreenGui")
    self._ownsScreenGui = false

    self._baseWidth = cfg.Width or TrackerSizes.Width or 356
    self._cornerRadius = cfg.CornerRadius or TrackerSizes.CornerRadius or Sizes.Corner.Window or 14
    self._draggable = if cfg.Draggable ~= nil then cfg.Draggable else self._isExternal
    self._magneticDocking = if cfg.MagneticDocking ~= nil
        then cfg.MagneticDocking
        else self._isExternal
    self._magneticGap = cfg.MagneticGap or TrackerSizes.SideGap or 8

    self._hasCustomPosition = cfg.Position ~= nil
    self._explicitPosition = cfg.Position
    self._dockedWindow = nil
    self._dockedEdge = nil :: TrackerDockEdge?
    self._hovered = false
    self._dragging = false

    self._titleText = cfg.Title or "AutoFarm Tracker v2.4"
    self._subtitleText = cfg.Subtitle or "Zone 4: Highlands  •  Server #184"
    self._iconValue = cfg.Icon
        or (Icons.Components and Icons.Components.Tab)
        or "rbxassetid://112235310154264"
    self._statusText = cfg.StatusText or "Running"
    self._statusState = cfg.StatusState or "Running"

    self._pulseTween = nil :: Tween?
    self._metricSlots = {}
    self._activeTweens = {}
    self._connections = {}
    self._windowDockConnections = {}

    self:_ResolveParent(explicitParent)
    self:_BuildGui(cfg)

    if self._isExternal then
        self:_SetupInteraction()
    end

    self:_BindTheme()

    if cfg.Visible ~= nil then
        self:SetVisible(cfg.Visible)
    end

    local initialDock = normalizeSideDockEdge(cfg.DockEdge)
    if initialDock and self._window and self._isExternal then
        self:DockTo(self._window, initialDock, true)
    end

    return self
end

function TrackerCard:_ResolveParent(explicitParent: Instance?)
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
        DisplayOrder = Layers.DisplayOrder or 2147483647,
        ResetOnSpawn = false,
    })
    if Protection.ProtectGui then
        Protection.ProtectGui(screenGui)
    end
    Create.ApplyHighestScreenPriority(screenGui)
    screenGui.Parent = guiParent
    self._ownedScreenGui = screenGui
    self._ownsScreenGui = true
    self._parent = screenGui
end

function TrackerCard:_TrackTween(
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

function TrackerCard:_GetViewportSize(): Vector2
    local camera = workspace.CurrentCamera
    if camera and camera.ViewportSize.X > 1 and camera.ViewportSize.Y > 1 then
        return camera.ViewportSize
    end
    return Vector2.new(1280, 720)
end

function TrackerCard:_GetParentAbsPos(): Vector2
    if self._parent and self._parent:IsA("GuiBase2d") then
        return self._parent.AbsolutePosition
    end
    return Vector2.zero
end

function TrackerCard:_ComputeViewportScale(): number
    if not self._isExternal then
        return 1
    end
    local viewport = self:_GetViewportSize()
    if viewport.X >= 960 and viewport.Y >= 600 then
        return 1
    end
    local winScale = if self._window and type(self._window.GetScale) == "function"
        then self._window:GetScale()
        else 1
    local isLandscapeCompact = viewport.X > viewport.Y
    local sideBudget = if isLandscapeCompact then (viewport.X * 0.27) else (viewport.X - 28)
    local scaleW = sideBudget / math.max(1, self._baseWidth)
    local scaleH = (viewport.Y * 0.56) / 254
    return math.clamp(math.min(1, winScale, scaleW, scaleH), 0.42, 0.85)
end

function TrackerCard:_ApplyViewportScale(): number
    local nextScale = self:_ComputeViewportScale()
    self._baseScale = nextScale
    if self._scale then
        self._scale.Scale = nextScale
    end
    return nextScale
end

function TrackerCard:_ResolveWidth(): number
    local viewport = self:_GetViewportSize()
    local minWidth = TrackerSizes.MinWidth or 300
    local scale = self._baseScale or self:_ComputeViewportScale()
    local margin = WindowChromeSizes.DesktopViewportMargin or 40
    return math.clamp(
        self._baseWidth,
        minWidth,
        math.max(minWidth, math.floor((viewport.X - margin) / math.max(0.25, scale)))
    )
end

function TrackerCard:_GetCurrentHeight(): number
    local activeScale = if self._scale and self._scale.Scale > 0.05
        then self._scale.Scale
        else (self._baseScale or 1)
    if self._contentRoot and self._contentRoot.Parent and self._contentRoot.AbsoluteSize.Y > 0 then
        return math.round(self._contentRoot.AbsoluteSize.Y / activeScale)
    end
    if self._frame and self._frame.Parent and self._frame.Size.Y.Offset > 0 then
        return self._frame.Size.Y.Offset
    end
    return 254
end

function TrackerCard:_GetRenderedSize(rawWidth: number, rawHeight: number): (number, number)
    local scale = self._baseScale or 1
    return math.round(rawWidth * scale), math.round(rawHeight * scale)
end

function TrackerCard:_GetWindowRect(targetWindow: any): (number?, number?, number?, number?)
    local container = targetWindow and targetWindow._container
    if not container or not container.Parent then
        return nil
    end

    local winScale = if type(targetWindow.GetScale) == "function"
        then targetWindow:GetScale()
        else 1
    local rawW = if container.Size.X.Scale == 0 and container.Size.X.Offset > 0
        then container.Size.X.Offset
        else (container.AbsoluteSize.X / math.max(0.05, winScale))
    local rawH = if container.Size.Y.Scale == 0 and container.Size.Y.Offset > 0
        then container.Size.Y.Offset
        else (container.AbsoluteSize.Y / math.max(0.05, winScale))

    local winW = math.round(rawW * winScale)
    local winH = math.round(rawH * winScale)

    local containerParent = container.Parent
    local containerParentSize = if containerParent and containerParent:IsA("GuiBase2d")
        then containerParent.AbsoluteSize
        else self:_GetViewportSize()
    local containerParentPos = if containerParent and containerParent:IsA("GuiBase2d")
        then containerParent.AbsolutePosition
        else Vector2.zero
    local myParentPos = self:_GetParentAbsPos()

    local winLeft = (
        container.Position.X.Scale * containerParentSize.X + container.Position.X.Offset
    )
        - (container.AnchorPoint.X * winW)
        + (containerParentPos.X - myParentPos.X)
    local winTop = (
        container.Position.Y.Scale * containerParentSize.Y + container.Position.Y.Offset
    )
        - (container.AnchorPoint.Y * winH)
        + (containerParentPos.Y - myParentPos.Y)

    return winLeft, winTop, winW, winH
end

function TrackerCard:_ClampFreePosition(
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

function TrackerCard:_GetDefaultPosition(width: number, height: number): (number, number)
    local viewport = self:_GetViewportSize()
    local renderedW, renderedH = self:_GetRenderedSize(width, height)
    local isCompact = viewport.X < 960 or viewport.Y < 600
    local x = math.max(12, viewport.X - renderedW - (if isCompact then 24 else 18))
    local y = if isCompact then 48 else math.max(120, viewport.Y - renderedH - 24)
    return self:_ClampFreePosition(x, y, width, height)
end

function TrackerCard:_GetSlotPosition(
    targetWindow: any,
    edge: TrackerDockEdge,
    width: number,
    height: number,
    overrideWinLeft: number?
): Vector2?
    local winLeft, winTop, winW, winH = self:_GetWindowRect(targetWindow)
    if winLeft == nil or winTop == nil or winW == nil or winH == nil then
        return nil
    end

    local viewport = self:_GetViewportSize()
    local renderedW, renderedH = self:_GetRenderedSize(width, height)
    local effectiveWinLeft = overrideWinLeft or winLeft
    local isCompact = viewport.X < 960 or viewport.Y < 600

    -- On narrow portrait screens where side-by-side does not fit, stack cleanly below Window
    if winW + self._magneticGap + renderedW > viewport.X - 24 then
        local belowY = winTop + winH + self._magneticGap
        if belowY + renderedH <= viewport.Y - 12 then
            local belowX = effectiveWinLeft + math.round((winW - renderedW) * 0.5)
            return Vector2.new(belowX, belowY)
        end
    end

    local targetY = if isCompact then winTop else (winTop + math.round((winH - renderedH) * 0.5))
    local dockY = math.clamp(targetY, 12, math.max(12, viewport.Y - renderedH - 12))
    local dockX = if edge == "Left"
        then (effectiveWinLeft - renderedW - self._magneticGap)
        else (effectiveWinLeft + winW + self._magneticGap)

    return Vector2.new(dockX, dockY)
end

-- Evaluates Left and Right magnetic dock zones of the linked window.
function TrackerCard:_EvaluateMagneticZone(
    candidateX: number,
    candidateY: number,
    width: number,
    height: number
): (any?, TrackerDockEdge?, Vector2?, boolean)
    local targetWin = self._window or self._dockedWindow
    if not self._magneticDocking or not targetWin then
        return nil, nil, nil, false
    end

    local container = targetWin._container
    if not container or not container.Parent or not container.Visible then
        return targetWin, nil, nil, false
    end

    local winLeft, winTop, winW, winH = self:_GetWindowRect(targetWin)
    if winLeft == nil or winTop == nil or winW == nil or winH == nil then
        return targetWin, nil, nil, false
    end

    local vp = self:_GetViewportSize()
    local renderedW, renderedH = self:_GetRenderedSize(width, height)
    local cardCenterY = candidateY + renderedH * 0.5
    local winBottom = winTop + winH
    if cardCenterY < (winTop - 48) or cardCenterY > (winBottom + 48) then
        return targetWin, nil, nil, false
    end

    local leftSlot = self:_GetSlotPosition(targetWin, "Left", width, height)
    local rightSlot = self:_GetSlotPosition(targetWin, "Right", width, height)
    if not leftSlot or not rightSlot then
        return targetWin, nil, nil, false
    end

    local cardRight = candidateX + renderedW
    local approachDist = TrackerSizes.MagneticApproachDistance or 110
    local snapDist = TrackerSizes.MagneticSnapDistance or 64

    local distLeftEdge = math.min(
        math.abs(candidateX - leftSlot.X),
        math.abs(cardRight - (winLeft - self._magneticGap))
    )
    local distRightEdge = math.min(
        math.abs(candidateX - rightSlot.X),
        math.abs(candidateX - (winLeft + winW + self._magneticGap))
    )

    local leftCaptured = distLeftEdge <= snapDist
    local leftApproach = distLeftEdge <= approachDist
    -- If Window is near left wall, dragging TrackerCard onto Window's left shoulder activates Left dock
    if leftSlot.X < 12 and candidateX <= math.max(24, winLeft + 80) then
        leftApproach = true
        if candidateX <= math.max(16, winLeft + 28) then
            leftCaptured = true
        end
    end

    local rightCaptured = distRightEdge <= snapDist
    local rightApproach = distRightEdge <= approachDist
    -- If Window is near right wall, dragging TrackerCard onto Window's right shoulder activates Right dock
    if
        (rightSlot.X + renderedW) > (vp.X - 12)
        and cardRight >= math.min(vp.X - 24, winLeft + winW - 80)
    then
        rightApproach = true
        if cardRight >= math.min(vp.X - 16, winLeft + winW - 28) then
            rightCaptured = true
        end
    end

    if
        (leftCaptured or leftApproach)
        and not (rightCaptured and not leftCaptured)
        and (distLeftEdge <= distRightEdge or leftCaptured)
    then
        return targetWin, "Left", leftSlot, leftCaptured
    elseif rightCaptured or rightApproach then
        return targetWin, "Right", rightSlot, rightCaptured
    end

    return targetWin, nil, nil, false
end

function TrackerCard:_EnsureSidePairFitsViewport(
    targetWindow: any,
    edge: TrackerDockEdge,
    width: number,
    instant: boolean?
): number?
    local winLeft, _, winW, _ = self:_GetWindowRect(targetWindow)
    local container = targetWindow and targetWindow._container
    if not container or not container.Parent or winLeft == nil or winW == nil then
        return nil
    end

    local vp = self:_GetViewportSize()
    local renderedW, _ = self:_GetRenderedSize(width, self:_GetCurrentHeight())
    local isLandscapeCompact = (vp.X < 960 or vp.Y < 600) and vp.X > vp.Y
    local minMargin = if isLandscapeCompact then 16 else 12
    local totalPairW = winW + self._magneticGap + renderedW
    if totalPairW > vp.X - minMargin * 2 then
        return winLeft
    end

    local desiredWinLeft: number? = nil

    if edge == "Left" then
        local cardLeft = winLeft - self._magneticGap - renderedW
        if cardLeft < minMargin then
            desiredWinLeft =
                math.min(vp.X - winW - minMargin, minMargin + renderedW + self._magneticGap)
        end
    else
        local cardRight = winLeft + winW + self._magneticGap + renderedW
        if cardRight > vp.X - minMargin then
            desiredWinLeft =
                math.max(minMargin, vp.X - minMargin - renderedW - self._magneticGap - winW)
        end
    end

    if desiredWinLeft ~= nil and math.abs(desiredWinLeft - winLeft) >= 1 then
        local pos = container.Position
        local scaleOriginX = winLeft - pos.X.Offset
        local nextPos = UDim2.new(
            pos.X.Scale,
            math.round(desiredWinLeft - scaleOriginX),
            pos.Y.Scale,
            pos.Y.Offset
        )
        if instant then
            container.Position = nextPos
        else
            self._adjustingPairUntil = os.clock() + 0.28
            local slideInfo =
                TweenInfo.new(0.24, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out)
            self:_TrackTween(container, slideInfo, { Position = nextPos })
        end
        return desiredWinLeft
    end

    return winLeft
end

function TrackerCard:_BuildGui(cfg: TrackerCardConfig)
    local baseZ = if self._isExternal then (TrackerLayers.Container or 2950) else 2
    self._baseScale = self:_ComputeViewportScale()
    local resolvedWidth = if self._isExternal then self:_ResolveWidth() else 0
    local initX, initY =
        if self._isExternal then self:_GetDefaultPosition(resolvedWidth, 254) else 0, 0

    self._frame = Create.Instance("Frame", {
        Name = "TrackerCard",
        PreserveName = self._isExternal,
        AnchorPoint = Vector2.zero,
        Position = if self._isExternal
            then (self._explicitPosition or UDim2.fromOffset(initX, initY))
            else UDim2.fromOffset(0, 0),
        Size = if self._isExternal
            then UDim2.fromOffset(resolvedWidth, 254)
            else UDim2.new(1, 0, 0, 0),
        AutomaticSize = if self._isExternal then Enum.AutomaticSize.None else Enum.AutomaticSize.Y,
        BackgroundColor3 = Colors.Background,
        BackgroundTransparency = 0.02,
        BorderSizePixel = 0,
        ClipsDescendants = false,
        ZIndex = baseZ,
        Parent = self._parent,
    })

    self._corner = Create.Corner(self._frame, self._cornerRadius)
    self._stroke = Create.Stroke(self._frame, Colors.Border, 0.15, 1, {
        BorderStrokePosition = Enum.BorderStrokePosition.Inner,
        LineJoinMode = Enum.LineJoinMode.Round,
    })
    Create.Gradient(self._stroke, {
        Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(185, 185, 185)),
        Rotation = 90,
    })
    self._scale = Create.Instance("UIScale", {
        Scale = self._baseScale or 1,
        Parent = self._frame,
    })
    self._shadow = Create.Shadow(self._frame, {
        Transparency = if self._isExternal then 0.35 else 0.42,
        BlurRadius = if self._isExternal then 16 else 12,
        Offset = UDim2.fromOffset(0, if self._isExternal then 6 else 4),
        ShowBehindParent = false,
    })

    self._contentRoot = Create.Instance("Frame", {
        Name = "ContentRoot",
        BackgroundTransparency = 1,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        ZIndex = baseZ + 1,
        Parent = self._frame,
    })

    local rootLayout = Create.ListLayout(self._contentRoot, 0, Enum.SortOrder.LayoutOrder)
    rootLayout.FillDirection = Enum.FillDirection.Vertical

    -- ── Band 1: Header Bar ──────────────────────────────────────────────
    local headerBar = Create.Instance("Frame", {
        Name = "HeaderBar",
        BackgroundTransparency = 1,
        Size = UDim2.new(1, 0, 0, 54),
        LayoutOrder = 1,
        ZIndex = baseZ + 1,
        Parent = self._contentRoot,
    })
    Create.Padding(headerBar, 10, 8, 14, 14)

    self._iconBox = Create.Instance("Frame", {
        Name = "IconBox",
        BackgroundColor3 = Colors.Secondary,
        BackgroundTransparency = 0.04,
        BorderSizePixel = 0,
        AnchorPoint = Vector2.new(0, 0.5),
        Position = UDim2.new(0, 0, 0.5, 0),
        Size = UDim2.fromOffset(34, 34),
        ZIndex = baseZ + 2,
        Parent = headerBar,
    })
    Create.Corner(self._iconBox, Sizes.Corner.Medium or 8)
    self._iconStroke = Create.Stroke(self._iconBox, Colors.Border, 0.15, 1, {
        BorderStrokePosition = Enum.BorderStrokePosition.Inner,
        LineJoinMode = Enum.LineJoinMode.Round,
    })

    self._iconImage = Create.Instance("ImageLabel", {
        Name = "Icon",
        ImageColor3 = Colors.Text,
        BackgroundTransparency = 1,
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromScale(0.5, 0.5),
        Size = UDim2.fromOffset(18, 18),
        ScaleType = Enum.ScaleType.Fit,
        ZIndex = baseZ + 3,
        Parent = self._iconBox,
    })
    Create.ApplyIcon(self._iconImage, self._iconValue, "rbxassetid://112235310154264")

    local titleBlock = Create.Instance("Frame", {
        Name = "TitleBlock",
        BackgroundTransparency = 1,
        AnchorPoint = Vector2.new(0, 0.5),
        Position = UDim2.new(0, 44, 0.5, 0),
        Size = UDim2.new(1, -138, 0, 34),
        ZIndex = baseZ + 2,
        Parent = headerBar,
    })

    self._titleLabel = Create.Instance("TextLabel", {
        Name = "TrackerTitle",
        FontFace = Fonts.Bold,
        Text = self._titleText,
        TextColor3 = Colors.Text,
        TextSize = 14,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
        BackgroundTransparency = 1,
        Position = UDim2.fromOffset(0, 0),
        Size = UDim2.new(1, 0, 0, 18),
        ZIndex = baseZ + 3,
        Parent = titleBlock,
    })

    self._subtitleLabel = Create.Instance("TextLabel", {
        Name = "TrackerSubtitle",
        FontFace = Fonts.Light,
        Text = self._subtitleText,
        TextColor3 = Colors.TextDark,
        TextSize = 10,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
        BackgroundTransparency = 1,
        Position = UDim2.fromOffset(0, 19),
        Size = UDim2.new(1, 0, 0, 14),
        ZIndex = baseZ + 3,
        Parent = titleBlock,
    })

    -- Compact status badge pill (strictly no side settings/sliders buttons)
    self._statusBadge = Create.Instance("Frame", {
        Name = "StatusBadge",
        BackgroundColor3 = Colors.Secondary,
        BackgroundTransparency = 0.04,
        BorderSizePixel = 0,
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, 0, 0.5, 0),
        AutomaticSize = Enum.AutomaticSize.X,
        Size = UDim2.fromOffset(0, 22),
        ZIndex = baseZ + 2,
        Parent = headerBar,
    })
    Create.Corner(self._statusBadge, Sizes.Corner.Full or 100)
    self._statusStroke = Create.Stroke(self._statusBadge, Colors.Border, 0.12, 1, {
        BorderStrokePosition = Enum.BorderStrokePosition.Inner,
        LineJoinMode = Enum.LineJoinMode.Round,
    })
    Create.Padding(self._statusBadge, 0, 0, 9, 9)

    local badgeLayout = Create.ListLayout(
        self._statusBadge,
        5,
        Enum.SortOrder.LayoutOrder,
        Enum.FillDirection.Horizontal
    )
    badgeLayout.VerticalAlignment = Enum.VerticalAlignment.Center

    self._statusDot = Create.Instance("Frame", {
        Name = "Dot",
        BackgroundColor3 = Colors.Accent,
        BorderSizePixel = 0,
        Size = UDim2.fromOffset(5, 5),
        LayoutOrder = 1,
        ZIndex = baseZ + 3,
        Parent = self._statusBadge,
    })
    Create.Corner(self._statusDot, Sizes.Corner.Full or 100)

    self._statusLabel = Create.Instance("TextLabel", {
        Name = "Label",
        FontFace = Fonts.Medium,
        Text = self._statusText,
        TextColor3 = Colors.Text,
        TextSize = 10,
        BackgroundTransparency = 1,
        AutomaticSize = Enum.AutomaticSize.X,
        Size = UDim2.fromOffset(0, 22),
        LayoutOrder = 2,
        ZIndex = baseZ + 3,
        Parent = self._statusBadge,
    })

    -- ── Band 2: 2x2 Stat Grid ───────────────────────────────────────────
    local gridContainer = Create.Instance("Frame", {
        Name = "StatGrid",
        BackgroundTransparency = 1,
        AutomaticSize = Enum.AutomaticSize.Y,
        Size = UDim2.new(1, 0, 0, 0),
        LayoutOrder = 2,
        ZIndex = baseZ + 1,
        Parent = self._contentRoot,
    })
    Create.Padding(gridContainer, 2, 10, 14, 14)

    local gridLayout = Create.Instance("UIGridLayout", {
        CellSize = UDim2.new(0.5, -5, 0, 74),
        CellPadding = UDim2.fromOffset(10, 8),
        FillDirection = Enum.FillDirection.Horizontal,
        FillDirectionMaxCells = 2,
        SortOrder = Enum.SortOrder.LayoutOrder,
        Parent = gridContainer,
    })
    local _ = gridLayout

    local providedMetrics = cfg.Metrics or DEFAULT_METRICS
    for idx = 1, 4 do
        local m = providedMetrics[idx] or DEFAULT_METRICS[idx]
        local miniCard = Create.Instance("Frame", {
            Name = "MetricCard_" .. tostring(idx),
            BackgroundColor3 = Colors.Secondary,
            BackgroundTransparency = 0.04,
            BorderSizePixel = 0,
            ClipsDescendants = true,
            LayoutOrder = idx,
            ZIndex = baseZ + 1,
            Parent = gridContainer,
        })
        Create.Corner(miniCard, Sizes.Corner.Large or 10)
        local miniStroke = Create.Stroke(miniCard, Colors.Border, 0.15, 1, {
            BorderStrokePosition = Enum.BorderStrokePosition.Inner,
            LineJoinMode = Enum.LineJoinMode.Round,
        })

        local backlightLayer, bloomLayer = buildAmbientBacklight(miniCard, baseZ + 1)

        local textHolder = Create.Instance("Frame", {
            Name = "TextHolder",
            BackgroundTransparency = 1,
            Size = UDim2.fromScale(1, 1),
            ZIndex = baseZ + 3,
            Parent = miniCard,
        })
        Create.Padding(textHolder, 9, 8, 11, 11)

        local labelLbl = Create.Instance("TextLabel", {
            Name = "MetricLabel",
            FontFace = Fonts.Medium,
            Text = tostring(m.Label or ("Metric " .. tostring(idx))),
            TextColor3 = Colors.TextDark,
            TextSize = 10,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd,
            BackgroundTransparency = 1,
            Position = UDim2.fromOffset(0, 0),
            Size = UDim2.new(1, 0, 0, 13),
            ZIndex = baseZ + 4,
            Parent = textHolder,
        })

        local valueLbl = Create.Instance("TextLabel", {
            Name = "MetricValue",
            FontFace = Fonts.Bold,
            Text = tostring(m.Value or "--"),
            TextColor3 = Colors.Text,
            TextSize = 19,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd,
            BackgroundTransparency = 1,
            Position = UDim2.fromOffset(0, 16),
            Size = UDim2.new(1, 0, 0, 22),
            ZIndex = baseZ + 4,
            Parent = textHolder,
        })

        local prefix = m.TrendPrefix or ""
        local trendLbl = Create.Instance("TextLabel", {
            Name = "MetricTrend",
            FontFace = Fonts.Light,
            Text = prefix .. tostring(m.Trend or ""),
            TextColor3 = Colors.TextDark,
            TextSize = 10,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd,
            BackgroundTransparency = 1,
            Position = UDim2.fromOffset(0, 42),
            Size = UDim2.new(1, 0, 0, 14),
            ZIndex = baseZ + 4,
            Parent = textHolder,
        })

        self._metricSlots[idx] = {
            Card = miniCard,
            Stroke = miniStroke,
            Backlight = backlightLayer,
            Glow = bloomLayer,
            Label = labelLbl,
            Value = valueLbl,
            Trend = trendLbl,
            Prefix = prefix,
        }
    end

    -- ── Band 3: Footer Bar ──────────────────────────────────────────────
    local footerWrap = Create.Instance("Frame", {
        Name = "FooterWrap",
        BackgroundTransparency = 1,
        Size = UDim2.new(1, 0, 0, 32),
        LayoutOrder = 3,
        ZIndex = baseZ + 1,
        Parent = self._contentRoot,
    })

    self._footerDivider = Create.Instance("Frame", {
        Name = "FooterDivider",
        BackgroundColor3 = Colors.Border,
        BackgroundTransparency = 0,
        BorderSizePixel = 0,
        Position = UDim2.fromOffset(0, 0),
        Size = UDim2.new(1, 0, 0, 1),
        ZIndex = baseZ + 2,
        Parent = footerWrap,
    })

    local footerBar = Create.Instance("Frame", {
        Name = "FooterBar",
        BackgroundTransparency = 1,
        Position = UDim2.fromOffset(0, 1),
        Size = UDim2.new(1, 0, 1, -1),
        ZIndex = baseZ + 2,
        Parent = footerWrap,
    })
    Create.Padding(footerBar, 0, 0, 14, 14)

    self._footerLeftRaw = (cfg.Footer and (cfg.Footer.Left or cfg.Footer.Uptime))
        or cfg.UptimeText
        or "Uptime: 03h 14m 22s"
    self._footerCenterRaw = (cfg.Footer and (cfg.Footer.Center or cfg.Footer.Inventory))
        or cfg.InventoryText
        or "Inventory: 84% full"
    self._footerRightRaw = (cfg.Footer and (cfg.Footer.Right or cfg.Footer.Status))
        or cfg.RightFooterText
        or "Auto-saving..."

    self._footerLeftLabel = Create.Instance("TextLabel", {
        Name = "FooterLeft",
        FontFace = Fonts.Medium,
        TextColor3 = Colors.TextDark,
        TextSize = 10,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
        BackgroundTransparency = 1,
        Position = UDim2.fromOffset(0, 0),
        Size = UDim2.new(0.42, 0, 1, 0),
        ZIndex = baseZ + 3,
        Parent = footerBar,
    })

    self._footerCenterLabel = Create.Instance("TextLabel", {
        Name = "FooterCenter",
        FontFace = Fonts.Medium,
        TextColor3 = Colors.TextDark,
        TextSize = 10,
        TextXAlignment = Enum.TextXAlignment.Center,
        TextTruncate = Enum.TextTruncate.AtEnd,
        BackgroundTransparency = 1,
        AnchorPoint = Vector2.new(0.5, 0),
        Position = UDim2.fromScale(0.54, 0),
        Size = UDim2.new(0.32, 0, 1, 0),
        ZIndex = baseZ + 3,
        Parent = footerBar,
    })

    self._footerRightLabel = Create.Instance("TextLabel", {
        Name = "FooterRight",
        FontFace = Fonts.Medium,
        TextColor3 = Colors.TextDark,
        TextSize = 10,
        TextXAlignment = Enum.TextXAlignment.Right,
        TextTruncate = Enum.TextTruncate.AtEnd,
        BackgroundTransparency = 1,
        AnchorPoint = Vector2.new(1, 0),
        Position = UDim2.fromScale(1, 0),
        Size = UDim2.new(0.26, 0, 1, 0),
        ZIndex = baseZ + 3,
        Parent = footerBar,
    })

    if self._isExternal then
        local function syncOuterHeight()
            if
                self._destroyed
                or not self._frame
                or not self._frame.Parent
                or not self._contentRoot
            then
                return
            end
            local activeScale = if self._scale and self._scale.Scale > 0.05
                then self._scale.Scale
                else (self._baseScale or 1)
            local measuredH = math.round(self._contentRoot.AbsoluteSize.Y / activeScale)
            if measuredH > 0 then
                self._frame.Size = UDim2.fromOffset(self:_ResolveWidth(), measuredH)
            end
        end

        table.insert(
            self._connections,
            self._contentRoot:GetPropertyChangedSignal("AbsoluteSize"):Connect(syncOuterHeight)
        )
        task.defer(syncOuterHeight)

        self._dragTrigger = Create.Instance("TextButton", {
            Name = "DragTrigger",
            Text = "",
            Active = true,
            AutoButtonColor = false,
            BackgroundTransparency = 1,
            Size = UDim2.fromScale(1, 1),
            ZIndex = baseZ + 10,
            Parent = self._frame,
        })

        local function handleViewportResize()
            if self._destroyed or not self._frame or not self._frame.Parent then
                return
            end
            self:_ApplyViewportScale()
            local nextW = self:_ResolveWidth()
            local curH = self:_GetCurrentHeight()
            self._frame.Size = UDim2.fromOffset(nextW, curH)
            if self._dockedWindow and self._dockedEdge then
                local adjustedLeft = self:_EnsureSidePairFitsViewport(
                    self._dockedWindow,
                    self._dockedEdge,
                    nextW,
                    true
                )
                self:_SyncToDockedWindow(false, adjustedLeft)
                return
            end
            if not self._hasCustomPosition then
                local defX, defY = self:_GetDefaultPosition(nextW, curH)
                self._frame.Position = UDim2.fromOffset(defX, defY)
            else
                local clampedX, clampedY = self:_ClampFreePosition(
                    self._frame.Position.X.Offset,
                    self._frame.Position.Y.Offset,
                    nextW,
                    curH
                )
                self._frame.Position = UDim2.fromOffset(clampedX, clampedY)
            end
        end

        local camera = workspace.CurrentCamera
        if camera then
            table.insert(
                self._connections,
                camera:GetPropertyChangedSignal("ViewportSize"):Connect(handleViewportResize)
            )
        end
        if self._parent and self._parent:IsA("GuiBase2d") then
            table.insert(
                self._connections,
                self._parent:GetPropertyChangedSignal("AbsoluteSize"):Connect(handleViewportResize)
            )
        end
    end

    self:_RenderFooter()
    self:SetStatus(self._statusText, self._statusState)
end

function TrackerCard:_SetupInteraction()
    if not self._dragTrigger then
        return
    end

    table.insert(
        self._connections,
        self._dragTrigger.MouseEnter:Connect(function()
            self._hovered = true
            self:_TrackTween(
                self._stroke,
                TweenInfo.new(0.14, Enum.EasingStyle.Quart, Enum.EasingDirection.Out),
                { Color = Colors.AccentBorder or Colors.Border }
            )
        end)
    )

    table.insert(
        self._connections,
        self._dragTrigger.MouseLeave:Connect(function()
            self._hovered = false
            if not self._dragging then
                self:_TrackTween(
                    self._stroke,
                    TweenInfo.new(0.16, Enum.EasingStyle.Quart, Enum.EasingDirection.Out),
                    { Color = Colors.Border }
                )
            end
        end)
    )

    table.insert(
        self._connections,
        self._dragTrigger.InputBegan:Connect(function(input: InputObject)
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
                Vector2.new(self._frame.Position.X.Offset, self._frame.Position.Y.Offset)
            local startDockedEdge = self._dockedEdge
            local startDockedWindow = self._dockedWindow
            local movedPastThreshold = false
            local activeMagneticWindow: any = nil
            local activeMagneticEdge: TrackerDockEdge? = nil
            local activeMagneticCaptured = false

            local renderConn: RBXScriptConnection? = nil
            local touchConn: RBXScriptConnection? = nil
            local endConn: RBXScriptConnection? = nil

            local function updateDragPosition(pointer: Vector2)
                if self._destroyed or not self._frame or not self._frame.Parent then
                    return
                end

                local delta = pointer - startPointer
                if not movedPastThreshold then
                    if not self._draggable or delta.Magnitude <= 5 then
                        return
                    end
                    movedPastThreshold = true
                    self._dragging = true

                    local activePosTween = self._activeTweens[self._frame]
                    if activePosTween then
                        activePosTween:Cancel()
                        self._activeTweens[self._frame] = nil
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
                    return
                end

                local width = self:_ResolveWidth()
                local height = self:_GetCurrentHeight()
                rawX, rawY = self:_ClampFreePosition(rawX, rawY, width, height)

                local candWin, candEdge, candSlot, candCaptured =
                    self:_EvaluateMagneticZone(rawX, rawY, width, height)

                activeMagneticWindow = candWin
                activeMagneticEdge = candEdge
                activeMagneticCaptured = candCaptured

                if candWin and type(candWin.SetMagneticGuide) == "function" then
                    candWin:SetMagneticGuide(candEdge, candCaptured)
                end

                local appliedX, appliedY = rawX, rawY
                local renderedW, renderedH = self:_GetRenderedSize(width, height)
                if candCaptured and candSlot then
                    SmartAlign.Hide(self._frame)
                    appliedX = math.round(rawX + (candSlot.X - rawX) * 0.35)
                    appliedY = math.round(rawY + (candSlot.Y - rawY) * 0.35)
                else
                    appliedX, appliedY =
                        SmartAlign.Resolve(self._frame, rawX, rawY, renderedW, renderedH, {
                            SnapThreshold = 13,
                            EdgeMargin = 16,
                            TopMargin = 66,
                            BottomMargin = 16,
                            UseQuarters = true,
                        })
                end

                self._frame.Position = UDim2.fromOffset(appliedX, appliedY)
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

                SmartAlign.Hide(self._frame)

                if
                    activeMagneticWindow
                    and type(activeMagneticWindow.SetMagneticGuide) == "function"
                then
                    activeMagneticWindow:SetMagneticGuide(nil, false)
                end

                if not self._hovered and self._stroke then
                    self:_TrackTween(
                        self._stroke,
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

function TrackerCard:_ClearWindowDockBindings()
    for _, conn in ipairs(self._windowDockConnections) do
        if typeof(conn) == "RBXScriptConnection" then
            conn:Disconnect()
        end
    end
    table.clear(self._windowDockConnections)
end

function TrackerCard:_SyncToDockedWindow(animated: boolean, overrideWinLeft: number?)
    if self._destroyed or not self._dockedWindow or not self._dockedEdge then
        return
    end

    local targetWin = self._dockedWindow
    local width = self:_ResolveWidth()
    local height = self:_GetCurrentHeight()
    local slot = self:_GetSlotPosition(targetWin, self._dockedEdge, width, height, overrideWinLeft)
    if not slot or not self._frame or not self._frame.Parent then
        return
    end

    local finalX, finalY = self:_ClampFreePosition(slot.X, slot.Y, width, height)

    if animated then
        local snapInfo = TweenInfo.new(0.24, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
        self:_TrackTween(self._frame, snapInfo, {
            Position = UDim2.fromOffset(finalX, finalY),
        })
    else
        self._frame.Position = UDim2.fromOffset(finalX, finalY)
    end
end

function TrackerCard:SyncDockedLayout()
    if self._destroyed or not self._isExternal or not self._frame or not self._frame.Parent then
        return
    end
    self:_ApplyViewportScale()
    local nextW = self:_ResolveWidth()
    local curH = self:_GetCurrentHeight()
    self._frame.Size = UDim2.fromOffset(nextW, curH)
    if self._dockedWindow and self._dockedEdge then
        local adjustedLeft =
            self:_EnsureSidePairFitsViewport(self._dockedWindow, self._dockedEdge, nextW, true)
        self:_SyncToDockedWindow(false, adjustedLeft)
    end
end

function TrackerCard:DockTo(targetWindow: any?, edge: TrackerDockEdge?, instant: boolean?)
    if not self._isExternal then
        return false
    end
    if self._frame and self._frame.Parent and not self._frame.Visible then
        return false
    end

    local win = targetWindow or self._window
    local resolvedEdge: TrackerDockEdge = normalizeSideDockEdge(edge) or "Right"
    if not win or not win._container or not win._container.Parent then
        return false
    end

    local width = self:_ResolveWidth()
    local targetWinLeft = self:_EnsureSidePairFitsViewport(win, resolvedEdge, width, instant)

    self:_ClearWindowDockBindings()
    self._dockedWindow = win
    self._dockedEdge = resolvedEdge
    self._hasCustomPosition = true

    local container = win._container
    local syncImmediate = function()
        if not self._dragging and self._dockedWindow == win then
            if os.clock() < (self._adjustingPairUntil or 0) then
                return
            end
            self:_SyncToDockedWindow(false)
        end
    end

    local handleWindowHidden = function(isHidden: boolean)
        if isHidden and self._dockedWindow == win then
            self:Undock()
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
    if win._containerScale then
        table.insert(
            self._windowDockConnections,
            win._containerScale:GetPropertyChangedSignal("Scale"):Connect(function()
                if not self._dragging and self._dockedWindow == win then
                    self:_ApplyViewportScale()
                    local nextW = self:_ResolveWidth()
                    local adjustedLeft =
                        self:_EnsureSidePairFitsViewport(win, self._dockedEdge, nextW, true)
                    self:_SyncToDockedWindow(false, adjustedLeft)
                end
            end)
        )
    end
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

    self:_SyncToDockedWindow(not instant, if not instant then targetWinLeft else nil)
    return true
end

function TrackerCard:Undock()
    local prevWin = self._dockedWindow
    self:_ClearWindowDockBindings()
    self._dockedWindow = nil
    self._dockedEdge = nil
    if prevWin and type(prevWin.SetMagneticGuide) == "function" then
        prevWin:SetMagneticGuide(nil, false)
    end
end

function TrackerCard:GetDockedEdge(): TrackerDockEdge?
    return self._dockedEdge
end

function TrackerCard:SetPosition(position: UDim2)
    self:Undock()
    self._hasCustomPosition = true
    self._explicitPosition = position
    if self._frame and self._frame.Parent then
        self._frame.Position = position
    end
end

function TrackerCard:SetWidth(width: number)
    self._baseWidth = math.max(TrackerSizes.MinWidth or 300, tonumber(width) or 356)
    if self._frame and self._frame.Parent and self._isExternal then
        local nextW = self:_ResolveWidth()
        self._frame.Size = UDim2.fromOffset(nextW, self:_GetCurrentHeight())
        if self._dockedWindow and self._dockedEdge then
            self:_SyncToDockedWindow(false)
        end
    end
end

function TrackerCard:SetDraggable(enabled: boolean)
    self._draggable = enabled == true
end

function TrackerCard:SetMagneticDocking(enabled: boolean)
    self._magneticDocking = enabled == true
    if not self._magneticDocking and self._dockedWindow then
        self:Undock()
    end
end

function TrackerCard:SetMagneticGap(gap: number)
    self._magneticGap = tonumber(gap) or 8
    if self._dockedWindow and self._dockedEdge then
        self:_SyncToDockedWindow(true)
    end
end

function TrackerCard:SetVisible(visible: boolean)
    if self._frame and self._frame.Parent then
        self._frame.Visible = visible == true
    end
end

function TrackerCard:GetVisible(): boolean
    return self._frame ~= nil and self._frame.Parent ~= nil and self._frame.Visible == true
end

function TrackerCard:_RenderFooter()
    local leftTxt, leftRich = formatFooterRichText(self._footerLeftRaw)
    self._footerLeftLabel.RichText = leftRich
    self._footerLeftLabel.Text = leftTxt

    local centerTxt, centerRich = formatFooterRichText(self._footerCenterRaw)
    self._footerCenterLabel.RichText = centerRich
    self._footerCenterLabel.Text = centerTxt

    local rightTxt, rightRich = formatFooterRichText(self._footerRightRaw)
    self._footerRightLabel.RichText = rightRich
    self._footerRightLabel.Text = rightTxt
end

function TrackerCard:_UpdateStatusPulse(isRunning: boolean)
    if self._pulseTween then
        self._pulseTween:Cancel()
        self._pulseTween = nil
    end

    if not self._statusDot or not self._statusDot.Parent then
        return
    end

    self._statusDot.BackgroundTransparency = 0
    if not isRunning then
        return
    end

    local pulseInfo =
        TweenInfo.new(0.9, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)
    local ok, tween = pcall(function()
        return Services.TweenService:Create(
            self._statusDot,
            pulseInfo,
            { BackgroundTransparency = 0.52 }
        )
    end)
    if ok and tween then
        self._pulseTween = tween
        tween:Play()
    end
end

function TrackerCard:SetHeader(title: string?, subtitle: string?, icon: (string | number)?)
    if title ~= nil and self._titleLabel and self._titleLabel.Parent then
        self._titleText = tostring(title)
        self._titleLabel.Text = self._titleText
    end
    if subtitle ~= nil and self._subtitleLabel and self._subtitleLabel.Parent then
        self._subtitleText = tostring(subtitle)
        self._subtitleLabel.Text = self._subtitleText
    end
    if icon ~= nil and self._iconImage and self._iconImage.Parent then
        self._iconValue = icon
        Create.ApplyIcon(self._iconImage, icon, "rbxassetid://112235310154264")
    end
end

function TrackerCard:SetStatus(text: string, stateOrColor: (string | Color3)?)
    self._statusText = tostring(text or "Running")
    self._statusState = if stateOrColor ~= nil then stateOrColor else self._statusText

    if self._statusLabel and self._statusLabel.Parent then
        self._statusLabel.Text = self._statusText
    end

    local lower = string.lower(tostring(self._statusState))
    local dotColor = if typeof(self._statusState) == "Color3"
        then self._statusState
        elseif lower == "idle" or lower == "paused" or lower == "stopped" then Colors.TextDark
        else (Colors.Accent or Colors.Text)

    if self._statusDot and self._statusDot.Parent then
        self._statusDot.BackgroundColor3 = dotColor
        self:_UpdateStatusPulse(lower ~= "idle" and lower ~= "paused" and lower ~= "stopped")
    end
end

function TrackerCard:UpdateMetric(
    index: number,
    value: (string | number)?,
    trendText: string?,
    labelText: string?
)
    local slot = self._metricSlots[index]
    if not slot then
        return
    end

    if labelText ~= nil and slot.Label and slot.Label.Parent then
        slot.Label.Text = tostring(labelText)
    end
    if value ~= nil and slot.Value and slot.Value.Parent then
        slot.Value.Text = tostring(value)
    end
    if trendText ~= nil and slot.Trend and slot.Trend.Parent then
        local trimmed = tostring(trendText)
        local alreadyPrefixed = trimmed:find("•", 1, true) ~= nil
            or trimmed:find("↗", 1, true) ~= nil
        slot.Trend.Text = if alreadyPrefixed or slot.Prefix == ""
            then trimmed
            else (slot.Prefix .. trimmed)
    end
end

function TrackerCard:SetMetrics(metrics: { TrackerMetricConfig })
    if type(metrics) ~= "table" then
        return
    end
    for idx = 1, 4 do
        local m = metrics[idx]
        if m then
            if m.TrendPrefix ~= nil and self._metricSlots[idx] then
                self._metricSlots[idx].Prefix = m.TrendPrefix
            end
            self:UpdateMetric(idx, m.Value, m.Trend, m.Label)
        end
    end
end

function TrackerCard:SetFooter(
    leftOrConfig: (string | TrackerFooterConfig)?,
    centerText: string?,
    rightText: string?
)
    if type(leftOrConfig) == "table" then
        if leftOrConfig.Left ~= nil or leftOrConfig.Uptime ~= nil then
            self._footerLeftRaw = tostring(leftOrConfig.Left or leftOrConfig.Uptime)
        end
        if leftOrConfig.Center ~= nil or leftOrConfig.Inventory ~= nil then
            self._footerCenterRaw = tostring(leftOrConfig.Center or leftOrConfig.Inventory)
        end
        if leftOrConfig.Right ~= nil or leftOrConfig.Status ~= nil then
            self._footerRightRaw = tostring(leftOrConfig.Right or leftOrConfig.Status)
        end
    else
        if leftOrConfig ~= nil then
            self._footerLeftRaw = tostring(leftOrConfig)
        end
        if centerText ~= nil then
            self._footerCenterRaw = tostring(centerText)
        end
        if rightText ~= nil then
            self._footerRightRaw = tostring(rightText)
        end
    end

    self:_RenderFooter()
end

function TrackerCard:_BindTheme()
    if type(Colors.OnThemeChanged) == "function" then
        self._themeConnection = Colors:OnThemeChanged(function()
            self:ApplyTheme()
        end)
    end
end

function TrackerCard:ApplyTheme()
    if self._destroyed or not self._frame or not self._frame.Parent then
        return
    end

    self._frame.BackgroundColor3 = Colors.Background
    if self._stroke then
        self._stroke.Color = if self._hovered
            then (Colors.AccentBorder or Colors.Border)
            else Colors.Border
    end

    self._iconBox.BackgroundColor3 = Colors.Secondary
    self._iconStroke.Color = Colors.Border
    self._iconImage.ImageColor3 = Colors.Text
    self._titleLabel.TextColor3 = Colors.Text
    self._subtitleLabel.TextColor3 = Colors.TextDark

    self._statusBadge.BackgroundColor3 = Colors.Secondary
    self._statusStroke.Color = Colors.Border
    self._statusLabel.TextColor3 = Colors.Text
    self:SetStatus(self._statusText, self._statusState)

    for _, slot in ipairs(self._metricSlots) do
        if slot.Card and slot.Card.Parent then
            slot.Card.BackgroundColor3 = Colors.Secondary
        end
        if slot.Stroke then
            slot.Stroke.Color = Colors.Border
        end
        if slot.Backlight then
            slot.Backlight.BackgroundColor3 = Colors.Accent or Colors.Text
        end
        if slot.Glow then
            slot.Glow.BackgroundColor3 = Colors.Accent or Colors.Text
        end
        if slot.Label then
            slot.Label.TextColor3 = Colors.TextDark
        end
        if slot.Value then
            slot.Value.TextColor3 = Colors.Text
        end
        if slot.Trend then
            slot.Trend.TextColor3 = Colors.TextDark
        end
    end

    self._footerDivider.BackgroundColor3 = Colors.Border
    self:_RenderFooter()
end

function TrackerCard:Destroy()
    if self._destroyed then
        return
    end

    self._destroyed = true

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

    if self._frame and self._frame.Parent then
        self._frame:Destroy()
    end

    if self._ownsScreenGui and self._ownedScreenGui then
        SmartAlign.Cleanup(self._ownedScreenGui)
        if self._ownedScreenGui.Parent then
            self._ownedScreenGui:Destroy()
        end
    end
end

return TrackerCard
