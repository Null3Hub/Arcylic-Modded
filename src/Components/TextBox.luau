local Create = require(script.Parent.Parent.Utils.Create)
local BaseComponent = require(script.Parent.Parent.Core.BaseComponent)
local Tween = require(script.Parent.Parent.Utils.Tween)
local Colors = require(script.Parent.Parent.Constants.Colors)
local Sizes = require(script.Parent.Parent.Constants.Sizes)
local Fonts = require(script.Parent.Parent.Constants.Fonts)
local Defaults = require(script.Parent.Parent.Constants.Defaults)

local TextBox = {}
TextBox.__index = TextBox
setmetatable(TextBox, { __index = BaseComponent })
local ComponentDefaults = Defaults.Components or {}
local CommonDefaults = ComponentDefaults.Common or {}
local TextBoxDefaults = ComponentDefaults.TextBox or {}
local TextBoxSizes = Sizes.TextBox or {}

export type TextBoxConfig = {
    Name: string?,
    Description: string?,
    Desc: string?,
    Inline: boolean?,
    FullWidth: boolean?,
    Default: string?,
    Placeholder: string?,
    ClearOnFocus: boolean?,
    NumbersOnly: boolean?,
    Flag: string?,
    Callback: ((text: string, enterPressed: boolean) -> ())?,
}

