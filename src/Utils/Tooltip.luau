--[[
    AcrylicUI - Tooltip Manager

    Floating monochrome tooltip that automatically appears when a component's
    title or description is truncated (or when explicit Tooltip text is provided).
]]

local Services = require(script.Parent.Parent.Utils.Services)
local Create = require(script.Parent.Parent.Utils.Create)
local Colors = require(script.Parent.Parent.Constants.Colors)
local Sizes = require(script.Parent.Parent.Constants.Sizes)
local Fonts = require(script.Parent.Parent.Constants.Fonts)
local Layers = require(script.Parent.Parent.Constants.Layers)
local RandomString = require(script.Parent.Parent.Utils.RandomString)

local Tooltip = {}

export type TooltipPayload = {
    Title: string?,
    Text: string?,
    Tooltip: string?,
    Labels: { TextLabel }?,
    Force: boolean?,
    Trigger: GuiObject?,
    Window: any?,
}

type TooltipHostState = {
    Root: GuiBase2d,
    Frame: Frame,
    Stroke: UIStroke,
    Scale: UIScale,
    TitleLabel: TextLabel,
    BodyLabel: TextLabel,
    ThemeConn: { Disconnect: () -> () }?,
    ActiveOwner: GuiObject?,
    Token: number,
}

local Hosts: { [Instance]: TooltipHostState } = {}

local function resolveHostRoot(target: GuiObject, windowHint: any?): GuiBase2d?
    if windowHint and windowHint._screenGui and windowHint._screenGui.Parent then
        return windowHint._screenGui
    end
    local ancestor = target:FindFirstAncestorOfClass("ScreenGui")
    if ancestor then
        return ancestor
    end
    return nil
end

local function isAnyLabelTruncated(labels: { TextLabel }?): boolean
    if type(labels) ~= "table" then
        return false
    end
    for _, label in ipairs(labels) do
        if label and label.Parent and label.Visible and label.Text ~= "" and not label.TextFits then
            return true
        end
    end
    return false
end

local function applyTheme(host: TooltipHostState)
    if not host.Frame or not host.Frame.Parent then
        return
    end
    host.Frame.BackgroundColor3 = Colors.Background
    host.Stroke.Color = Colors.AccentBorder or Colors.Border
    host.TitleLabel.TextColor3 = Colors.Text
    host.BodyLabel.TextColor3 = Colors.TextDark
end

local function getOrCreateHost(root: GuiBase2d): TooltipHostState
    local existing = Hosts[root]
    if existing and existing.Frame and existing.Frame.Parent == root then
        return existing
    end
    if existing and existing.ThemeConn then
        existing.ThemeConn:Disconnect()
    end

    local tipZ = (Layers.Tooltip and Layers.Tooltip.Container) or 5000
    local frame = Create.Instance("Frame", {
        Name = RandomString.new(),
        PreserveName = true,
        Active = false,
        BackgroundColor3 = Colors.Background,
        BackgroundTransparency = 0.02,
        BorderSizePixel = 0,
        AutomaticSize = Enum.AutomaticSize.XY,
        Size = UDim2.fromOffset(0, 0),
        Visible = false,
        ZIndex = tipZ,
        Parent = root,
    })
    Create.Corner(frame, Sizes.Corner.Medium or 8)
    local stroke = Create.Stroke(frame, Colors.AccentBorder or Colors.Border, 0.15, 1, {
        BorderStrokePosition = Enum.BorderStrokePosition.Inner,
        LineJoinMode = Enum.LineJoinMode.Round,
    })
    Create.Gradient(stroke, {
        Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(185, 185, 185)),
        Rotation = 90,
    })
    Create.Shadow(frame, {
        Transparency = 0.35,
        BlurRadius = 12,
        Offset = UDim2.fromOffset(0, 4),
        ShowBehindParent = false,
    })
    Create.Padding(frame, 7, 7, 10, 10)
    Create.Instance("UISizeConstraint", {
        MaxSize = Vector2.new(290, 180),
        Parent = frame,
    })
    Create.ListLayout(frame, 2, Enum.SortOrder.LayoutOrder)

    local scale = Create.Instance("UIScale", {
        Scale = 0.95,
        Parent = frame,
    })

    local titleLabel = Create.Instance("TextLabel", {
        Name = "TooltipTitle",
        FontFace = Fonts.Medium,
        TextColor3 = Colors.Text,
        Text = "",
        TextSize = 11,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextWrapped = true,
        AutomaticSize = Enum.AutomaticSize.XY,
        Size = UDim2.fromOffset(0, 0),
        BackgroundTransparency = 1,
        LayoutOrder = 1,
        ZIndex = tipZ + 1,
        Parent = frame,
    })

    local bodyLabel = Create.Instance("TextLabel", {
        Name = "TooltipBody",
        FontFace = Fonts.Light,
        TextColor3 = Colors.TextDark,
        Text = "",
        TextSize = 10,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextWrapped = true,
        AutomaticSize = Enum.AutomaticSize.XY,
        Size = UDim2.fromOffset(0, 0),
        BackgroundTransparency = 1,
        Visible = false,
        LayoutOrder = 2,
        ZIndex = tipZ + 1,
        Parent = frame,
    })

    local state: TooltipHostState = {
        Root = root,
        Frame = frame,
        Stroke = stroke,
        Scale = scale,
        TitleLabel = titleLabel,
        BodyLabel = bodyLabel,
        ThemeConn = nil,
        ActiveOwner = nil,
        Token = 0,
    }

    if type(Colors.OnThemeChanged) == "function" then
        state.ThemeConn = Colors:OnThemeChanged(function()
            applyTheme(state)
        end)
    end

    Hosts[root] = state
    return state
