--[[
    AcrylicUI - Toggle Component

    A toggle switch with smooth animations.
]]

local Create = require(script.Parent.Parent.Utils.Create)
local BaseComponent = require(script.Parent.Parent.Core.BaseComponent)
local Tween = require(script.Parent.Parent.Utils.Tween)
local Colors = require(script.Parent.Parent.Constants.Colors)
local Sizes = require(script.Parent.Parent.Constants.Sizes)
local Defaults = require(script.Parent.Parent.Constants.Defaults)

local Toggle = {}
Toggle.__index = Toggle
setmetatable(Toggle, { __index = BaseComponent })
local ComponentDefaults = Defaults.Components or {}
local CommonDefaults = ComponentDefaults.Common or {}
local ToggleDefaults = ComponentDefaults.Toggle or {}

export type ToggleConfig = {
    Name: string?,
    Description: string?,
    Desc: string?,
    Default: boolean?,
    Flag: string?,
    Callback: ((enabled: boolean) -> ())?,
}

export type ToggleObject = {
    SetValue: (self: ToggleObject, value: boolean, silent: boolean?) -> (),
    GetValue: (self: ToggleObject) -> boolean,
    Block: (self: ToggleObject, text: string?) -> (),
    Unblock: (self: ToggleObject) -> (),
    IsBlocked: (self: ToggleObject) -> boolean,
    Destroy: (self: ToggleObject) -> (),
}

