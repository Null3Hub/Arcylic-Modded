local Create = require(script.Parent.Parent.Utils.Create)
local Sizes = require(script.Parent.Parent.Constants.Sizes)
local BaseComponent = require(script.Parent.Parent.Core.BaseComponent)

local Section = {}
Section.__index = Section
setmetatable(Section, { __index = BaseComponent })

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

    -- Tabs container (sidebar section header separator removed for clean icon rail)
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
    Create.Padding(self._tabsContainer, 2, 2, 0, 0)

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
