--[[
    AcrylicUI - Slider Component

    A draggable slider for numeric value selection.
]]

local Services = require(script.Parent.Parent.Utils.Services)

local Create = require(script.Parent.Parent.Utils.Create)
local BaseComponent = require(script.Parent.Parent.Core.BaseComponent)
local Tween = require(script.Parent.Parent.Utils.Tween)
local Colors = require(script.Parent.Parent.Constants.Colors)
local Sizes = require(script.Parent.Parent.Constants.Sizes)
local Fonts = require(script.Parent.Parent.Constants.Fonts)
local Defaults = require(script.Parent.Parent.Constants.Defaults)

local Slider = {}
Slider.__index = Slider
setmetatable(Slider, { __index = BaseComponent })
local SliderDefaults = Defaults.Slider
local ComponentDefaults = Defaults.Components or {}
local SliderComponentDefaults = ComponentDefaults.Slider or {}

export type SliderConfig = {
    Name: string?,
    Description: string?,
    Desc: string?,
    Min: number?,
    Max: number?,
    Default: number?,
    Increment: number?,
    Flag: string?,
    Callback: ((value: number) -> ())?,
}

export type SliderObject = {
    SetValue: (self: SliderObject, value: number) -> (),
    GetValue: (self: SliderObject) -> number,
    SetMin: (self: SliderObject, min: number) -> (),
    SetMax: (self: SliderObject, max: number) -> (),
    Block: (self: SliderObject, text: string?) -> (),
    Unblock: (self: SliderObject) -> (),
    IsBlocked: (self: SliderObject) -> boolean,
    Destroy: (self: SliderObject) -> (),
}

local function isFiniteNumber(value: any): boolean
    return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

local function resolveNumber(value: any, fallback: number): number
    if isFiniteNumber(value) then
        return value
    end

    return fallback
end

local function resolveRange(minValue: any, maxValue: any): (number, number)
    local min = resolveNumber(minValue, SliderDefaults.Min)
    local max = resolveNumber(maxValue, SliderDefaults.Max)

    if max < min then
        min, max = max, min
    end

    return min, max
end

local function resolveIncrement(increment: any): number
    local resolved = resolveNumber(increment, SliderDefaults.Increment)
    if resolved <= 0 then
        return SliderDefaults.Increment
    end

    return resolved
end

local function normalizeValue(
    value: any,
    fallback: number,
    min: number,
    max: number,
    increment: number
): number
    local resolved = resolveNumber(value, fallback)
    local snapped = math.floor(resolved / increment + 0.5) * increment

    return math.clamp(snapped, min, max)
end

