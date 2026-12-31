--[[
    AcrylicUI - Instance Creation Utilities

    Helper functions for creating and configuring UI instances.
]]

local Constants = {
    Colors = require(script.Parent.Parent.Constants.Colors),
    Sizes = require(script.Parent.Parent.Constants.Sizes),
    Fonts = require(script.Parent.Parent.Constants.Fonts),
    Defaults = require(script.Parent.Parent.Constants.Defaults),
    Layers = require(script.Parent.Parent.Constants.Layers),
}

local IconResolver = require(script.Parent.IconResolver)
local Services = require(script.Parent.Services)
local Tween = require(script.Parent.Tween)

local Create = {}

local INTERNAL_PROPERTIES = {
    Parent = true,
    Name = true,
    PreserveName = true,
    RandomizeName = true,
}

local stealthNameCounter = 0
local stealthNameSeed = math.floor((os.clock() * 1000000) % 1000000000)
local _iconPartChildren: { [Instance]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local _iconPartConnections: { [ImageLabel]: { RBXScriptConnection } } = setmetatable(
    {},
    { __mode = "k" }
) :: any

local function nextStealthName(): string
    stealthNameCounter += 1
    return "_A" .. tostring(stealthNameSeed) .. "_" .. tostring(stealthNameCounter)
end

local function applyNamePolicy(instance: Instance, className: string, properties: { [string]: any })
    if properties.PreserveName == true and properties.Name ~= nil then
        instance.Name = tostring(properties.Name)
        return
    end

    if properties.RandomizeName == true or className == "ScreenGui" then
        instance.Name = nextStealthName()
    end
end

--[[
    Creates a new instance with properties

    @param className string - The class name of the instance
    @param properties table - Properties to apply
    @return Instance - The created instance

    @example
    local frame = Create.Instance("Frame", {
        Name = "Container",
        BackgroundColor3 = Colors.Background,
        Size = UDim2.new(1, 0, 1, 0),
        Parent = screenGui
    })
]]
function Create.Instance(className: string, properties: { [string]: any }): Instance
    local instance = Instance.new(className)

    for property, value in pairs(properties) do
        if not INTERNAL_PROPERTIES[property] then
            instance[property] = value
        end
    end

    applyNamePolicy(instance, className, properties)

    -- Set parent last to avoid unnecessary property updates
    if properties.Parent then
        instance.Parent = properties.Parent
    end

    return instance
end

--[[
    Creates a UICorner with specified radius

    @param parent Instance - Parent to attach corner to
    @param radius number? - Corner radius in pixels (default: 5)
    @return UICorner
]]
function Create.Corner(parent: Instance, radius: number?): UICorner
    return Create.Instance("UICorner", {
        CornerRadius = UDim.new(0, radius or Constants.Sizes.Corner.Medium),
        Parent = parent,
    }) :: UICorner
end

--[[
    Creates a UIStroke border

    @param parent Instance - Parent to attach stroke to
    @param color Color3? - Stroke color (default: Border color)
    @param transparency number? - Stroke transparency (default: 0)
    @param thickness number? - Stroke thickness (default: 1)
    @return UIStroke
]]
export type StrokeConfig = {
    ApplyStrokeMode: Enum.ApplyStrokeMode?,
    BorderStrokePosition: Enum.BorderStrokePosition?,
    BorderOffset: UDim?,
    StrokeSizingMode: Enum.StrokeSizingMode?,
    LineJoinMode: Enum.LineJoinMode?,
    ZIndex: number?,
    Enabled: boolean?,
}

export type GradientConfig = {
    Name: string?,
    Color: (ColorSequence | { Color3 })?,
    Transparency: (NumberSequence | number)?,
    Rotation: number?,
    Offset: Vector2?,
    Scale: number?,
    Type: any?,
    TileMode: any?,
    Enabled: boolean?,
}

export type ShadowConfig = {
    Name: string?,
    Color: Color3?,
    Transparency: number?,
    BlurRadius: (UDim | number)?,
    Offset: (UDim2 | Vector2)?,
    Spread: (UDim2 | Vector2 | number)?,
    ShowBehindParent: boolean?,
    Mode: any?,
    ZIndex: number?,
    Enabled: boolean?,
}

function Create.Stroke(
    parent: Instance,
    color: Color3?,
    transparency: number?,
    thickness: number?,
    config: StrokeConfig?
): UIStroke
    local resolvedConfig = config or {}
    local stroke = Create.Instance("UIStroke", {
        ApplyStrokeMode = resolvedConfig.ApplyStrokeMode or Enum.ApplyStrokeMode.Border,
        LineJoinMode = resolvedConfig.LineJoinMode or Enum.LineJoinMode.Round,
        Color = color or Constants.Colors.Border,
        Transparency = transparency or 0,
        Thickness = thickness or 1,
        ZIndex = resolvedConfig.ZIndex or 1,
        Enabled = if resolvedConfig.Enabled ~= nil then resolvedConfig.Enabled else true,
    }) :: UIStroke

    local uiStroke = stroke :: any
    if resolvedConfig.BorderStrokePosition ~= nil then
        pcall(function()
            uiStroke.BorderStrokePosition = resolvedConfig.BorderStrokePosition
        end)
    end
    if resolvedConfig.BorderOffset ~= nil then
        pcall(function()
            uiStroke.BorderOffset = resolvedConfig.BorderOffset
        end)
    end
    if resolvedConfig.StrokeSizingMode ~= nil then
        pcall(function()
            uiStroke.StrokeSizingMode = resolvedConfig.StrokeSizingMode
        end)
    end

    stroke.Parent = parent
    return stroke
end

--[[
    Creates a UIGradient modifier on a GuiObject, UIStroke, or UIShadow
]]
function Create.Gradient(parent: Instance, config: GradientConfig?): UIGradient
    local resolvedConfig = config or {}
    local gradient = Instance.new("UIGradient")
    if resolvedConfig.Name then
        gradient.Name = resolvedConfig.Name
    end

    local colorValue = resolvedConfig.Color
    if typeof(colorValue) == "ColorSequence" then
        gradient.Color = colorValue
    elseif type(colorValue) == "table" and #colorValue >= 2 then
        gradient.Color = ColorSequence.new(colorValue[1], colorValue[2])
    end

    local transValue = resolvedConfig.Transparency
    if typeof(transValue) == "NumberSequence" then
        gradient.Transparency = transValue
    elseif type(transValue) == "number" then
        gradient.Transparency = NumberSequence.new(transValue)
    end

    gradient.Rotation = resolvedConfig.Rotation or 0
    if resolvedConfig.Offset then
        gradient.Offset = resolvedConfig.Offset
    end
    gradient.Enabled = if resolvedConfig.Enabled ~= nil then resolvedConfig.Enabled else true

    local uiGradient = gradient :: any
    if resolvedConfig.Scale ~= nil then
        pcall(function()
            uiGradient.Scale = resolvedConfig.Scale
        end)
    end
    if resolvedConfig.Type ~= nil then
        pcall(function()
            uiGradient.Type = resolvedConfig.Type
        end)
    end
    if resolvedConfig.TileMode ~= nil then
        pcall(function()
            uiGradient.TileMode = resolvedConfig.TileMode
        end)
    end

    gradient.Parent = parent
    return gradient
end

--[[
    Creates a native UIShadow modifier when supported by the runtime
]]
function Create.Shadow(parent: Instance, config: ShadowConfig?): Instance?
    local ok, shadow = pcall(Instance.new, "UIShadow")
    if not ok or not shadow then
        return nil
    end

    local resolvedConfig = config or {}
    local uiShadow = shadow :: any

    local blurRadius = resolvedConfig.BlurRadius
    local resolvedBlur = if typeof(blurRadius) == "UDim"
        then blurRadius
        else UDim.new(0, if type(blurRadius) == "number" then blurRadius else 10)

    local offset = resolvedConfig.Offset
    local resolvedOffset = if typeof(offset) == "UDim2"
        then offset
        elseif typeof(offset) == "Vector2" then UDim2.fromOffset(offset.X, offset.Y)
        else UDim2.fromOffset(0, 3)

    local spread = resolvedConfig.Spread
    local resolvedSpread = if typeof(spread) == "UDim2"
        then spread
        elseif typeof(spread) == "Vector2" then UDim2.fromOffset(spread.X, spread.Y)
        elseif type(spread) == "number" then UDim2.fromOffset(spread, spread)
        else UDim2.fromOffset(0, 0)

    uiShadow.Name = resolvedConfig.Name or "Shadow"
    uiShadow.Color = resolvedConfig.Color or Color3.fromRGB(0, 0, 0)
    uiShadow.Transparency = if resolvedConfig.Transparency ~= nil
        then resolvedConfig.Transparency
        else 0.45
    uiShadow.BlurRadius = resolvedBlur
    uiShadow.Offset = resolvedOffset
    uiShadow.Spread = resolvedSpread
    uiShadow.ShowBehindParent = if resolvedConfig.ShowBehindParent ~= nil
        then resolvedConfig.ShowBehindParent
        else false

    if resolvedConfig.Mode ~= nil then
        uiShadow.Mode = resolvedConfig.Mode
    else
        local applyMode = (Enum :: any).ApplyShadowMode
        if applyMode and applyMode.Shape then
            uiShadow.Mode = applyMode.Shape
        end
    end

    uiShadow.ZIndex = if resolvedConfig.ZIndex ~= nil then resolvedConfig.ZIndex else -1
    uiShadow.Enabled = if resolvedConfig.Enabled ~= nil then resolvedConfig.Enabled else true
    uiShadow.Parent = parent

    return shadow
end

--[[
    Creates a UIPadding

    @param parent Instance - Parent to attach padding to
    @param top number? - Top padding
    @param bottom number? - Bottom padding
    @param left number? - Left padding
    @param right number? - Right padding
    @return UIPadding
]]
function Create.Padding(
    parent: Instance,
    top: number?,
    bottom: number?,
    left: number?,
    right: number?
): UIPadding
    return Create.Instance("UIPadding", {
        PaddingTop = UDim.new(0, top or 0),
        PaddingBottom = UDim.new(0, bottom or 0),
        PaddingLeft = UDim.new(0, left or 0),
        PaddingRight = UDim.new(0, right or 0),
        Parent = parent,
    }) :: UIPadding
end

--[[
    Creates a UIListLayout

    @param parent Instance - Parent to attach layout to
    @param padding number? - Padding between elements
    @param sortOrder Enum.SortOrder? - Sort order
    @param direction Enum.FillDirection? - Fill direction
    @return UIListLayout
]]
function Create.ListLayout(
    parent: Instance,
    padding: number?,
    sortOrder: Enum.SortOrder?,
    direction: Enum.FillDirection?
): UIListLayout
    return Create.Instance("UIListLayout", {
        Padding = UDim.new(0, padding or 0),
        SortOrder = sortOrder or Enum.SortOrder.LayoutOrder,
        FillDirection = direction or Enum.FillDirection.Vertical,
        Parent = parent,
    }) :: UIListLayout
end

--[[
    Creates a UIGridLayout

    @param parent Instance - Parent to attach layout to
    @param cellSize UDim2 - Size of each cell
    @param cellPadding UDim2? - Padding between cells
    @return UIGridLayout
]]
function Create.GridLayout(parent: Instance, cellSize: UDim2, cellPadding: UDim2?): UIGridLayout
    return Create.Instance("UIGridLayout", {
        CellSize = cellSize,
        CellPadding = cellPadding or UDim2.new(0, 5, 0, 5),
        SortOrder = Enum.SortOrder.LayoutOrder,
        Parent = parent,
    }) :: UIGridLayout
end

function Create.GetDescription(config: { [string]: any }?): string?
    if not config then
        return nil
    end

    local description = config.Description or config.Desc
    if description == nil or description == "" then
        return nil
    end

    return tostring(description)
end

function Create.ComponentLabel(
    parent: Instance,
    text: string,
    hasDescription: boolean,
    rightPadding: number?,
    labelCenterOffset: number?
): TextLabel
    return Create.Instance("TextLabel", {
        Name = "Label",
        FontFace = Constants.Fonts.Regular,
        TextColor3 = Constants.Colors.Text,
        Text = text,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
        BackgroundTransparency = 1,
        Position = if hasDescription
            then UDim2.new(
                0,
                Constants.Sizes.Component.LabelLeft or 10,
                0,
                Constants.Sizes.Component.LabelTop or 7
            )
            else UDim2.new(
                0,
                Constants.Sizes.Component.LabelLeft or 10,
                0.5,
                -(labelCenterOffset or Constants.Sizes.Component.LabelCenterOffset or 10)
            ),
        TextSize = Constants.Fonts.Size.Normal,
        Size = UDim2.new(1, -(rightPadding or 50), 0, Constants.Sizes.Component.LabelHeight or 20),
        Parent = parent,
    }) :: TextLabel
end

local function measureSingleLineTextWidth(label: TextLabel, size: number, plainText: string): number
    local okBounds, bounds = pcall(function()
        local params = Instance.new("GetTextBoundsParams")
        params.Text = plainText
        params.Font = label.FontFace
        params.Size = size
        params.Width = 10000
        return Services.TextService:GetTextBoundsAsync(params)
    end)
    if okBounds and typeof(bounds) == "Vector2" then
        return bounds.X
    end

    local okSize, legacyBounds = pcall(function()
        return Services.TextService:GetTextSize(
            plainText,
            size,
            Enum.Font.GothamMedium,
            Vector2.new(10000, 100)
        )
    end)
    if okSize and typeof(legacyBounds) == "Vector2" then
        return legacyBounds.X
    end

    return #plainText * (size * 0.56)
end

function Create.GetEffectiveScale(gui: Instance): number
    local scale = 1
    local cur: Instance? = gui
    while cur do
        local s = cur:FindFirstChildOfClass("UIScale")
        if s and s.Scale > 0.05 then
            scale *= s.Scale
        end
        if cur:IsA("ScreenGui") then
            break
        end
        cur = cur.Parent
    end
    return scale
end

function Create.FitLabelText(
    label: TextLabel?,
    maxSize: number?,
    minSize: number?
): { Disconnect: () -> () }?
    if not label then
        return nil
    end

    local upper = math.max(8, maxSize or Constants.Fonts.Size.Normal or 14)
    local lower = math.clamp(minSize or 10, 8, upper)
    local connections: { RBXScriptConnection } = {}
    local fitting = false

    local function refit()
        if fitting or not label or not label.Parent then
            return
        end
        local absW = label.AbsoluteSize.X
        if absW <= 2 then
            return
        end

        fitting = true
        local effectiveScale = Create.GetEffectiveScale(label)
        local logicalW = (absW / math.max(0.1, effectiveScale)) - 2
        local rawText = label.Text or ""
        local plainText = if label.RichText then (rawText:gsub("<[^>]+>", "")) else rawText

        if plainText == "" or logicalW <= 4 then
            label.TextSize = upper
            fitting = false
            return
        end

        local chosen = lower
        for candidate = upper, lower, -1 do
            if measureSingleLineTextWidth(label, candidate, plainText) <= logicalW then
                chosen = candidate
                break
            end
        end

        if label.TextSize ~= chosen then
            label.TextSize = chosen
        end
        fitting = false
    end

    table.insert(connections, label:GetPropertyChangedSignal("AbsoluteSize"):Connect(refit))
    table.insert(connections, label:GetPropertyChangedSignal("Text"):Connect(refit))

    local winGui = label:FindFirstAncestorOfClass("ScreenGui")
    if winGui then
        local containerScale = winGui:FindFirstChildWhichIsA("UIScale", true)
        if containerScale then
            table.insert(
                connections,
                containerScale:GetPropertyChangedSignal("Scale"):Connect(refit)
            )
        end
    end

    task.defer(refit)

    return {
        Disconnect = function()
            for _, c in ipairs(connections) do
                c:Disconnect()
            end
            table.clear(connections)
        end,
    }
end

function Create.HoverEffect(
    trigger: GuiObject,
    target: Instance,
    hoverTransparency: number,
    normalTransparency: number,
    canHover: (() -> boolean)?
): (RBXScriptConnection, RBXScriptConnection)
    local enter = trigger.MouseEnter:Connect(function()
        if canHover and not canHover() then
            return
        end

        Tween.Create(target, { BackgroundTransparency = hoverTransparency }, "Fast")
    end)

    local leave = trigger.MouseLeave:Connect(function()
        Tween.Create(target, { BackgroundTransparency = normalTransparency }, "Fast")
    end)

    return enter, leave
end

function Create.Configurable(
    target: any,
    flag: string?,
    typeName: string,
    getter: () -> any,
    setter: (value: any) -> ()
)
    if flag and target._window and target._window.RegisterConfigElement then
        target._window:RegisterConfigElement(flag, typeName, getter, setter)
    end
end

local function syncIconParts(imageLabel: ImageLabel)
    for _, child in ipairs(imageLabel:GetChildren()) do
        if _iconPartChildren[child] and child:IsA("ImageLabel") then
            child.ImageColor3 = imageLabel.ImageColor3
            child.ImageTransparency = imageLabel.ImageTransparency
        end
    end
end

local function clearIconParts(imageLabel: ImageLabel)
    local connections = _iconPartConnections[imageLabel]
    if connections then
        _iconPartConnections[imageLabel] = nil
        for _, connection in ipairs(connections) do
            connection:Disconnect()
        end
    end

    for _, child in ipairs(imageLabel:GetChildren()) do
        if _iconPartChildren[child] then
            _iconPartChildren[child] = nil
            child:Destroy()
        end
    end
end

local function applyResolvedIcon(imageLabel: ImageLabel, resolved: { [string]: any }): boolean
    if not resolved.Image then
        return false
    end

    clearIconParts(imageLabel)

    imageLabel.Image = resolved.Image
    imageLabel.ImageRectOffset = resolved.ImageRectOffset
        or resolved.ImageRectPosition
        or Vector2.zero
    imageLabel.ImageRectSize = resolved.ImageRectSize or Vector2.zero
    imageLabel.Visible = true

    local parts = resolved.Parts
    local createdPart = false
    if type(parts) == "table" then
        for index, part in ipairs(parts) do
            local partResolved = IconResolver.Resolve(part, resolved.Pack)
            if partResolved and partResolved.Image then
                local partLabel = Create.Instance("ImageLabel", {
                    BackgroundTransparency = 1,
                    ImageColor3 = imageLabel.ImageColor3,
                    ImageTransparency = imageLabel.ImageTransparency,
                    Image = partResolved.Image,
                    ImageRectOffset = partResolved.ImageRectOffset
                        or partResolved.ImageRectPosition
                        or Vector2.zero,
                    ImageRectSize = partResolved.ImageRectSize or Vector2.zero,
                    Position = UDim2.new(0, 0, 0, 0),
                    Size = UDim2.new(1, 0, 1, 0),
                    ScaleType = imageLabel.ScaleType,
                    ZIndex = imageLabel.ZIndex + index,
                    RandomizeName = true,
                    Parent = imageLabel,
                }) :: ImageLabel

                _iconPartChildren[partLabel] = true
                createdPart = true
            end
        end
    end

    if createdPart then
        _iconPartConnections[imageLabel] = {
            imageLabel:GetPropertyChangedSignal("ImageColor3"):Connect(function()
                syncIconParts(imageLabel)
            end),
            imageLabel:GetPropertyChangedSignal("ImageTransparency"):Connect(function()
                syncIconParts(imageLabel)
            end),
        }
    end

    return true
end

--[[
    Applies an icon to an ImageLabel.

    Accepts:
        "rbxassetid://12345" -> pass-through asset
        12345 / "12345"      -> normalized to rbxassetid://12345
        "solar/home-bold"    -> pack path
        "solar:home-bold"    -> WindUI-compatible pack path
        "home"               -> current default pack via IconsType
        layered descriptors   -> renders Parts as child ImageLabels
        nil / "" / unknown   -> hides the label (or applies fallbackIcon)

    @param imageLabel ImageLabel - target
    @param icon (string | number)? - the user-supplied icon value
    @param fallbackIcon (string | number)? - optional icon to use when pack
        resolution fails or the input is missing
    @return boolean - true if an icon was applied, false if hidden
]]
function Create.ApplyIcon(
    imageLabel: ImageLabel,
    icon: (string | number)?,
    fallbackIcon: (string | number)?
): boolean
    if imageLabel == nil then
        return false
    end

    local resolved = IconResolver.Resolve(icon)
    if not resolved then
        resolved = IconResolver.Resolve(fallbackIcon)
    end

    if resolved and applyResolvedIcon(imageLabel, resolved) then
        return true
    end

    clearIconParts(imageLabel)
    imageLabel.Image = ""
    imageLabel.ImageRectOffset = Vector2.zero
    imageLabel.ImageRectSize = Vector2.zero
    imageLabel.Visible = false
    return false
end

function Create.Description(
    parent: Instance,
    text: string?,
    position: UDim2,
    size: UDim2
): TextLabel?
    if not text then
        return nil
    end

    return Create.Instance("TextLabel", {
        Name = "Description",
        FontFace = Constants.Fonts.Light,
        TextColor3 = Constants.Colors.TextDark,
        Text = text,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
        BackgroundTransparency = 1,
        TextSize = Constants.Fonts.Size.Tiny,
        Position = position,
        Size = size,
        Parent = parent,
    }) :: TextLabel
end

function Create.IsSectionRowParent(parent: Instance?): boolean
    local current = parent
    local depth = 0
    while current and depth < 6 do
        if current:GetAttribute("SectionCardBody") == true then
            return true
        end
        current = current.Parent
        depth += 1
    end
    return false
end

function Create.GetRowTransparencies(component: any): (number, number, number)
    local commonDefaults = (Constants.Defaults.Components and Constants.Defaults.Components.Common)
        or {}
    if component and component._isSectionRow then
        return 1, 0.58, 0.38
    end
    return (commonDefaults.SurfaceTransparency or 0.1),
        (commonDefaults.HoverTransparency or 0.02),
        (commonDefaults.PressedTransparency or 0)
end

function Create.Blockable(target: any, frame: Instance)
    target._blocked = false
    local messages = Constants.Defaults.Messages or {}
    local commonDefaults = Constants.Defaults.Components and Constants.Defaults.Components.Common
        or {}
    local blockerLayers = Constants.Layers.Blocker or {}

    target._blocker = Create.Instance("TextButton", {
        Name = "Blocker",
        Text = commonDefaults.EmptyText or "",
        AutoButtonColor = false,
        Active = true,
        BackgroundColor3 = Constants.Colors.Background,
        BackgroundTransparency = commonDefaults.BlockerTransparency or 0.22,
        BorderSizePixel = 0,
        Position = UDim2.new(0, 0, 0, 0),
        Size = UDim2.new(1, 0, 1, 0),
        Visible = false,
        ZIndex = blockerLayers.Overlay or 1000,
        Parent = frame,
    }) :: TextButton

    Create.Corner(target._blocker, Constants.Sizes.Corner.Medium)

    target._blockerLabel = Create.Instance("TextLabel", {
        Name = "BlockerLabel",
        FontFace = Constants.Fonts.Regular,
        TextColor3 = Constants.Colors.Text,
        Text = messages.Blocked or "Blocked",
        TextXAlignment = Enum.TextXAlignment.Center,
        TextYAlignment = Enum.TextYAlignment.Center,
        TextTruncate = Enum.TextTruncate.AtEnd,
        BackgroundTransparency = 1,
        TextSize = Constants.Fonts.Size.Small,
        Position = UDim2.new(0, 10, 0, 0),
        Size = UDim2.new(1, -20, 1, 0),
        ZIndex = blockerLayers.Label or 1001,
        Parent = target._blocker,
    }) :: TextLabel

    function target:Block(text: string?)
        local blockText = if text == nil or tostring(text) == ""
            then (messages.Blocked or "Blocked")
            else tostring(text)
        self._blocked = true
        self._blockerLabel.Text = blockText
        self._blocker.Visible = true
    end

    function target:Unblock()
        self._blocked = false
        self._blocker.Visible = false
    end

    function target:IsBlocked(): boolean
        return self._blocked == true
    end
end

function Create.ApplyHighestScreenPriority(screenGui: ScreenGui)
    if not screenGui or not screenGui:IsA("ScreenGui") then
        return
    end

    screenGui.IgnoreGuiInset = true
    screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Global
    screenGui.DisplayOrder = Constants.Layers.DisplayOrder or 2147483647
    screenGui.ResetOnSpawn = false

    pcall(function()
        (screenGui :: any).OnTopOfCoreBlur = true
    end)
    if Services.Protection and type(Services.Protection.SetHiddenProperty) == "function" then
        pcall(Services.Protection.SetHiddenProperty, screenGui, "OnTopOfCoreBlur", true)
    end
end

return Create
