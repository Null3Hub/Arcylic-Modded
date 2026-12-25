local Create = require(script.Parent.Parent.Utils.Create)
local Tween = require(script.Parent.Parent.Utils.Tween)
local Colors = require(script.Parent.Parent.Constants.Colors)
local Sizes = require(script.Parent.Parent.Constants.Sizes)
local Fonts = require(script.Parent.Parent.Constants.Fonts)
local Defaults = require(script.Parent.Parent.Constants.Defaults)
local Icons = require(script.Parent.Parent.Constants.Icons)
local BaseComponent = require(script.Parent.Parent.Core.BaseComponent)

local Button = require(script.Parent.Button)
local Toggle = require(script.Parent.Toggle)
local Slider = require(script.Parent.Slider)
local Dropdown = require(script.Parent.Dropdown)
local TextBox = require(script.Parent.TextBox)
local Image = require(script.Parent.Image)
local Bento = require(script.Parent.Bento)

local Tab = {}
Tab.__index = Tab
setmetatable(Tab, { __index = BaseComponent })
local ComponentDefaults = Defaults.Components or {}
local CommonDefaults = ComponentDefaults.Common or {}
local ConfigUIDefaults = ComponentDefaults.ConfigUI or {}
local ComponentIcons = Icons.Components or {}
local function closePopupsInElements(elements)
    for _, element in ipairs(elements) do
        if element then
            if type(element.Close) == "function" then
                element:Close()
            end
            if type(element._elements) == "table" then
                closePopupsInElements(element._elements)
            end
        end
    end
end

function Tab.new(window, section, name: string, icon: (string | number)?)
    local self = BaseComponent.new(Tab, {
        Parent = section._tabsContainer,
        Size = UDim2.new(0, Sizes.Tab.Width or 58, 0, Sizes.Tab.Height or 54),
        BackgroundColor3 = Colors.Secondary,
        BackgroundTransparency = 1,
        CornerRadius = Sizes.Corner.Large or 10,
        StrokeColor = Colors.Border,
        StrokeTransparency = 1,
        Blockable = false,
    })

    self._window = window
    self._section = section
    self._name = name
    self._elements = {}
    self._subTabs = {}
    self._currentSubTab = nil
    self._subTabBar = nil

    self._button = self._frame
    self._stroke.LineJoinMode = Enum.LineJoinMode.Round

    self._icon = Create.Instance("ImageLabel", {
        Name = "Icon",
        BackgroundTransparency = 1,
        ImageColor3 = Colors.TextDark,
        AnchorPoint = Vector2.new(0.5, 0),
        Position = UDim2.new(0.5, 0, 0, 9),
        Size = UDim2.new(0, Sizes.Tab.IconSize or 20, 0, Sizes.Tab.IconSize or 20),
        Parent = self._button,
    })

    if icon == "grid" then
        self._icon.Visible = false
        self._gridCells = {}
        local gridFrame = Create.Instance("Frame", {
            Name = "GridIcon",
            BackgroundTransparency = 1,
            AnchorPoint = Vector2.new(0.5, 0),
            Position = UDim2.new(0.5, 0, 0, 9),
            Size = UDim2.new(0, 18, 0, 18),
            Parent = self._button,
        })
        for rowIdx = 0, 1 do
            for colIdx = 0, 1 do
                local cell = Create.Instance("Frame", {
                    BackgroundColor3 = Colors.TextDark,
                    BorderSizePixel = 0,
                    Position = UDim2.new(0, colIdx * 10, 0, rowIdx * 10),
                    Size = UDim2.new(0, 8, 0, 8),
                    Parent = gridFrame,
                })
                Create.Corner(cell, 2)
                table.insert(self._gridCells, cell)
            end
        end
    else
        Create.ApplyIcon(self._icon, icon, ComponentIcons.Tab)
    end

    self._text = Create.Instance("TextLabel", {
        Name = "TabText",
        FontFace = Fonts.Medium,
        TextColor3 = Colors.TextDark,
        Text = name,
        TextXAlignment = Enum.TextXAlignment.Center,
        TextTruncate = Enum.TextTruncate.AtEnd,
        BackgroundTransparency = 1,
        Position = UDim2.new(0, 0, 0, 32),
        Size = UDim2.new(1, 0, 0, 14),
        TextSize = 9,
        Parent = self._button,
    })

    local click = Create.Instance("TextButton", {
        Name = "Click",
        Text = CommonDefaults.EmptyText or "",
        BackgroundTransparency = 1,
        Size = UDim2.new(1, 0, 1, 0),
        Parent = self._button,
    })

    -- Content frame
    self._content = Create.Instance("Frame", {
        Name = name .. "_Content",
        BackgroundTransparency = 1,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        Visible = false,
        Parent = window:GetContentContainer(),
    })

    Create.ListLayout(self._content, Sizes.Tab.ContentPadding or 8)

    self:Connect(click.MouseButton1Click, function()
        window:SelectTab(self)
    end)

    self:Connect(click.MouseEnter, function()
        if window._currentTab ~= self then
            Tween.Create(
                self._button,
                { BackgroundTransparency = CommonDefaults.HoverFaintTransparency or 0.7 },
                "Fast"
            )
        end
    end)

    self:Connect(click.MouseLeave, function()
        if window._currentTab ~= self then
            Tween.Create(
                self._button,
                { BackgroundTransparency = CommonDefaults.Transparent or 1 },
                "Fast"
            )
        end
    end)

    if not window._currentTab then
        window:SelectTab(self)
    end

    return self