--[[
    Creates a new slider component

    @param parent Instance - Parent container
    @param config SliderConfig - Slider configuration
    @return SliderObject - Slider control object
]]
function Slider.new(parent: Instance, config: SliderConfig, window): SliderObject
    config = config or {}

    local name = config.Name or SliderComponentDefaults.Name or "Slider"
    local min, max = resolveRange(config.Min, config.Max)
    local increment = resolveIncrement(config.Increment)
    local value = normalizeValue(config.Default, SliderDefaults.Value, min, max, increment)
    local description = Create.GetDescription(config)
    local hasDescription = description ~= nil
    local height = if hasDescription
        then (Sizes.Slider.HeightWithDescription or 60)
        else (Sizes.Slider.Height or 46)

    local self = BaseComponent.new(Slider, {
        Parent = parent,
        Size = UDim2.new(1, 0, 0, height),
        Blockable = true,
        Flag = config.Flag,
        Window = window,
    })

    local isSectionRow = self._isSectionRow == true
    if isSectionRow then
        height = if hasDescription then 56 else 44
        self._frame.Size = UDim2.new(1, 0, 0, height)
    end

    self._min = min
    self._max = max
    self._increment = increment
    self._value = value
    self._callback = config.Callback or function() end
    self._dragging = false

    local trackPadding = if isSectionRow
        then (Sizes.Component.LabelLeft or 10)
        else (Sizes.Slider.TrackHorizontalPadding or 12)
    local headerTop = if isSectionRow
        then 6
        elseif hasDescription then (Sizes.Slider.HeaderTopWithDescription or 6)
        else (Sizes.Slider.HeaderTop or 7)
    local valueWidth = Sizes.Slider.ValueWidth or 44
    local valueRightOffset = if isSectionRow
        then (valueWidth + trackPadding)
        else (Sizes.Slider.ValueRightOffset or 56)

    -- Top row: Label left + Value readout right, description middle, track below
    local label = Create.ComponentLabel(
        self._frame,
        name,
        hasDescription,
        Sizes.Slider.DescriptionRightPadding or 72,
        Sizes.Slider.LabelCenterOffset or 18
    )
    label.Position = UDim2.new(0, trackPadding, 0, headerTop)
    label.Size = UDim2.new(1, -(trackPadding + valueRightOffset + 4), 0, 18)
    label.TextTruncate = Enum.TextTruncate.AtEnd
    self._label = label

    -- Description (optional middle line between title and track)
    local descLabel = Create.Description(
        self._frame,
        description,
        UDim2.new(
            0,
            trackPadding,
            0,
            if isSectionRow then 22 else (Sizes.Slider.DescriptionTop or 24)
        ),
        UDim2.new(1, -(trackPadding * 2), 0, Sizes.Component.DescriptionHeight or 14)
    )

    local fitSliderLabel = Create.FitLabelText(self._label, 14, 10)
    if fitSliderLabel then
        table.insert(self._connections, fitSliderLabel)
    end
    if descLabel then
        local fitSliderDesc = Create.FitLabelText(descLabel, 11, 9)
        if fitSliderDesc then
            table.insert(self._connections, fitSliderDesc)
        end
    end

    -- Value display aligned on the right of the header row
    self._valueLabel = Create.Instance("TextLabel", {
        Name = "Value",
        FontFace = Fonts.Medium,
        TextColor3 = Colors.Text,
        Text = tostring(self._value),
        TextXAlignment = Enum.TextXAlignment.Right,
        BackgroundTransparency = 1,
        Position = UDim2.new(1, -valueRightOffset, 0, headerTop),
        TextSize = Fonts.Size.Small,
        Size = UDim2.new(0, valueWidth, 0, 18),
        Parent = self._frame,
    })

    -- Bottom row: full-width slider track below title (and description when present)
    local trackHeight = if isSectionRow then 4 else (Sizes.Slider.TrackHeight or 5)
    local trackTop = if isSectionRow
        then (if hasDescription then 43 else 30)
        elseif hasDescription then (Sizes.Slider.TrackTopWithDescription or 45)
        else (Sizes.Slider.TrackTop or 31)
    self._track = Create.Instance("Frame", {
        Name = "Track",
        BackgroundColor3 = Colors.SurfaceElevated or Colors.Background,
        Position = UDim2.new(0, trackPadding, 0, trackTop),
        BorderSizePixel = 0,
        Size = UDim2.new(1, -(trackPadding * 2), 0, trackHeight),
        Parent = self._frame,
    })

    Create.Corner(self._track, Sizes.Corner.Full)

    -- Fill bar
    local range = math.max(self._max - self._min, 1)
    local initialFill = (self._value - self._min) / range
    self._fill = Create.Instance("Frame", {
        Name = "Fill",
        BackgroundColor3 = Colors.Accent,
        BorderSizePixel = 0,
        Size = UDim2.new(initialFill, 0, 1, 0),
        Parent = self._track,
    })

    Create.Corner(self._fill, Sizes.Corner.Full)

    -- Thumb knob
    local thumbSize = Sizes.Slider.ThumbSize or 12
    self._thumb = Create.Instance("Frame", {
        Name = "Thumb",
        BackgroundColor3 = Colors.Text,
        BorderSizePixel = 0,
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.new(1, 0, 0.5, 0),
        Size = UDim2.new(0, thumbSize, 0, thumbSize),
        ZIndex = 2,
        Parent = self._fill,
    })
    Create.Corner(self._thumb, Sizes.Corner.Full)
    self._thumbStroke = Create.Stroke(self._thumb, Colors.Background, 0.3, 1.5)

    local thumbScale = Create.Instance("UIScale", {
        Scale = 1,
        Parent = self._thumb,
    })

    local normalBg, hoverBg = Create.GetRowTransparencies(self)
    self._hovered = false

    self:Connect(self._frame.MouseEnter, function()
        self._hovered = true
        if not self._blocked then
            Tween.Create(self._frame, { BackgroundTransparency = hoverBg }, "Fast")
            if self._stroke then
                Tween.Create(self._stroke, { Color = Colors.AccentBorder or Colors.Border }, "Fast")
            end
        end
    end)

    self:Connect(self._frame.MouseLeave, function()
        self._hovered = false
        if not self._blocked then
            Tween.Create(self._frame, { BackgroundTransparency = normalBg }, "Fast")
            if self._stroke then
                Tween.Create(self._stroke, { Color = Colors.Border }, "Fast")
            end
        end
    end)

    self:OnThemeChanged(function()
        self._frame.BackgroundColor3 = Colors.Secondary
        if self._stroke then
            self._stroke.Color = if self._hovered
                then (Colors.AccentBorder or Colors.Border)
                else Colors.Border
        end
        if self._label then
            self._label.TextColor3 = Colors.Text
        end
        self._valueLabel.TextColor3 = Colors.Text
        self._track.BackgroundColor3 = Colors.SurfaceElevated or Colors.Background
        self._fill.BackgroundColor3 = Colors.Accent
        self._thumb.BackgroundColor3 = Colors.Text
        if self._thumbStroke then
            self._thumbStroke.Color = Colors.Background
        end
    end)

    -- Input handling
    local function handleDragBegan(input: InputObject)
        if self._blocked then
            return
        end

        if
            input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch
        then
            self._dragging = true
            Tween.Create(thumbScale, { Scale = 1.24 }, "Fast")
            self:_UpdateFromInput(input)
        end
    end

    local function handleDragEnded(input: InputObject)
        if
            input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch
        then
            self._dragging = false
            Tween.Create(thumbScale, { Scale = 1 }, "Fast")
        end
    end

    self:Connect(self._track.InputBegan, handleDragBegan)
    self:Connect(self._track.InputEnded, handleDragEnded)
    self:Connect(self._thumb.InputBegan, handleDragBegan)
    self:Connect(self._thumb.InputEnded, handleDragEnded)

    self:Connect(Services.UserInputService.InputChanged, function(input)
        if
            self._dragging
            and not self._blocked
            and (
                input.UserInputType == Enum.UserInputType.MouseMovement
                or input.UserInputType == Enum.UserInputType.Touch
            )
        then
            self:_UpdateFromInput(input)
        end
    end)

    local baseBlock = self.Block
    self.Block = function(component, text: string?)
        component._dragging = false
        baseBlock(component, text)
    end

    Create.Configurable(self, self._flag, "Slider", function()
        return self._value
    end, function(configValue)
        if type(configValue) == "number" then
            self:SetValue(configValue)
        end
    end)

    self:BindTooltip({
        Title = name,
        Text = description,
        Tooltip = config.Tooltip,
        Labels = if descLabel then { self._label, descLabel } else { self._label },
    })

    return self
