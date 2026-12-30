local Create = require(script.Parent.Parent.Utils.Create)
local Services = require(script.Parent.Parent.Utils.Services)
local Tween = require(script.Parent.Parent.Utils.Tween)
local Colors = require(script.Parent.Parent.Constants.Colors)
local Sizes = require(script.Parent.Parent.Constants.Sizes)
local Fonts = require(script.Parent.Parent.Constants.Fonts)
local Defaults = require(script.Parent.Parent.Constants.Defaults)
local Icons = require(script.Parent.Parent.Constants.Icons)
local BaseComponent = require(script.Parent.Parent.Core.BaseComponent)

local Button = require(script.Parent.Button)
local Toggle = require(script.Parent.Toggle)
local Checkbox = require(script.Parent.Checkbox)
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
    self._subTabPillsContainer = nil
    self._subTabIndicator = nil
    self._subTabIndicatorStroke = nil
    self._subTabIndicatorScale = nil
    self._subTabDragging = false
    self._subTabAnimToken = 0
    self._subTabAnimatingUntil = 0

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

    self:OnThemeChanged(function()
        local isSelected = window._currentTab == self
        self._button.BackgroundColor3 = Colors.Secondary
        self._text.TextColor3 = if isSelected then Colors.Text else Colors.TextDark
        self._icon.ImageColor3 = if isSelected then Colors.Accent else Colors.TextDark
        if self._gridCells then
            for _, cell in ipairs(self._gridCells) do
                cell.BackgroundColor3 = if isSelected then Colors.Accent else Colors.TextDark
            end
        end
        if self._subTabBar then
            self._subTabBar.BackgroundColor3 = Colors.Secondary
        end
        if self._subTabBarStroke then
            self._subTabBarStroke.Color = Colors.Border
        end
        if self._subTabIndicator then
            self._subTabIndicator.BackgroundColor3 = Colors.AccentSurface or Colors.Secondary
        end
        if self._subTabIndicatorStroke then
            self._subTabIndicatorStroke.Color = Colors.AccentBorder or Colors.Accent
        end
        for _, sub in ipairs(self._subTabs) do
            local subActive = self._currentSubTab == sub
            sub._pill.TextColor3 = if subActive then Colors.Text else Colors.TextDark
        end
    end)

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
    if self._subTabIndicator and self._currentSubTab then
        task.defer(function()
            self:_SyncSubTabIndicator(false)
        end)
    end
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

function Tab:_SyncSubTabIndicator(animated: boolean?, targetSubTab: any?)
    local activeSub = targetSubTab or self._currentSubTab
    local bar = self._subTabBar
    local indicator = self._subTabIndicator
    if not activeSub or not bar or not bar.Parent or not indicator or not indicator.Parent then
        return
    end

    local pill = activeSub._pill
    if not pill or not pill.Parent or pill.AbsoluteSize.X <= 0 or bar.AbsoluteSize.X <= 0 then
        return
    end

    local scaleObj = if self._window and self._window._containerScale
        then self._window._containerScale
        else nil
    local uiScale = if scaleObj and scaleObj.Scale > 0.01 then scaleObj.Scale else 1

    local targetX = math.round((pill.AbsolutePosition.X - bar.AbsolutePosition.X) / uiScale)
    local targetY = math.round((pill.AbsolutePosition.Y - bar.AbsolutePosition.Y) / uiScale)
    local targetW = math.round(pill.AbsoluteSize.X / uiScale)
    local targetH = math.round(pill.AbsoluteSize.Y / uiScale)

    indicator.Visible = true

    if animated then
        self._subTabAnimToken += 1
        local token = self._subTabAnimToken
        self._subTabAnimatingUntil = os.clock() + 0.48

        local glideInfo = TweenInfo.new(0.46, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)
        local ok, tween = pcall(function()
            return Services.TweenService:Create(indicator, glideInfo, {
                Position = UDim2.fromOffset(targetX, targetY),
                Size = UDim2.fromOffset(targetW, targetH),
            })
        end)
        if ok and tween then
            if self._subTabIndicatorTween then
                self._subTabIndicatorTween:Cancel()
            end
            self._subTabIndicatorTween = tween
            tween:Play()
        else
            indicator.Position = UDim2.fromOffset(targetX, targetY)
            indicator.Size = UDim2.fromOffset(targetW, targetH)
        end

        if self._subTabIndicatorScale then
            self._subTabIndicatorScale.Scale = 0.96
            Tween.Create(
                self._subTabIndicatorScale,
                { Scale = 1 },
                0.38,
                Enum.EasingStyle.Back,
                Enum.EasingDirection.Out
            )
        end

        task.delay(0.49, function()
            if self._subTabAnimToken == token then
                self._subTabAnimatingUntil = 0
            end
        end)
    else
        if self._subTabIndicatorTween then
            self._subTabIndicatorTween:Cancel()
            self._subTabIndicatorTween = nil
        end
        indicator.Position = UDim2.fromOffset(targetX, targetY)
        indicator.Size = UDim2.fromOffset(targetW, targetH)
        if self._subTabIndicatorScale then
            self._subTabIndicatorScale.Scale = 1
        end
    end