end

local function positionHostForTarget(host: TooltipHostState, target: GuiObject)
    local rootAbs = host.Root.AbsolutePosition
    local rootSize = host.Root.AbsoluteSize
    if rootSize.X <= 1 or rootSize.Y <= 1 then
        local cam = workspace.CurrentCamera
        rootSize = if cam then cam.ViewportSize else Vector2.new(1280, 720)
    end

    local targetAbs = target.AbsolutePosition
    local targetSize = target.AbsoluteSize
    local tipSize = host.Frame.AbsoluteSize

    local relLeft = targetAbs.X - rootAbs.X
    local relTop = targetAbs.Y - rootAbs.Y

    local tipX = math.round(relLeft + (targetSize.X - tipSize.X) * 0.5)
    tipX = math.clamp(tipX, 8, math.max(8, rootSize.X - tipSize.X - 8))

    local gap = 6
    local tipY = relTop - tipSize.Y - gap
    if tipY < 62 then
        tipY = relTop + targetSize.Y + gap
    end
    tipY = math.clamp(tipY, 8, math.max(8, rootSize.Y - tipSize.Y - 8))

    host.Frame.Position = UDim2.fromOffset(tipX, tipY)
end

local function showHost(
    host: TooltipHostState,
    target: GuiObject,
    titleText: string,
    bodyText: string?
)
    if not host.Frame or not host.Frame.Parent or not target.Parent then
        return
    end

    applyTheme(host)
    host.TitleLabel.Text = titleText
    if bodyText and bodyText ~= "" then
        host.BodyLabel.Text = bodyText
        host.BodyLabel.Visible = true
    else
        host.BodyLabel.Text = ""
        host.BodyLabel.Visible = false
    end

    host.Frame.Visible = true
    host.Frame.BackgroundTransparency = 0.25
    host.TitleLabel.TextTransparency = 0.25
    host.BodyLabel.TextTransparency = 0.25
    host.Stroke.Transparency = 0.45
    host.Scale.Scale = 0.94

    -- Wait one layout pass so AutomaticSize resolves before clamping coordinates
    positionHostForTarget(host, target)
    task.defer(function()
        if host.ActiveOwner == target and host.Frame.Visible then
            positionHostForTarget(host, target)
        end
    end)

    local info = TweenInfo.new(0.14, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)
    local function play(inst: Instance, props: { [string]: any })
        local ok, tween = pcall(function()
            return Services.TweenService:Create(inst, info, props)
        end)
        if ok and tween then
            tween:Play()
        else
            for k, v in pairs(props) do
                (inst :: any)[k] = v
            end
        end
    end

    play(host.Frame, { BackgroundTransparency = 0.02 })
    play(host.TitleLabel, { TextTransparency = 0 })
    play(host.BodyLabel, { TextTransparency = 0 })
    play(host.Stroke, { Transparency = 0.15 })
    play(host.Scale, { Scale = 1 })
end

local function hideHost(host: TooltipHostState)
    host.Token += 1
    host.ActiveOwner = nil
    if host.Frame and host.Frame.Parent then
        host.Frame.Visible = false
    end
end

function Tooltip.Attach(
    target: GuiObject,
    getPayload: () -> TooltipPayload,
    triggerOverride: GuiObject?,
    windowHint: any?
): { Disconnect: () -> () }
    local trigger = triggerOverride or target
    local connections: { RBXScriptConnection } = {}
    local hoverToken = 0
    local activeHost: TooltipHostState? = nil

    local function cancelAndHide()
        hoverToken += 1
        if activeHost and activeHost.ActiveOwner == target then
            hideHost(activeHost)
        end
        activeHost = nil
    end

    table.insert(
        connections,
        trigger.MouseEnter:Connect(function()
            hoverToken += 1
            local token = hoverToken

            task.delay(0.24, function()
                if hoverToken ~= token or not target.Parent then
                    return
                end

                local payload = getPayload()
                if not payload then
                    return
                end

                local customTip = payload.Tooltip
                local hasCustom = type(customTip) == "string" and customTip ~= ""
                local truncated = isAnyLabelTruncated(payload.Labels)
                if not payload.Force and not hasCustom and not truncated then
                    return
                end

                local titleText = if hasCustom
                    then tostring(customTip)
                    else tostring(payload.Title or "")
                local bodyText = if hasCustom
                    then (if type(payload.Text) == "string" and payload.Text ~= ""
                        then payload.Text
                        else nil)
                    else payload.Text

                if titleText == "" and (not bodyText or bodyText == "") then
                    return
                end

                local root = resolveHostRoot(target, payload.Window or windowHint)
                if not root then
                    return
                end

                local host = getOrCreateHost(root)
                activeHost = host
                host.Token += 1
                host.ActiveOwner = target
                showHost(host, target, titleText, bodyText)
            end)
        end)
    )

    table.insert(connections, trigger.MouseLeave:Connect(cancelAndHide))
    table.insert(
        connections,
        target:GetPropertyChangedSignal("Visible"):Connect(function()
            if not target.Visible then
                cancelAndHide()
            end
        end)
    )

    return {
        Disconnect = function()
            cancelAndHide()
            for _, conn in ipairs(connections) do
                conn:Disconnect()
            end
            table.clear(connections)
        end,
    }
end

function Tooltip.Cleanup(root: Instance?)
    if not root then
        return
    end
    local host = Hosts[root]
    if not host then
        return
    end
    Hosts[root] = nil
    if host.ThemeConn then
        host.ThemeConn:Disconnect()
        host.ThemeConn = nil
    end
    if host.Frame and host.Frame.Parent then
        host.Frame:Destroy()
    end
end

return Tooltip