end

function Tab:_AddElement(element)
    table.insert(self._elements, element)
    return element
end

function Tab:Select()
    self._content.Visible = true
    Tween.Create(self._button, { BackgroundTransparency = 0.88 }, "Fast")
    Tween.Create(self._text, { TextColor3 = Colors.Text }, "Fast")
    Tween.Create(self._icon, { ImageColor3 = Colors.Accent }, "Fast")
    if self._gridCells then
        for _, cell in ipairs(self._gridCells) do
            Tween.Create(cell, { BackgroundColor3 = Colors.Accent }, "Fast")
        end
    end
    self._stroke.Transparency = 1
end

function Tab:Deselect()
    self._content.Visible = false
    Tween.Create(self._button, { BackgroundTransparency = CommonDefaults.Transparent or 1 }, "Fast")
    Tween.Create(self._text, { TextColor3 = Colors.TextDark }, "Fast")
    Tween.Create(self._icon, { ImageColor3 = Colors.TextDark }, "Fast")
    if self._gridCells then
        for _, cell in ipairs(self._gridCells) do
            Tween.Create(cell, { BackgroundColor3 = Colors.TextDark }, "Fast")
        end
    end
    self._stroke.Transparency = 1
    closePopupsInElements(self._elements)
    for _, subTab in ipairs(self._subTabs) do
        closePopupsInElements(subTab._elements)
    end
end

function Tab:_EnsureSubTabBar()
    if self._subTabBar then
        return self._subTabBar
    end

    local bar = Create.Instance("Frame", {
        Name = "SubTabBar",
        BackgroundColor3 = Colors.Secondary,
        BackgroundTransparency = 0.1,
        BorderSizePixel = 0,
        Size = UDim2.new(0, 0, 0, 30),
        AutomaticSize = Enum.AutomaticSize.X,
        LayoutOrder = 0,
        Parent = self._content,
    })
    Create.Corner(bar, Sizes.Corner.Full or 100)
    Create.Stroke(bar, Colors.Border, 0.2, 1)
    Create.Shadow(bar, {
        Transparency = 0.48,
        BlurRadius = 10,
        Offset = UDim2.fromOffset(0, 3),
        ShowBehindParent = false,
    })
    Create.Padding(bar, 3, 3, 4, 4)

    local barLayout =
        Create.ListLayout(bar, 4, Enum.SortOrder.LayoutOrder, Enum.FillDirection.Horizontal)
    barLayout.VerticalAlignment = Enum.VerticalAlignment.Center

    self._subTabBar = bar
    return bar
end