--[[
    Creates a new toggle component

    @param parent Instance - Parent container
    @param config ToggleConfig - Toggle configuration
    @return ToggleObject - Toggle control object
]]
function Toggle.new(parent: Instance, config: ToggleConfig, window): ToggleObject
    config = config or {}

    local name = config.Name or ToggleDefaults.Name or "Toggle"
    local default = if config.Default == nil
        then (ToggleDefaults.Enabled or false)
        else config.Default
    local callback = config.Callback or function() end
    local description = Create.GetDescription(config)
    local hasDescription = description ~= nil
    local height = hasDescription
            and (Sizes.Component.HeightWithDescription or CommonDefaults.HeightWithDescription or 50)
        or Sizes.Button.Height
    local knobPadding = Sizes.Toggle.Padding or 4
    local knobEnabledX = Sizes.Toggle.Width - Sizes.Toggle.Circle - knobPadding

    local self = BaseComponent.new(Toggle, {
        Parent = parent,
        Size = UDim2.new(1, 0, 0, height),
        Blockable = true,
        Flag = config.Flag,
        Window = window,
    })

    if self._isSectionRow then
        height = hasDescription and 46 or 36
        self._frame.Size = UDim2.new(1, 0, 0, height)
    end

    self._enabled = default
    self._callback = callback
    self._switchWidth = Sizes.Toggle.Width or 36
    self._switchHeight = Sizes.Toggle.Height or 20
    self._circleSize = Sizes.Toggle.Circle or 14
    self._knobPad = knobPadding

    -- Label
    self._label = Create.ComponentLabel(
        self._frame,
        name,
        hasDescription,
        Sizes.Toggle.LabelRightPadding or 64
    )

    -- Description
    local descLabel = Create.Description(
        self._frame,
        description,
        UDim2.new(0, Sizes.Component.LabelLeft or 10, 0, Sizes.Component.DescriptionTop or 27),
        UDim2.new(
            1,
            -(Sizes.Toggle.LabelRightPadding or 64),
            0,
            Sizes.Component.DescriptionHeight or 14
        )
    )

    local fitLabelConn = Create.FitLabelText(self._label, 14, 10)
    if fitLabelConn then
        table.insert(self._connections, fitLabelConn)
    end
    if descLabel then
        local fitDescConn = Create.FitLabelText(descLabel, 11, 9)
        if fitDescConn then
            table.insert(self._connections, fitDescConn)
        end
    end

    -- Switch background
    self._switchBg = Create.Instance("Frame", {
        Name = "SwitchBackground",
        BackgroundColor3 = self._enabled and Colors.Toggle.Enabled or Colors.Toggle.Disabled,
        Position = UDim2.new(
            1,
            -(Sizes.Toggle.RightOffset or 48),
            0.5,
            -(Sizes.Toggle.VerticalOffset or 10)
        ),
        BorderSizePixel = 0,
        Size = UDim2.new(0, Sizes.Toggle.Width, 0, Sizes.Toggle.Height),
        Parent = self._frame,
    })

    Create.Corner(self._switchBg, Sizes.Corner.Full)

    -- Switch circle
    local disabledCircleColor = Color3.fromRGB(165, 165, 165)
    self._circle = Create.Instance("Frame", {
        Name = "Circle",
        BackgroundColor3 = if self._enabled then Colors.Toggle.Circle else disabledCircleColor,
        AnchorPoint = Vector2.new(0, 0.5),
        Position = if self._enabled
            then UDim2.new(0, knobEnabledX, 0.5, 0)
            else UDim2.new(0, knobPadding, 0.5, 0),
        BorderSizePixel = 0,
        Size = UDim2.new(0, Sizes.Toggle.Circle, 0, Sizes.Toggle.Circle),
        Parent = self._switchBg,
    })

    Create.Corner(self._circle, Sizes.Corner.Full)
    Create.Shadow(self._circle, {
        Transparency = 0.58,
        BlurRadius = 4,
        Offset = UDim2.fromOffset(0, 1),
        ShowBehindParent = false,
    })

    local function syncCompactLayout()
        if not self._frame or not self._frame.Parent then
            return
        end
        local absW = self._frame.AbsoluteSize.X
        if absW <= 0 then
            return
        end
        local logicalW = absW / math.max(0.1, Create.GetEffectiveScale(self._frame))
        local isCompact = logicalW < 215
        local w = if isCompact
            then (Sizes.Toggle.CompactWidth or 32)
            else (Sizes.Toggle.Width or 36)
        local h = if isCompact
            then (Sizes.Toggle.CompactHeight or 18)
            else (Sizes.Toggle.Height or 20)
        local c = if isCompact
            then (Sizes.Toggle.CompactCircle or 12)
            else (Sizes.Toggle.Circle or 14)
        local rightOff = if isCompact
            then (Sizes.Toggle.CompactRightOffset or 40)
            else (Sizes.Toggle.RightOffset or 46)
        local rightPad = if isCompact
            then (Sizes.Toggle.CompactLabelRightPadding or 50)
            else (Sizes.Toggle.LabelRightPadding or 64)

        self._switchWidth = w
        self._switchHeight = h
        self._circleSize = c
        self._switchBg.Size = UDim2.fromOffset(w, h)
        self._switchBg.Position = UDim2.new(1, -rightOff, 0.5, -math.floor(h * 0.5))
        self._circle.Size = UDim2.fromOffset(c, c)
        self._circle.Position = if self._enabled
            then UDim2.new(0, w - c - self._knobPad, 0.5, 0)
            else UDim2.new(0, self._knobPad, 0.5, 0)
        self._label.Size = UDim2.new(1, -rightPad, 0, Sizes.Component.LabelHeight or 20)
        if descLabel then
            descLabel.Size = UDim2.new(1, -rightPad, 0, Sizes.Component.DescriptionHeight or 14)
        end
    end
    self:Connect(self._frame:GetPropertyChangedSignal("AbsoluteSize"), syncCompactLayout)
    task.defer(syncCompactLayout)

    -- Click area
    local button = Create.Instance("TextButton", {
        Name = "ClickArea",
        Text = CommonDefaults.EmptyText or "",
        BackgroundTransparency = 1,
        Size = UDim2.new(1, 0, 1, 0),
        Parent = self._frame,
    })

    local normalBg, hoverBg = Create.GetRowTransparencies(self)
    self._hovered = false

    self:Connect(button.MouseEnter, function()
        self._hovered = true
        if not self._blocked then
            Tween.Create(self._frame, { BackgroundTransparency = hoverBg }, "Fast")
            if self._stroke then
                Tween.Create(self._stroke, { Color = Colors.AccentBorder or Colors.Border }, "Fast")
            end
        end
    end)

    self:Connect(button.MouseLeave, function()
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
        self._switchBg.BackgroundColor3 = if self._enabled
            then Colors.Toggle.Enabled
            else Colors.Toggle.Disabled
        self._circle.BackgroundColor3 = if self._enabled
            then Colors.Toggle.Circle
            else disabledCircleColor
    end)

    self:Connect(button.MouseButton1Click, function()
        if self._blocked then
            return
        end

        self:SetValue(not self._enabled)
    end)

    local baseBlock = self.Block
    self.Block = function(component, text: string?)
        if component._enabled then
            component:SetValue(false)
        end

        baseBlock(component, text)
    end

    Create.Configurable(self, self._flag, "Toggle", function()
        return self._enabled
    end, function(value)
        if type(value) == "boolean" then
            self:SetValue(value, true)
        end
    end)

    self:BindTooltip({
        Title = name,
        Text = description,
        Tooltip = config.Tooltip,
        Labels = if descLabel then { self._label, descLabel } else { self._label },
        Trigger = button,
    })

    return self
end

function Toggle:_UpdateVisual()
    local swW = self._switchWidth or Sizes.Toggle.Width
    local cirSize = self._circleSize or Sizes.Toggle.Circle
    local pad = self._knobPad or Sizes.Toggle.Padding or 3

    if self._enabled then
        Tween.Create(self._switchBg, { BackgroundColor3 = Colors.Toggle.Enabled }, "Normal")
        Tween.Create(self._circle, {
            BackgroundColor3 = Colors.Toggle.Circle,
            Position = UDim2.new(0, swW - cirSize - pad, 0.5, 0),
        }, "Normal")
    else
        Tween.Create(self._switchBg, { BackgroundColor3 = Colors.Toggle.Disabled }, "Normal")
        Tween.Create(self._circle, {
            BackgroundColor3 = Color3.fromRGB(165, 165, 165),
            Position = UDim2.new(0, pad, 0.5, 0),
        }, "Normal")
    end
end

function Toggle:SetValue(value: boolean, silent: boolean?)
    self._enabled = value
    self:_UpdateVisual()
    if not silent then
        self._callback(self._enabled)
    end
end

function Toggle:GetValue(): boolean
    return self._enabled
end

return Toggle
