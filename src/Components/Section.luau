local Create = require(script.Parent.Parent.Utils.Create)
local Tween = require(script.Parent.Parent.Utils.Tween)
local Colors = require(script.Parent.Parent.Constants.Colors)
local Fonts = require(script.Parent.Parent.Constants.Fonts)
local Sizes = require(script.Parent.Parent.Constants.Sizes)
local Defaults = require(script.Parent.Parent.Constants.Defaults)
local Icons = require(script.Parent.Parent.Constants.Icons)
local BaseComponent = require(script.Parent.Parent.Core.BaseComponent)

local Section = {}
Section.__index = Section
setmetatable(Section, { __index = BaseComponent })
local ComponentIcons = Icons.Components or {}
local CommonDefaults = Defaults.Components and Defaults.Components.Common or {}

function Section.new(window, name: string)
    local self = BaseComponent.new(Section, {
        Parent = window:GetSectionsContainer(),
        Size = UDim2.new(1, -(Sizes.Section.FrameRightPadding or 10), 0, 0),
        BackgroundTransparency = 1,
        Corner = false,
        Stroke = false,
        Blockable = false,
        Window = window,
        Properties = {
            AutomaticSize = Enum.AutomaticSize.Y,
        },
    })
    self._window = window
    self._name = name
    self._tabs = {}

    Create.ListLayout(self._frame, Sizes.Section.LayoutPadding or 2)

    -- Header container (minimal divider label in compact icon rail)
    local hasTitle = type(name) == "string" and name ~= ""
    local header = Create.Instance("Frame", {
        Name = "Header",
        BackgroundTransparency = 1,
        Size = UDim2.new(1, 0, 0, hasTitle and (Sizes.Section.HeaderHeight or 18) or 0),
        Visible = hasTitle,
        LayoutOrder = 0,
        Parent = self._frame,
    })

    -- Click area
    local headerBtn = Create.Instance("TextButton", {
        Name = "HeaderButton",
        FontFace = Fonts.Regular,
        TextColor3 = Colors.TextDark,
        Text = CommonDefaults.EmptyText or "",
        BackgroundTransparency = 1,
        Size = UDim2.new(1, 0, 1, 0),
        Parent = header,
    })

    -- Label
    local label = Create.Instance("TextLabel", {
        Name = "Label",
        FontFace = Fonts.Medium,
        TextColor3 = Colors.TextFade,
        Text = string.upper(tostring(name or "")),
        TextXAlignment = Enum.TextXAlignment.Center,
        TextTruncate = Enum.TextTruncate.AtEnd,
        BackgroundTransparency = 1,
        Position = UDim2.new(0, 4, 0, 0),
        TextSize = 9,
        Size = UDim2.new(1, -8, 1, 0),
        Parent = header,
    })

    -- Hidden arrow preserved for layout compatibility
    local arrow = Create.Instance("ImageButton", {
        Name = "Arrow",
        ImageColor3 = Colors.TextDark,
        BackgroundTransparency = 1,
        Visible = false,
        Position = UDim2.new(
            1,
            -(Sizes.Section.ArrowRightOffset or 14),
            0.5,
            -(Sizes.Section.ArrowVerticalOffset or 6)
        ),
        Size = UDim2.new(0, Sizes.Section.ArrowSize or 12, 0, Sizes.Section.ArrowSize or 12),
        Rotation = 0,
        Parent = header,
    })
    Create.ApplyIcon(arrow, nil, ComponentIcons.Arrow)

    -- Tabs container
    self._tabsContainer = Create.Instance("Frame", {
        Name = "Tabs",
        BackgroundTransparency = 1,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        ClipsDescendants = true,
        LayoutOrder = 1,
        Parent = self._frame,
    })

    local tabsLayout = Create.ListLayout(self._tabsContainer, Sizes.Section.LayoutPadding or 6)
    tabsLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
    Create.Padding(self._tabsContainer, 2, 4, 0, 0)

    local expanded = true
    local function toggle()
        expanded = not expanded
        Tween.Create(arrow, { Rotation = expanded and 0 or 180 }, "Normal")
        self._tabsContainer.Visible = expanded
    end

    self:Connect(headerBtn.MouseButton1Click, toggle)
    self:Connect(arrow.MouseButton1Click, toggle)

    self._label = label
    self._arrow = arrow

    return self
end

function Section:CreateTab(name: string, icon: (string | number)?)
    local Tab = require(script.Parent.Tab)
    local tab = Tab.new(self._window, self, name, icon)
    table.insert(self._tabs, tab)
    return tab
end

function Section:Destroy()
    for _, tab in ipairs(self._tabs) do
        if tab.Destroy then
            tab:Destroy()
        end
    end
    table.clear(self._tabs)

    BaseComponent.Destroy(self)
end

return Section
