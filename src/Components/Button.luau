--[[
    AcrylicUI - Button Component

    A clickable button with hover effects and icon support.
]]

local Create = require(script.Parent.Parent.Utils.Create)
local BaseComponent = require(script.Parent.Parent.Core.BaseComponent)
local Tween = require(script.Parent.Parent.Utils.Tween)
local Colors = require(script.Parent.Parent.Constants.Colors)
local Sizes = require(script.Parent.Parent.Constants.Sizes)
local Fonts = require(script.Parent.Parent.Constants.Fonts)
local Defaults = require(script.Parent.Parent.Constants.Defaults)
local Icons = require(script.Parent.Parent.Constants.Icons)

local Button = {}
Button.__index = Button
setmetatable(Button, { __index = BaseComponent })
local ComponentDefaults = Defaults.Components or {}
local CommonDefaults = ComponentDefaults.Common or {}
local ButtonDefaults = ComponentDefaults.Button or {}
local ComponentIcons = Icons.Components or {}

export type IconValue = string | number

export type ButtonConfig = {
    Name: string?,
    Description: string?,
    Desc: string?,
    Icon: IconValue?,
    Variant: string?,
    Primary: boolean?,
    Callback: (() -> ())?,
}

export type ButtonObject = {
    SetText: (self: ButtonObject, text: string) -> (),
    SetIcon: (self: ButtonObject, icon: IconValue?) -> (),
    SetCallback: (self: ButtonObject, callback: () -> ()) -> (),
    Block: (self: ButtonObject, text: string?) -> (),
    Unblock: (self: ButtonObject) -> (),
    IsBlocked: (self: ButtonObject) -> boolean,
    Destroy: (self: ButtonObject) -> (),
}