end

function Tab:_FindNearestSubTabForX(centerX: number): (any?, number, number)
    local bar = self._subTabBar
    if not bar or #self._subTabs == 0 then
        return nil, 0, 0
    end

    local nearest = self._subTabs[1]
    local bestDist = math.huge
    local rects = {}

    local scaleObj = if self._window and self._window._containerScale
        then self._window._containerScale
        else nil
    local uiScale = if scaleObj and scaleObj.Scale > 0.01 then scaleObj.Scale else 1

    for i, sub in ipairs(self._subTabs) do
        local p = sub._pill
        local rx = (p.AbsolutePosition.X - bar.AbsolutePosition.X) / uiScale
        local rw = p.AbsoluteSize.X / uiScale
        local rc = rx + rw * 0.5
        rects[i] = { Sub = sub, X = rx, W = rw, Center = rc }
        local dist = math.abs(centerX - rc)
        if dist < bestDist then
            bestDist = dist
            nearest = sub
        end
    end

    -- Interpolate pill width smoothly between adjacent tabs while dragging
    local interpW = nearest._pill.AbsoluteSize.X / uiScale
    if #rects >= 2 then
        if centerX <= rects[1].Center then
            interpW = rects[1].W
        elseif centerX >= rects[#rects].Center then
            interpW = rects[#rects].W
        else
            for i = 1, #rects - 1 do
                local a = rects[i]
                local b = rects[i + 1]
                if centerX >= a.Center and centerX <= b.Center then
                    local span = math.max(b.Center - a.Center, 1)
                    local alpha = math.clamp((centerX - a.Center) / span, 0, 1)
                    interpW = math.round(a.W + (b.W - a.W) * alpha)
                    break
                end
            end
        end
    end

    local minX = rects[1].X
    local maxRight = rects[#rects].X + rects[#rects].W
    return nearest, interpW, math.max(minX, maxRight - interpW), minX
end

function Tab:_AttachPillScrubbing(pill: TextButton, subTab: any)
    self:Connect(pill.InputBegan, function(input: InputObject)
        if
            input.UserInputType ~= Enum.UserInputType.MouseButton1
            and input.UserInputType ~= Enum.UserInputType.Touch
        then
            return
        end

        local bar = self._subTabBar
        local indicator = self._subTabIndicator
        if not bar or not indicator or #self._subTabs == 0 then
            return
        end

        local isMouse = input.UserInputType == Enum.UserInputType.MouseButton1
        local dragInputRef = input
        local startPointerX = if isMouse
            then Services.UserInputService:GetMouseLocation().X
            else input.Position.X
        local movedPastThreshold = false
        local activePreviewSub = subTab

        local renderConn: RBXScriptConnection? = nil
        local touchConn: RBXScriptConnection? = nil
        local endConn: RBXScriptConnection? = nil

        local function updateScrub(pointerX: number)
            if not bar.Parent or not indicator.Parent then
                return
            end

            local deltaX = pointerX - startPointerX
            if not movedPastThreshold then
                if math.abs(deltaX) <= 5 then
                    return
                end
                movedPastThreshold = true
                self._subTabDragging = true
                if self._subTabIndicatorTween then
                    self._subTabIndicatorTween:Cancel()
                    self._subTabIndicatorTween = nil
                end
                if self._subTabIndicatorScale then
                    Tween.Create(self._subTabIndicatorScale, { Scale = 0.95 }, "Fast")
                end
                -- Anchor drag from currently selected pill if scrubbing out of it
                self:_SyncSubTabIndicator(false, self._currentSubTab or subTab)
            end

            local scaleObj = if self._window and self._window._containerScale
                then self._window._containerScale
                else nil
            local uiScale = if scaleObj and scaleObj.Scale > 0.01 then scaleObj.Scale else 1

            local localPointerX = (pointerX - bar.AbsolutePosition.X) / uiScale
            local nearest, interpW, maxX, minX = self:_FindNearestSubTabForX(localPointerX)
            if not nearest then
                return
            end

            local clampedX = math.clamp(math.round(localPointerX - interpW * 0.5), minX, maxX)
            local yOffset = math.round((pill.AbsolutePosition.Y - bar.AbsolutePosition.Y) / uiScale)
            indicator.Visible = true
            indicator.Position = UDim2.fromOffset(clampedX, yOffset)
            indicator.Size = UDim2.fromOffset(interpW, math.round(pill.AbsoluteSize.Y / uiScale))

            if nearest ~= activePreviewSub then
                activePreviewSub = nearest
            end

            for _, s in ipairs(self._subTabs) do
                s._pill.TextColor3 = if s == nearest then Colors.Text else Colors.TextDark
            end
        end

        local function finishScrub()
            if renderConn then
                renderConn:Disconnect()
                renderConn = nil
            end
            if touchConn then
                touchConn:Disconnect()
                touchConn = nil
            end
            if endConn then
                endConn:Disconnect()
                endConn = nil
            end

            local wasDragging = self._subTabDragging
            self._subTabDragging = false

            if wasDragging then
                if activePreviewSub and activePreviewSub ~= self._currentSubTab then
                    activePreviewSub:Select()
                else
                    self:_SyncSubTabIndicator(true, self._currentSubTab)
                    for _, s in ipairs(self._subTabs) do
                        s._pill.TextColor3 = if s == self._currentSubTab
                            then Colors.Text
                            else Colors.TextDark
                    end
                end
            else
                subTab:Select()
            end
        end

        if isMouse then
            renderConn = Services.RunService.RenderStepped:Connect(function()
                if
                    not Services.UserInputService:IsMouseButtonPressed(
                        Enum.UserInputType.MouseButton1
                    )
                then
                    finishScrub()
                    return
                end
                updateScrub(Services.UserInputService:GetMouseLocation().X)
            end)
        else
            touchConn = Services.UserInputService.InputChanged:Connect(function(changed)
                if
                    changed == dragInputRef
                    and changed.UserInputType == Enum.UserInputType.Touch
                then
                    updateScrub(changed.Position.X)
                end
            end)
        end

        endConn = Services.UserInputService.InputEnded:Connect(function(endedInput)
            if endedInput == dragInputRef then
                finishScrub()
            end
        end)
    end)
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
    self._subTabBarStroke = Create.Stroke(bar, Colors.Border, 0.2, 1)
    Create.Shadow(bar, {
        Transparency = 0.48,
        BlurRadius = 10,
        Offset = UDim2.fromOffset(0, 3),
        ShowBehindParent = false,
    })

    local indicatorOverlay = Create.Instance("Frame", {
        Name = "IndicatorOverlay",
        BackgroundTransparency = 1,
        Size = UDim2.fromScale(1, 1),
        ZIndex = 1,
        Parent = bar,
    })

    local indicator = Create.Instance("Frame", {
        Name = "SubTabIndicator",
        BackgroundColor3 = Colors.AccentSurface or Colors.Secondary,
        BackgroundTransparency = 0.08,
        BorderSizePixel = 0,
        Position = UDim2.fromOffset(4, 3),
        Size = UDim2.fromOffset(0, 24),
        Visible = false,
        ZIndex = 1,
        Parent = indicatorOverlay,
    })
    Create.Corner(indicator, Sizes.Corner.Full or 100)
    self._subTabIndicatorStroke =
        Create.Stroke(indicator, Colors.AccentBorder or Colors.Accent, 0.15, 1)
    self._subTabIndicatorScale = Create.Instance("UIScale", {
        Scale = 1,
        Parent = indicator,
    })

    local pillsContainer = Create.Instance("Frame", {
        Name = "SubTabPills",
        BackgroundTransparency = 1,
        Size = UDim2.new(0, 0, 0, 30),
        AutomaticSize = Enum.AutomaticSize.X,
        ZIndex = 2,
        Parent = bar,
    })
    Create.Padding(pillsContainer, 3, 3, 4, 4)

    local barLayout = Create.ListLayout(
        pillsContainer,
        4,
        Enum.SortOrder.LayoutOrder,
        Enum.FillDirection.Horizontal
    )
    barLayout.VerticalAlignment = Enum.VerticalAlignment.Center

    self:Connect(bar:GetPropertyChangedSignal("AbsoluteSize"), function()
        if not self._subTabDragging and os.clock() >= self._subTabAnimatingUntil then
            self:_SyncSubTabIndicator(false)
        end
    end)

    self._subTabBar = bar
    self._subTabPillsContainer = pillsContainer
    self._subTabIndicator = indicator
    return bar
end

function Tab:CreateSubTab(name: string)
    local subTabName = tostring(name or "General")
    self:_EnsureSubTabBar()
    local pillsContainer = self._subTabPillsContainer
    local orderIndex = #self._subTabs + 1

    local pill = Create.Instance("TextButton", {
        Name = "SubTab_" .. subTabName,
        FontFace = Fonts.Medium,
        Text = "  " .. subTabName .. "  ",
        TextColor3 = Colors.TextDark,
        TextSize = 12,
        AutoButtonColor = false,
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        AutomaticSize = Enum.AutomaticSize.X,
        Size = UDim2.new(0, 0, 0, 24),
        LayoutOrder = orderIndex,
        ZIndex = 3,
        Parent = pillsContainer,
    })
    Create.Corner(pill, Sizes.Corner.Full or 100)
    Create.Padding(pill, 0, 0, 10, 10)

    local subContent = Create.Instance("Frame", {
        Name = subTabName .. "_SubContent",
        BackgroundTransparency = 1,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        LayoutOrder = 1,
        Visible = false,
        Parent = self._content,
    })

    local subBody = Create.Instance("Frame", {
        Name = subTabName .. "_Body",
        BackgroundTransparency = 1,
        Position = UDim2.fromOffset(0, 0),
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        Parent = subContent,
    })
    local bodyScale = Create.Instance("UIScale", {
        Scale = 1,
        Parent = subBody,
    })
    Create.ListLayout(subBody, Sizes.Tab.ContentPadding or 10)

    local ownerTab = self
    local subTab = {
        _name = subTabName,
        _index = orderIndex,
        _tab = ownerTab,
        _window = ownerTab._window,
        _content = subContent,
        _body = subBody,
        _elements = {},
        _sectionGrid = nil,
        _pill = pill,
    }

    subTab._EnsureSectionGrid = function(targetSubTab)
        if not targetSubTab._sectionGrid then
            targetSubTab._sectionGrid = Bento.SectionGrid(subBody, ownerTab._window, {
                LayoutOrder = 2,
            })
        end
        return targetSubTab._sectionGrid
    end

    local function addSubEl(el)
        table.insert(subTab._elements, el)
        return el
    end

    subTab.Select = function(_self)
        local previousSub = ownerTab._currentSubTab
        local isInitialSelection = previousSub == nil
        local direction = if previousSub and previousSub._index
            then (if orderIndex >= previousSub._index then 1 else -1)
            else 1

        if previousSub and previousSub ~= subTab then
            previousSub:Deselect()
        end

        ownerTab._currentSubTab = subTab
        subContent.Visible = true

        if ownerTab._window and ownerTab._window._contentContainer then
            ownerTab._window._contentContainer.CanvasPosition = Vector2.zero
        end

        Tween.Create(pill, { TextColor3 = Colors.Text }, "Slow")
        ownerTab:_SyncSubTabIndicator(not isInitialSelection, subTab)

        if not isInitialSelection and previousSub ~= subTab then
            subBody.Position = UDim2.fromOffset(direction * 28, 0)
            bodyScale.Scale = 0.98
            Tween.Create(
                subBody,
                { Position = UDim2.fromOffset(0, 0) },
                0.44,
                Enum.EasingStyle.Quart,
                Enum.EasingDirection.Out
            )
            Tween.Create(
                bodyScale,
                { Scale = 1 },
                0.44,
                Enum.EasingStyle.Quart,
                Enum.EasingDirection.Out
            )
        else
            subBody.Position = UDim2.fromOffset(0, 0)
            bodyScale.Scale = 1
        end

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
        Tween.Create(pill, { TextColor3 = Colors.TextDark }, "Slow")
        closePopupsInElements(subTab._elements)
    end

    subTab.CreateSection = function(_self, config)
        local ContentSection = require(script.Parent.ContentSection)
        return addSubEl(ContentSection.new(subTab, config))
    end

    subTab.CreateRow = function(_self, config)
        return addSubEl(Bento.Row(subBody, ownerTab._window, config))
    end

    subTab.CreateColumns = function(_self, config)
        return Bento.Columns(subBody, ownerTab._window, config)
    end

    subTab.StatusCard = function(_self, config)
        return addSubEl(Bento.StatusCard(subBody, ownerTab._window, config))
    end

    subTab.Paragraph = function(_self, config)
        local Paragraph = require(script.Parent.Paragraph)
        return addSubEl(Paragraph.new(subBody, config))
    end

    subTab.Button = function(_self, config)
        return addSubEl(Button.new(subBody, config, ownerTab._window))
    end

    subTab.Toggle = function(_self, config)
        return addSubEl(Toggle.new(subBody, config, ownerTab._window))
    end

    subTab.Checkbox = function(_self, config)
        return addSubEl(Checkbox.new(subBody, config, ownerTab._window))
    end

    subTab.Slider = function(_self, config)
        return addSubEl(Slider.new(subBody, config, ownerTab._window))
    end

    subTab.Dropdown = function(_self, config)
        return addSubEl(Dropdown.new(subBody, config, ownerTab._window))
    end

    subTab.Keybind = function(_self, config)
        local Keybind = require(script.Parent.Keybind)
        return addSubEl(Keybind.new(subBody, config, ownerTab._window))
    end

    subTab.ColorPicker = function(_self, config)
        local ColorPicker = require(script.Parent.ColorPicker)
        return addSubEl(ColorPicker.new(subBody, config, ownerTab._window))
    end

    subTab.TextBox = function(_self, config)
        return addSubEl(TextBox.new(subBody, config, ownerTab._window))
    end

    subTab.Image = function(_self, config)
        return addSubEl(Image.new(subBody, config))
    end

    subTab.SectionHeader = function(_self, config)
        return addSubEl(Bento.SectionHeader(subBody, config))
    end

    subTab.StatusCard = function(_self, config)
        return addSubEl(Bento.StatusCard(subBody, ownerTab._window, config))
    end

    subTab.TrackerCard = function(_self, config)
        local TrackerCard = require(script.Parent.TrackerCard)
        return addSubEl(TrackerCard.new(subBody, config, ownerTab._window))
    end

    subTab.ItemRow = function(_self, config)
        return addSubEl(Bento.ItemRow(subBody, ownerTab._window, config))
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
        if subTab._sectionGrid then
            subTab._sectionGrid:Destroy()
            subTab._sectionGrid = nil
        end
        subContent:Destroy()
        pill:Destroy()
    end

    self:_AttachPillScrubbing(pill, subTab)

    self:Connect(pill.MouseEnter, function()
        if ownerTab._currentSubTab ~= subTab and not ownerTab._subTabDragging then
            Tween.Create(pill, { TextColor3 = Colors.Text }, "Fast")
        end
    end)

    self:Connect(pill.MouseLeave, function()
        if ownerTab._currentSubTab ~= subTab and not ownerTab._subTabDragging then
            Tween.Create(pill, { TextColor3 = Colors.TextDark }, "Fast")
        end
    end)

    self:Connect(pill:GetPropertyChangedSignal("AbsoluteSize"), function()
        if
            ownerTab._currentSubTab == subTab
            and not ownerTab._subTabDragging
            and os.clock() >= ownerTab._subTabAnimatingUntil
        then
            ownerTab:_SyncSubTabIndicator(false, subTab)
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

function Tab:_EnsureSectionGrid()
    if not self._sectionGrid then
        self._sectionGrid = Bento.SectionGrid(self._content, self._window, {
            LayoutOrder = 2,
        })
    end
    return self._sectionGrid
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

function Tab:Checkbox(config)
    return self:_AddElement(Checkbox.new(self._content, config, self._window))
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

    if self._sectionGrid then
        self._sectionGrid:Destroy()
        self._sectionGrid = nil
    end

    if self._content then
        self._content:Destroy()
    end

    BaseComponent.Destroy(self)
end

return Tab