function Tab:CreateSubTab(name: string)
    local subTabName = tostring(name or "General")
    local bar = self:_EnsureSubTabBar()
    local orderIndex = #self._subTabs + 1

    local pill = Create.Instance("TextButton", {
        Name = "SubTab_" .. subTabName,
        FontFace = Fonts.Medium,
        Text = "  " .. subTabName .. "  ",
        TextColor3 = Colors.TextDark,
        TextSize = 12,
        AutoButtonColor = false,
        BackgroundColor3 = Colors.AccentSurface or Colors.Secondary,
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        AutomaticSize = Enum.AutomaticSize.X,
        Size = UDim2.new(0, 0, 0, 24),
        LayoutOrder = orderIndex,
        ZIndex = 2,
        Parent = bar,
    })
    Create.Corner(pill, Sizes.Corner.Full or 100)
    Create.Padding(pill, 0, 0, 10, 10)
    local pillStroke = Create.Stroke(pill, Colors.AccentBorder or Colors.Accent, 1, 1)

    local subContent = Create.Instance("Frame", {
        Name = subTabName .. "_SubContent",
        BackgroundTransparency = 1,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        LayoutOrder = 1,
        Visible = false,
        Parent = self._content,
    })
    Create.ListLayout(subContent, Sizes.Tab.ContentPadding or 10)

    local ownerTab = self
    local subTab = {
        _name = subTabName,
        _tab = ownerTab,
        _window = ownerTab._window,
        _content = subContent,
        _elements = {},
        _pill = pill,
        _stroke = pillStroke,
    }

    local function addSubEl(el)
        table.insert(subTab._elements, el)
        return el
    end

    subTab.Select = function(_self)
        if ownerTab._currentSubTab and ownerTab._currentSubTab ~= subTab then
            ownerTab._currentSubTab:Deselect()
        end
        ownerTab._currentSubTab = subTab
        subContent.Visible = true
        if ownerTab._window and ownerTab._window._contentContainer then
            ownerTab._window._contentContainer.CanvasPosition = Vector2.zero
        end
        Tween.Create(pill, { BackgroundTransparency = 0.08, TextColor3 = Colors.Text }, "Fast")
        Tween.Create(pillStroke, { Transparency = 0.15 }, "Fast")
        if
            ownerTab._window
            and ownerTab._window._searchBox
            and ownerTab._window._searchBox.Text ~= ""
        then
            ownerTab._window:_ApplySearchFilter(ownerTab._window._searchBox.Text)
        end
    end

    subTab.Deselect = function(_self)
        subContent.Visible = false
        Tween.Create(pill, { BackgroundTransparency = 1, TextColor3 = Colors.TextDark }, "Fast")
        Tween.Create(pillStroke, { Transparency = 1 }, "Fast")
        closePopupsInElements(subTab._elements)
    end

    subTab.CreateSection = function(_self, config)
        local ContentSection = require(script.Parent.ContentSection)
        return addSubEl(ContentSection.new(subTab, config))
    end

    subTab.CreateRow = function(_self, config)
        return addSubEl(Bento.Row(subContent, ownerTab._window, config))
    end

    subTab.CreateColumns = function(_self, config)
        return Bento.Columns(subContent, ownerTab._window, config)
    end

    subTab.StatusCard = function(_self, config)
        return addSubEl(Bento.StatusCard(subContent, ownerTab._window, config))
    end

    subTab.Paragraph = function(_self, config)
        local Paragraph = require(script.Parent.Paragraph)
        return addSubEl(Paragraph.new(subContent, config))
    end

    subTab.Button = function(_self, config)
        return addSubEl(Button.new(subContent, config, ownerTab._window))
    end

    subTab.Toggle = function(_self, config)
        return addSubEl(Toggle.new(subContent, config, ownerTab._window))
    end

    subTab.Slider = function(_self, config)
        return addSubEl(Slider.new(subContent, config, ownerTab._window))
    end

    subTab.Dropdown = function(_self, config)
        return addSubEl(Dropdown.new(subContent, config, ownerTab._window))
    end

    subTab.Keybind = function(_self, config)
        local Keybind = require(script.Parent.Keybind)
        return addSubEl(Keybind.new(subContent, config, ownerTab._window))
    end

    subTab.ColorPicker = function(_self, config)
        local ColorPicker = require(script.Parent.ColorPicker)
        return addSubEl(ColorPicker.new(subContent, config, ownerTab._window))
    end

    subTab.TextBox = function(_self, config)
        return addSubEl(TextBox.new(subContent, config, ownerTab._window))
    end

    subTab.Image = function(_self, config)
        return addSubEl(Image.new(subContent, config))
    end

    subTab.SectionHeader = function(_self, config)
        return addSubEl(Bento.SectionHeader(subContent, config))
    end

    subTab.StatusCard = function(_self, config)
        return addSubEl(Bento.StatusCard(subContent, ownerTab._window, config))
    end

    subTab.TrackerCard = function(_self, config)
        local TrackerCard = require(script.Parent.TrackerCard)
        return addSubEl(TrackerCard.new(subContent, config, ownerTab._window))
    end

    subTab.ItemRow = function(_self, config)
        return addSubEl(Bento.ItemRow(subContent, ownerTab._window, config))
    end

    subTab.CreateConfigSection = function(_self)
        local section = subTab:CreateSection(ConfigUIDefaults.SectionTitle or "Configuration")
        return section:CreateConfigSection()
    end

    subTab.Destroy = function(_self)
        for _, element in ipairs(subTab._elements) do
            if element and element.Destroy then
                element:Destroy()
            end
        end
        table.clear(subTab._elements)
        subContent:Destroy()
        pill:Destroy()
    end

    self:Connect(pill.MouseButton1Click, function()
        subTab:Select()
    end)

    self:Connect(pill.MouseEnter, function()
        if ownerTab._currentSubTab ~= subTab then
            Tween.Create(pill, { TextColor3 = Colors.Text }, "Fast")
        end
    end)

    self:Connect(pill.MouseLeave, function()
        if ownerTab._currentSubTab ~= subTab then
            Tween.Create(pill, { TextColor3 = Colors.TextDark }, "Fast")
        end
    end)

    table.insert(self._subTabs, subTab)
    if not self._currentSubTab then
        subTab:Select()
    end

    return subTab
