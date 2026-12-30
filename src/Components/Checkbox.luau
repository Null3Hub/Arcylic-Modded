--[[
    AcrylicUI - Checkbox Component

    Compact monochrome animated checkbox control.
]]

local Create = require(script.Parent.Parent.Utils.Create)
local BaseComponent = require(script.Parent.Parent.Core.BaseComponent)
local Tween = require(script.Parent.Parent.Utils.Tween)
local Colors = require(script.Parent.Parent.Constants.Colors)
local Sizes = require(script.Parent.Parent.Constants.Sizes)
local Defaults = require(script.Parent.Parent.Constants.Defaults)
local Icons = require(script.Parent.Parent.Constants.Icons)

local Checkbox = {}
Checkbox.__index = Checkbox
setmetatable(Checkbox, { __index = BaseComponent })

local ComponentDefaults = Defaults.Components or {}
local CommonDefaults = ComponentDefaults.Common or {}
local CheckboxDefaults = ComponentDefaults.Checkbox or {}
local CheckboxSizes = Sizes.Checkbox or {}
local ComponentIcons = Icons.Components or {}

export type CheckboxConfig = {
    Name: string?,
    Description: string?,
    Desc: string?,
    Tooltip: string?,
    Default: boolean?,
    Flag: string?,
    Callback: ((checked: boolean) -> ())?,
}

export type CheckboxObject = {
    SetValue: (self: CheckboxObject, value: boolean, silent: boolean?) -> (),
    GetValue: (self: CheckboxObject) -> boolean,
    Block: (self: CheckboxObject, text: string?) -> (),
    Unblock: (self: CheckboxObject) -> (),
    IsBlocked: (self: CheckboxObject) -> boolean,
    Destroy: (self: CheckboxObject) -> (),
}

function Checkbox.new(parent: Instance, config: CheckboxConfig, window): CheckboxObject
    config = config or {}

    local name = config.Name or CheckboxDefaults.Name or "Checkbox"
    local default = if config.Default == nil
        then (CheckboxDefaults.Checked or false)
        else config.Default == true
    local callback = config.Callback or function() end
    local description = Create.GetDescription(config)
    local hasDescription = description ~= nil
    local height = hasDescription
            and (Sizes.Component.HeightWithDescription or CommonDefaults.HeightWithDescription or 50)
        or Sizes.Button.Height
    local boxSize = CheckboxSizes.Size or 18
    local rightOffset = CheckboxSizes.RightOffset or 28
    local rightPad = CheckboxSizes.LabelRightPadding or 40

    local self = BaseComponent.new(Checkbox, {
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

    self._checked = default
    self._callback = callback

    self._label = Create.ComponentLabel(self._frame, name, hasDescription, rightPad)

    local descLabel = Create.Description(
        self._frame,
        description,
        UDim2.new(0, Sizes.Component.LabelLeft or 10, 0, Sizes.Component.DescriptionTop or 27),
        UDim2.new(1, -rightPad, 0, Sizes.Component.DescriptionHeight or 14)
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

    self._box = Create.Instance("Frame", {
        Name = "CheckboxBox",
        BackgroundColor3 = if self._checked
            then Colors.Toggle.Enabled
            else (Colors.Canvas or Colors.Secondary),
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, -(rightOffset - boxSize), 0.5, 0),
        BorderSizePixel = 0,
        Size = UDim2.fromOffset(boxSize, boxSize),
        Parent = self._frame,
    })
    Create.Corner(self._box, Sizes.Corner.Small or 6)
    self._boxStroke = Create.Stroke(
        self._box,
        if self._checked then Colors.Toggle.Enabled else Colors.Border,
        if self._checked then 0 else 0.15,
        1
    )

    self._boxScale = Create.Instance("UIScale", {
        Scale = 1,
        Parent = self._box,
    })

    self._checkIcon = Create.Instance("ImageLabel", {
        Name = "CheckIcon",
        BackgroundTransparency = 1,
        ImageColor3 = Colors.Toggle.Circle,
        ImageTransparency = if self._checked then 0 else 1,
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromScale(0.5, 0.5),
        Size = UDim2.fromOffset(boxSize - 6, boxSize - 6),
        ScaleType = Enum.ScaleType.Fit,
        Parent = self._box,
    })
    Create.ApplyIcon(
        self._checkIcon,
        nil,
        ComponentIcons.DropdownSelected or "rbxassetid://88132848916505"
    )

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
        self._box.BackgroundColor3 = if self._checked
            then Colors.Toggle.Enabled
            else (Colors.Canvas or Colors.Secondary)
        if self._boxStroke then
            self._boxStroke.Color = if self._checked then Colors.Toggle.Enabled else Colors.Border
        end
        self._checkIcon.ImageColor3 = Colors.Toggle.Circle
    end)

    self:Connect(button.MouseButton1Click, function()
        if self._blocked then
            return
        end

        if self._boxScale then
            self._boxScale.Scale = 0.88
            Tween.Create(
                self._boxScale,
                { Scale = 1 },
                0.24,
                Enum.EasingStyle.Back,
                Enum.EasingDirection.Out
            )
        end
        self:SetValue(not self._checked)
    end)

    local baseBlock = self.Block
    self.Block = function(component, text: string?)
        if component._checked then
            component:SetValue(false)
        end
        baseBlock(component, text)
    end

    Create.Configurable(self, self._flag, "Checkbox", function()
        return self._checked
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

function Checkbox:_UpdateVisual()
    if self._checked then
        Tween.Create(self._box, { BackgroundColor3 = Colors.Toggle.Enabled }, "Fast")
        if self._boxStroke then
            Tween.Create(
                self._boxStroke,
                { Color = Colors.Toggle.Enabled, Transparency = 0 },
                "Fast"
            )
        end
        Tween.Create(
            self._checkIcon,
            { ImageColor3 = Colors.Toggle.Circle, ImageTransparency = 0 },
            "Fast"
        )
    else
        Tween.Create(self._box, { BackgroundColor3 = Colors.Canvas or Colors.Secondary }, "Fast")
        if self._boxStroke then
            Tween.Create(self._boxStroke, { Color = Colors.Border, Transparency = 0.15 }, "Fast")
        end
        Tween.Create(self._checkIcon, { ImageTransparency = 1 }, "Fast")
    end
end

function Checkbox:SetValue(value: boolean, silent: boolean?)
    self._checked = value == true
    self:_UpdateVisual()
    if not silent then
        self._callback(self._checked)
    end
end

function Checkbox:GetValue(): boolean
    return self._checked
end

return Checkbox
