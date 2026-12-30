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
        StrokeColor = Colors.Border,
        StrokeTransparency = if isPrimary then 0.15 else nil,
        Blockable = true,
    })

    if self._isSectionRow then
        height = hasDescription and 46 or 36
        self._frame.Size = UDim2.new(1, 0, 0, height)
        self._frame.BackgroundColor3 = Colors.Secondary
        normalTransparency, hoverTransparency, pressedTransparency =
            Create.GetRowTransparencies(self)
        self._frame.BackgroundTransparency = normalTransparency
    end

    local descLabel: TextLabel? = nil
    local actionPill: Frame? = nil
    local actionPillStroke: UIStroke? = nil
    if isPrimary and not hasDescription and not self._isSectionRow then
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
            TextTruncate = Enum.TextTruncate.AtEnd,
            BackgroundTransparency = 1,
            TextSize = Fonts.Size.Normal,
            AutomaticSize = Enum.AutomaticSize.X,
            Size = UDim2.new(0, 0, 0, Sizes.Component.LabelHeight or 20),
            LayoutOrder = 2,
            Parent = centerGroup,
        })

        local labelConstraint = Create.Instance("UISizeConstraint", {
            MaxSize = Vector2.new(9999, 9999),
            Parent = self._label,
        })
        local function syncPrimaryLabelMaxSize()
            local frameW = self._frame.AbsoluteSize.X
            if frameW > 0 then
                local logicalW = frameW / math.max(0.1, Create.GetEffectiveScale(self._frame))
                labelConstraint.MaxSize = Vector2.new(math.max(24, logicalW - 52), 9999)
            end
        end
        syncPrimaryLabelMaxSize()
        self:Connect(self._frame:GetPropertyChangedSignal("AbsoluteSize"), syncPrimaryLabelMaxSize)
        local fitPrimaryConn = Create.FitLabelText(self._label, 14, 10)
        if fitPrimaryConn then
            table.insert(self._connections, fitPrimaryConn)
        end
    else
        -- Button label
        self._label = Create.ComponentLabel(
            self._frame,
            name,
            hasDescription,
            Sizes.Button.LabelRightPadding or 50
        )

        -- Description
        descLabel = Create.Description(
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

        local fitBtnLabel = Create.FitLabelText(self._label, 14, 10)
        if fitBtnLabel then
            table.insert(self._connections, fitBtnLabel)
        end
        if descLabel then
            local fitBtnDesc = Create.FitLabelText(descLabel, 11, 9)
            if fitBtnDesc then
                table.insert(self._connections, fitBtnDesc)
            end
        end

        -- Action control on the right (badge pill for Primary rows inside sections, crisp icon otherwise)
        if isPrimary and self._isSectionRow then
            actionPill = Create.Instance("Frame", {
                Name = "ActionBadge",
                BackgroundColor3 = Colors.Secondary,
                BackgroundTransparency = 0.08,
                BorderSizePixel = 0,
                AnchorPoint = Vector2.new(1, 0.5),
                Position = UDim2.new(1, -10, 0.5, 0),
                Size = UDim2.fromOffset(28, 22),
                Parent = self._frame,
            })
            Create.Corner(actionPill, Sizes.Corner.Small or 6)
            actionPillStroke = Create.Stroke(actionPill, Colors.Border, 0.22, 1)

            self._icon = Create.Instance("ImageLabel", {
                Name = "Icon",
                BackgroundTransparency = 1,
                ImageColor3 = Colors.Accent,
                AnchorPoint = Vector2.new(0.5, 0.5),
                Position = UDim2.fromScale(0.5, 0.5),
                Size = UDim2.fromOffset(13, 13),
                Parent = actionPill,
            })
            Create.ApplyIcon(self._icon, icon, ComponentIcons.Button)
            Create.Instance("UIAspectRatioConstraint", {
                Parent = self._icon,
            })
        else
            self._icon = Create.Instance("ImageLabel", {
                Name = "Icon",
                BackgroundTransparency = 1,
                ImageColor3 = Colors.Accent,
                AnchorPoint = Vector2.new(1, 0.5),
                Position = UDim2.new(1, if self._isSectionRow then -12 else -14, 0.5, 0),
                Size = UDim2.new(
                    0,
                    if self._isSectionRow then 15 else (Sizes.Button.IconSize or 20),
                    0,
                    if self._isSectionRow then 15 else (Sizes.Button.IconSize or 20)
                ),
                Parent = self._frame,
            })
            Create.ApplyIcon(self._icon, icon, ComponentIcons.Button)

            Create.Instance("UIAspectRatioConstraint", {
                Parent = self._icon,
            })
        end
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

    local function getNormalBgColor()
        return if isPrimary and not self._isSectionRow
            then (Colors.AccentSurface or Colors.Secondary)
            else Colors.Secondary
    end

    local function getNormalStrokeColor()
        return Colors.Border
    end

    local function getHoverStrokeColor()
        return Colors.Border
    end

    local function getNormalIconColor()
        return Colors.Accent
    end

    self._hovered = false

    self:Connect(self._button.MouseEnter, function()
        self._hovered = true
        if self._blocked then
            return
        end
        Tween.Create(self._frame, { BackgroundTransparency = hoverTransparency }, "Fast")
        if self._stroke then
            Tween.Create(self._stroke, { Color = getHoverStrokeColor() }, "Fast")
        end
        if self._icon then
            Tween.Create(self._icon, { ImageColor3 = Colors.Accent }, "Fast")
        end
    end)

    self:Connect(self._button.MouseLeave, function()
        self._hovered = false
        if self._blocked then
            return
        end
        Tween.Create(self._frame, { BackgroundTransparency = normalTransparency }, "Fast")
        if self._stroke then
            Tween.Create(self._stroke, { Color = getNormalStrokeColor() }, "Fast")
        end
        if self._icon then
            Tween.Create(self._icon, { ImageColor3 = getNormalIconColor() }, "Fast")
        end
    end)

    self:OnThemeChanged(function()
        self._frame.BackgroundColor3 = getNormalBgColor()
        if self._stroke then
            self._stroke.Color = if self._hovered
                then getHoverStrokeColor()
                else getNormalStrokeColor()
        end
        if actionPill then
            actionPill.BackgroundColor3 = Colors.Secondary
        end
        if actionPillStroke then
            actionPillStroke.Color = Colors.Border
        end
        if self._icon then
            self._icon.ImageColor3 = Colors.Accent
        end
        if self._label then
            self._label.TextColor3 = Colors.Text
        end
    end)

    self:BindTooltip(function()
        return {
            Title = self._label.Text,
            Text = description,
            Tooltip = config.Tooltip,
            Labels = if descLabel then { self._label, descLabel } else { self._label },
            Trigger = self._button,
        }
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