--[[
    Creates a new button component

    @param parent Instance - Parent container
    @param config ButtonConfig - Button configuration
    @return ButtonObject - Button control object

    @example
    local button = Button.new(container, {
        Name = "Execute",
        Icon = "rbxassetid://10734898355",
        Callback = function()
            print("Button clicked!")
        end
    })
]]
function Button.new(parent: Instance, config: ButtonConfig): ButtonObject
    local self
    config = config or {}

    local name = config.Name or ButtonDefaults.Name or "Button"
    local icon = config.Icon or ComponentIcons.Button or "rbxassetid://10734898355"
    local callback = config.Callback or function() end
    local isPrimary = config.Variant == "Primary" or config.Primary == true
    local description = Create.GetDescription(config)
    local hasDescription = description ~= nil
    local height = hasDescription
            and (Sizes.Component.HeightWithDescription or CommonDefaults.HeightWithDescription or 50)
        or Sizes.Button.Height

    local normalTransparency = if isPrimary
        then 0.1
        else (CommonDefaults.SurfaceTransparency or 0.08)
    local hoverTransparency = if isPrimary then 0 else (CommonDefaults.HoverTransparency or 0.02)
    local pressedTransparency = if isPrimary then 0 else (CommonDefaults.PressedTransparency or 0)

    self = BaseComponent.new(Button, {
        Parent = parent,
        Size = UDim2.new(1, 0, 0, height),
        BackgroundColor3 = if isPrimary then (Colors.AccentSurface or Colors.Secondary) else nil,
        BackgroundTransparency = normalTransparency,
        StrokeColor = if isPrimary then (Colors.AccentBorder or Colors.Accent) else nil,
        StrokeTransparency = if isPrimary then 0.15 else nil,
        Blockable = true,
    })

    if isPrimary and not hasDescription then
        local centerGroup = Create.Instance("Frame", {
            Name = "CenteredContent",
            BackgroundTransparency = 1,
            AutomaticSize = Enum.AutomaticSize.X,
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromScale(0.5, 0.5),
            Size = UDim2.new(0, 0, 0, 20),
            Parent = self._frame,
        })
        local groupLayout = Create.ListLayout(
            centerGroup,
            8,
            Enum.SortOrder.LayoutOrder,
            Enum.FillDirection.Horizontal
        )
        groupLayout.VerticalAlignment = Enum.VerticalAlignment.Center

        self._icon = Create.Instance("ImageLabel", {
            Name = "Icon",
            BackgroundTransparency = 1,
            ImageColor3 = Colors.Accent,
            Size = UDim2.new(0, Sizes.Button.IconSize or 16, 0, Sizes.Button.IconSize or 16),
            LayoutOrder = 1,
            Parent = centerGroup,
        })
        Create.ApplyIcon(self._icon, icon, ComponentIcons.Button)

        Create.Instance("UIAspectRatioConstraint", {
            Parent = self._icon,
        })

        self._label = Create.Instance("TextLabel", {
            Name = "Label",
            FontFace = Fonts.Bold,
            TextColor3 = Colors.Text,
            Text = name,
            TextXAlignment = Enum.TextXAlignment.Left,
            BackgroundTransparency = 1,
            TextSize = Fonts.Size.Normal,
            AutomaticSize = Enum.AutomaticSize.X,
            Size = UDim2.new(0, 0, 0, Sizes.Component.LabelHeight or 20),
            LayoutOrder = 2,
            Parent = centerGroup,
        })
    else
        -- Button label
        self._label = Create.ComponentLabel(
            self._frame,
            name,
            hasDescription,
            Sizes.Button.LabelRightPadding or 50
        )

        -- Description
        Create.Description(
            self._frame,
            description,
            UDim2.new(0, Sizes.Component.LabelLeft or 10, 0, Sizes.Component.DescriptionTop or 27),
            UDim2.new(
                1,
                -(Sizes.Button.LabelRightPadding or 50),
                0,
                Sizes.Component.DescriptionHeight or 14
            )
        )

        -- Icon
        self._icon = Create.Instance("ImageLabel", {
            Name = "Icon",
            BackgroundTransparency = 1,
            ImageColor3 = if isPrimary then Colors.Accent else Colors.TextDark,
            Position = UDim2.new(
                1,
                -(Sizes.Button.IconRightOffset or 30),
                0.5,
                -((Sizes.Button.IconSize or 20) / 2)
            ),
            Size = UDim2.new(0, Sizes.Button.IconSize or 20, 0, Sizes.Button.IconSize or 20),
            Parent = self._frame,
        })
        Create.ApplyIcon(self._icon, icon, ComponentIcons.Button)

        Create.Instance("UIAspectRatioConstraint", {
            Parent = self._icon,
        })
    end

    -- Click button
    self._button = Create.Instance("TextButton", {
        Name = "ClickArea",
        Text = CommonDefaults.EmptyText or "",
        BackgroundTransparency = 1,
        Size = UDim2.new(1, 0, 1, 0),
        ZIndex = 2,
        Parent = self._frame,
    })

    self._callback = callback

    local clickScale = Create.Instance("UIScale", {
        Scale = 1,
        Parent = self._frame,
    })

    -- Event handlers
    self:Connect(self._button.MouseButton1Click, function()
        if self._blocked then
            return
        end

        Tween.Create(clickScale, { Scale = 0.985 }, "Instant")
        Tween.Create(self._frame, { BackgroundTransparency = pressedTransparency }, "Instant")
        task.wait(CommonDefaults.ClickFlashDelay or 0.1)
        Tween.Create(clickScale, { Scale = 1 }, "Fast")
        Tween.Create(self._frame, { BackgroundTransparency = normalTransparency }, "Fast")

        self._callback()
    end)

    local normalStrokeColor = if isPrimary
        then (Colors.AccentBorder or Colors.Accent)
        else Colors.Border
    local hoverStrokeColor = Colors.AccentBorder or Colors.TextDark
    local normalIconColor = if isPrimary then Colors.Accent else Colors.TextDark

    self:Connect(self._button.MouseEnter, function()
        if self._blocked then
            return
        end
        Tween.Create(self._frame, { BackgroundTransparency = hoverTransparency }, "Fast")
        if self._stroke then
            Tween.Create(self._stroke, { Color = hoverStrokeColor }, "Fast")
        end
        if self._icon then
            Tween.Create(self._icon, { ImageColor3 = Colors.Text }, "Fast")
        end
    end)

    self:Connect(self._button.MouseLeave, function()
        if self._blocked then
            return
        end
        Tween.Create(self._frame, { BackgroundTransparency = normalTransparency }, "Fast")
        if self._stroke then
            Tween.Create(self._stroke, { Color = normalStrokeColor }, "Fast")
        end
        if self._icon then
            Tween.Create(self._icon, { ImageColor3 = normalIconColor }, "Fast")
        end
    end)

    return self
end

function Button:SetText(text: string)
    self._label.Text = text
end

function Button:SetIcon(icon: IconValue?)
    Create.ApplyIcon(self._icon, icon, ComponentIcons.Button)
end

function Button:SetCallback(callback: () -> ())
    self._callback = callback
end

return Button