end

function Slider:_UpdateFromInput(input: InputObject)
    local pos = input.Position
    local trackPos = self._track.AbsolutePosition
    local trackSize = self._track.AbsoluteSize

    local relativeX = math.clamp((pos.X - trackPos.X) / trackSize.X, 0, 1)
    local rawValue = self._min + (self._max - self._min) * relativeX

    -- Apply increment
    self._value = normalizeValue(rawValue, self._value, self._min, self._max, self._increment)

    self:_UpdateVisual()
    self._callback(self._value)
end

function Slider:_UpdateVisual()
    local range = math.max(self._max - self._min, 1)
    local fillRatio = math.clamp((self._value - self._min) / range, 0, 1)
    local speed = if self._dragging then "Instant" else "Fast"
    Tween.Create(self._fill, { Size = UDim2.new(fillRatio, 0, 1, 0) }, speed)
    self._valueLabel.Text = tostring(self._value)
end

function Slider:SetValue(value: number)
    self._value = normalizeValue(value, self._value, self._min, self._max, self._increment)
    self:_UpdateVisual()
    self._callback(self._value)
end

function Slider:GetValue(): number
    return self._value
end

function Slider:SetMin(min: number)
    self._min = resolveNumber(min, self._min)
    if self._max < self._min then
        self._max = self._min
    end
    self._value = normalizeValue(self._value, self._value, self._min, self._max, self._increment)
    self:_UpdateVisual()
end

function Slider:SetMax(max: number)
    self._max = resolveNumber(max, self._max)
    if self._max < self._min then
        self._min = self._max
    end
    self._value = normalizeValue(self._value, self._value, self._min, self._max, self._increment)
    self:_UpdateVisual()
end

return Slider