end

-- Content helpers
function Tab:GetContent()
    return self._content
end

function Tab:CreateSection(config)
    local ContentSection = require(script.Parent.ContentSection)
    return self:_AddElement(ContentSection.new(self, config))
end

function Tab:Paragraph(config)
    local Paragraph = require(script.Parent.Paragraph)
    return self:_AddElement(Paragraph.new(self._content, config))
end

function Tab:Button(config)
    return self:_AddElement(Button.new(self._content, config, self._window))
end

function Tab:Toggle(config)
    return self:_AddElement(Toggle.new(self._content, config, self._window))
end

function Tab:Slider(config)
    return self:_AddElement(Slider.new(self._content, config, self._window))
end

function Tab:Dropdown(config)
    return self:_AddElement(Dropdown.new(self._content, config, self._window))
end

function Tab:Keybind(config)
    local Keybind = require(script.Parent.Keybind)
    return self:_AddElement(Keybind.new(self._content, config, self._window))
end

function Tab:ColorPicker(config)
    local ColorPicker = require(script.Parent.ColorPicker)
    return self:_AddElement(ColorPicker.new(self._content, config, self._window))
end

function Tab:TextBox(config)
    return self:_AddElement(TextBox.new(self._content, config, self._window))
end

function Tab:Image(config)
    return self:_AddElement(Image.new(self._content, config))
end

function Tab:SectionHeader(config)
    return self:_AddElement(Bento.SectionHeader(self._content, config))
end

function Tab:CreateCardRow(config)
    return self:_AddElement(Bento.CardRow(self._content, self._window, config))
end

function Tab:ItemRow(config)
    return self:_AddElement(Bento.ItemRow(self._content, self._window, config))
end

function Tab:CreateRow(config)
    return self:_AddElement(Bento.Row(self._content, self._window, config))
end

function Tab:CreateColumns(config)
    return Bento.Columns(self._content, self._window, config)
end

function Tab:StatusCard(config)
    return self:_AddElement(Bento.StatusCard(self._content, self._window, config))
end

function Tab:TrackerCard(config)
    local TrackerCard = require(script.Parent.TrackerCard)
    return self:_AddElement(TrackerCard.new(self._content, config, self._window))
end

function Tab:CreateConfigSection()
    local section = self:CreateSection(ConfigUIDefaults.SectionTitle or "Configuration")
    return section:CreateConfigSection()
end

function Tab:CreateSabotageSection()
    local section = self:CreateSection("Sabotage")
    return section:CreateSabotageSection()
end

function Tab:Destroy()
    for _, subTab in ipairs(self._subTabs) do
        subTab:Destroy()
    end
    table.clear(self._subTabs)
    self._currentSubTab = nil

    for _, element in ipairs(self._elements) do
        if element.Destroy then
            element:Destroy()
        end
    end
    table.clear(self._elements)

    if self._content then
        self._content:Destroy()
    end

    BaseComponent.Destroy(self)
end

return Tab