function TextBox.new(parent: Instance, config: TextBoxConfig?, window)
    config = config or {}

    local name = if config.Name ~= nil then config.Name else (TextBoxDefaults.Name or "TextBox")
    local placeholder = config.Placeholder or TextBoxDefaults.Placeholder or "Enter text..."
    local description = Create.GetDescription(config)
    local hasDescription = description ~= nil
    local height = hasDescription
            and (TextBoxSizes.HeightWithDescription or CommonDefaults.HeightWithDescription or 50)
        or Sizes.TextBox.Height

    local self = BaseComponent.new(TextBox, {
        Parent = parent,
        Size = UDim2.new(1, 0, 0, height),
        Blockable = true,
        Flag = config.Flag,
        Window = window,
    })

    local inline = (
        config.FullWidth == true
        or name == ""
        or (config.Inline == true and not self._isSectionRow)
    ) and not hasDescription
    if self._isSectionRow then
        height = hasDescription and 46 or 36
        self._frame.Size = UDim2.new(1, 0, 0, height)
    end

    self._callback = config.Callback or function() end
    self._text = tostring(config.Default or TextBoxDefaults.DefaultText or "")
    self._numbersOnly = if config.NumbersOnly == nil
        then (TextBoxDefaults.NumbersOnly or false)
        else config.NumbersOnly

    self._label = Create.ComponentLabel(
        self._frame,
        name,
        hasDescription,
        TextBoxSizes.LabelRightPadding or 190
    )
    if inline then
        self._label.Visible = false
    end

    local descLabel = Create.Description(
        self._frame,
        description,
        UDim2.new(0, Sizes.Component.LabelLeft or 10, 0, Sizes.Component.DescriptionTop or 27),
        UDim2.new(
            1,
            -(TextBoxSizes.LabelRightPadding or 190),
            0,
            Sizes.Component.DescriptionHeight or 14
        )
    )

    local fitTbLabel = Create.FitLabelText(self._label, 14, 10)
    if fitTbLabel then
        table.insert(self._connections, fitTbLabel)
    end
    if descLabel then
        local fitTbDesc = Create.FitLabelText(descLabel, 11, 9)
        if fitTbDesc then
            table.insert(self._connections, fitTbDesc)
        end
    end

    self._icon = Create.Instance("ImageLabel", {
        Name = "Icon",
        BackgroundTransparency = 1,
        ImageColor3 = Colors.TextDark,
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, -(TextBoxSizes.IconRightOffset or 165), 0.5, 0),
        Size = UDim2.new(0, TextBoxSizes.IconSize or 18, 0, TextBoxSizes.IconSize or 18),
        Visible = false,
        Parent = self._frame,
    })

    self._container = Create.Instance("Frame", {
        Name = "TextBoxContainer",
        BackgroundColor3 = Colors.SurfaceElevated or Colors.Secondary,
        BackgroundTransparency = if inline then 1 else (CommonDefaults.ControlTransparency or 0.04),
        AnchorPoint = if inline then Vector2.zero else Vector2.new(1, 0.5),
        Position = if inline
            then UDim2.fromOffset(0, 0)
            else UDim2.new(1, -(TextBoxSizes.InputRightOffset or 10), 0.5, 0),
        BorderSizePixel = 0,
        Size = if inline
            then UDim2.fromScale(1, 1)
            else UDim2.new(0, Sizes.TextBox.InputWidth, 0, TextBoxSizes.InputHeight or 26),
        Parent = self._frame,
    })

    if inline then
        self._stroke = self._frame:FindFirstChildOfClass("UIStroke")
    else
        Create.Corner(self._container, Sizes.Corner.Medium)
        self._stroke = Create.Stroke(self._container)
    end

    self._input = Create.Instance("TextBox", {
        Name = "Input",
        FontFace = Fonts.Regular,
        TextColor3 = Colors.Text,
        PlaceholderText = placeholder,
        PlaceholderColor3 = Colors.TextDark,
        Text = self._text,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
        BackgroundTransparency = 1,
        TextSize = if inline then Fonts.Size.Normal else Fonts.Size.Small,
        Size = if inline
            then UDim2.new(1, -24, 1, 0)
            else UDim2.new(1, -(TextBoxSizes.InputTextRightPadding or 16), 1, 0),
        Position = if inline
            then UDim2.new(0, 12, 0, 0)
            else UDim2.new(0, TextBoxSizes.InputTextPadding or 8, 0, 0),
        ClearTextOnFocus = if config.ClearOnFocus == nil
            then (TextBoxDefaults.ClearOnFocus or false)
            else config.ClearOnFocus,
        Parent = self._container,
    })

    if not inline then
        local function syncResponsiveTextBox()
            if not self._frame or not self._frame.Parent or not self._container then
                return
            end
            local absW = self._frame.AbsoluteSize.X
            if absW <= 0 then
                return
            end
            local logicalW = absW / math.max(0.1, Create.GetEffectiveScale(self._frame))
            local inputW =
                math.clamp(math.floor(logicalW * 0.44), 86, Sizes.TextBox.InputWidth or 145)
            local inputH = if self._isSectionRow then 24 else (TextBoxSizes.InputHeight or 26)
            self._container.Size = UDim2.fromOffset(inputW, inputH)
            self._container.Position = UDim2.new(1, -(TextBoxSizes.InputRightOffset or 10), 0.5, 0)
            if self._icon then
                self._icon.Visible = false
            end
            local padRight = inputW + 20
            self._label.Size = UDim2.new(1, -padRight, 0, Sizes.Component.LabelHeight or 20)
            if descLabel then
                descLabel.Size = UDim2.new(1, -padRight, 0, Sizes.Component.DescriptionHeight or 14)
            end
        end
        self:Connect(self._frame:GetPropertyChangedSignal("AbsoluteSize"), syncResponsiveTextBox)
        task.defer(syncResponsiveTextBox)
    end

    local normalBg, hoverBg = Create.GetRowTransparencies(self)
    self._hovered = false

    self:Connect(self._frame.MouseEnter, function()
        self._hovered = true
        if not self._blocked and not self._input:IsFocused() then
            Tween.Create(self._frame, { BackgroundTransparency = hoverBg }, "Fast")
            if self._stroke then
                Tween.Create(self._stroke, { Color = Colors.AccentBorder or Colors.Border }, "Fast")
            end
        end
    end)

    self:Connect(self._frame.MouseLeave, function()
        self._hovered = false
        if not self._blocked and not self._input:IsFocused() then
            Tween.Create(self._frame, { BackgroundTransparency = normalBg }, "Fast")
            if self._stroke then
                Tween.Create(self._stroke, { Color = Colors.Border }, "Fast")
            end
        end
    end)

    self:OnThemeChanged(function()
        self._frame.BackgroundColor3 = Colors.Secondary
        if self._container and not inline then
            self._container.BackgroundColor3 = Colors.SurfaceElevated or Colors.Secondary
        end
        if self._stroke then
            self._stroke.Color = if self._input:IsFocused()
                then Colors.Accent
                elseif self._hovered then (Colors.AccentBorder or Colors.Border)
                else Colors.Border
        end
        self._input.TextColor3 = Colors.Text
        self._input.PlaceholderColor3 = Colors.TextDark
        if self._icon then
            self._icon.ImageColor3 = if self._input:IsFocused()
                then Colors.Text
                else Colors.TextDark
        end
    end)

    self:Connect(self._input.Focused, function()
        if self._blocked then
            self._input:ReleaseFocus()
            return
        end

        if not inline then
            Tween.Create(self._container, { BackgroundTransparency = 0 }, "Fast")
        end
        if self._stroke then
            Tween.Create(self._stroke, { Color = Colors.Accent }, "Fast")
        end
        Tween.Create(self._icon, { ImageColor3 = Colors.Text }, "Fast")
    end)

    self:Connect(self._input.FocusLost, function(enterPressed)
        if not inline then
            Tween.Create(
                self._container,
                { BackgroundTransparency = CommonDefaults.ControlTransparency or 0.04 },
                "Fast"
            )
        end
        if self._stroke then
            Tween.Create(self._stroke, { Color = Colors.Border }, "Fast")
        end
        Tween.Create(self._icon, { ImageColor3 = Colors.TextDark }, "Fast")

        if self._numbersOnly then
            local numberValue = tonumber(self._input.Text)
            if numberValue then
                self._text = tostring(numberValue)
            end
            self._input.Text = self._text
        else
            self._text = self._input.Text
        end

        self._callback(self._text, enterPressed)
    end)

    if self._numbersOnly then
        self:Connect(self._input:GetPropertyChangedSignal("Text"), function()
            local filtered = self._input.Text:gsub("[^%d%.%-]", "")
            if self._input.Text ~= filtered then
                self._input.Text = filtered
            end
        end)
    end

    local baseBlock = self.Block
    self.Block = function(component, text: string?)
        component._input:ReleaseFocus()
        baseBlock(component, text)
    end

    Create.Configurable(self, self._flag, "TextBox", function()
        return self._text
    end, function(value)
        if type(value) == "string" then
            self:SetText(value)
        end
    end)

    self:BindTooltip(function()
        return {
            Title = if inline then (if self._text ~= "" then self._text else placeholder) else name,
            Text = if inline then nil else description,
            Tooltip = config.Tooltip,
            Labels = if inline
                then { self._input }
                elseif descLabel then { self._label, descLabel }
                else { self._label },
        }
    end)

    return self
end

function TextBox:SetText(text: any)
    self._text = tostring(text or "")
    self._input.Text = self._text
end

function TextBox:GetText(): string
    return self._text
end

function TextBox:SetPlaceholder(placeholder: string)
    self._input.PlaceholderText = placeholder
end

function TextBox:Focus()
    if self._blocked then
        return
    end

    self._input:CaptureFocus()
end

return TextBox
