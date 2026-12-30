--[[
    AcrylicUI - Dropdown Component

    A dropdown menu with single/multi-select support.
]]

local Create = require(script.Parent.Parent.Utils.Create)
local BaseComponent = require(script.Parent.Parent.Core.BaseComponent)
local Tween = require(script.Parent.Parent.Utils.Tween)
local Services = require(script.Parent.Parent.Utils.Services)
local Colors = require(script.Parent.Parent.Constants.Colors)
local Sizes = require(script.Parent.Parent.Constants.Sizes)
local Fonts = require(script.Parent.Parent.Constants.Fonts)
local Defaults = require(script.Parent.Parent.Constants.Defaults)
local Icons = require(script.Parent.Parent.Constants.Icons)
local Layers = require(script.Parent.Parent.Constants.Layers)

local Dropdown = {}
Dropdown.__index = Dropdown
setmetatable(Dropdown, { __index = BaseComponent })
local ComponentDefaults = Defaults.Components or {}
local CommonDefaults = ComponentDefaults.Common or {}
local DropdownDefaults = ComponentDefaults.Dropdown or {}
local ComponentIcons = Icons.Components or {}
local DropdownLayers = Layers.Dropdown or {}
local DropdownSizes = Sizes.Dropdown or {}
local OPTION_DEFAULT_ICON = ComponentIcons.DropdownSelected or "rbxassetid://88132848916505"
local SEARCH_ICON = ComponentIcons.DropdownSearch or "rbxassetid://128765590084906"
local POPUP_ZINDEX = math.max(DropdownLayers.Options or 910, 910)

local function NormalizeOptions(
    rawOptions: { any },
    explicitIcons: { [string]: any }?
): ({ string }, { [string]: any })
    local names: { string } = {}
    local iconMap: { [string]: any } = {}

    if type(explicitIcons) == "table" then
        for key, iconVal in pairs(explicitIcons) do
            iconMap[tostring(key)] = iconVal
        end
    end

    for _, item in ipairs(rawOptions) do
        if type(item) == "table" then
            local optionName = tostring(item.Name or item.Label or item.Text or item[1] or "")
            if optionName ~= "" then
                table.insert(names, optionName)
                if item.Icon ~= nil then
                    iconMap[optionName] = item.Icon
                end
            end
        elseif item ~= nil then
            table.insert(names, tostring(item))
        end
    end

    return names, iconMap
end

local function ResolveSearchConfig(searchConfig, name: string): (boolean, string)
    if searchConfig == true then
        return true, "Search " .. name .. "..."
    end

    if type(searchConfig) == "string" then
        return true, searchConfig
    end

    if type(searchConfig) == "table" then
        local enabled = if searchConfig.Enabled == nil then true else searchConfig.Enabled == true
        local placeholder = searchConfig.Placeholder or "Search " .. name .. "..."
        return enabled, tostring(placeholder)
    end

    return false, ""
end

local function IsPointInsideGui(gui: GuiObject?, point: Vector2): boolean
    if not gui or not gui.Parent then
        return false
    end

    local position = gui.AbsolutePosition
    local size = gui.AbsoluteSize
    return point.X >= position.X
        and point.X <= position.X + size.X
        and point.Y >= position.Y
        and point.Y <= position.Y + size.Y
end

export type DropdownConfig = {
    Name: string?,
    Description: string?,
    Desc: string?,
    Inline: boolean?,
    FullWidth: boolean?,
    Options: { any }?,
    OptionIcons: { [string]: any }?,
    DefaultOptionIcon: (string | number)?,
    Default: string | { string }?,
    MultiSelect: boolean?,
    Search: boolean | string | { Enabled: boolean?, Placeholder: string? }?,
    Flag: string?,
    Callback: ((selected: string | { string }) -> ())?,
}

export type DropdownObject = {
    SetValue: (self: DropdownObject, value: string | { string }) -> (),
    GetValue: (self: DropdownObject) -> string | { string },
    Refresh: (self: DropdownObject, options: { string }) -> (),
    Open: (self: DropdownObject) -> (),
    Close: (self: DropdownObject) -> (),
    Block: (self: DropdownObject, text: string?) -> (),
    Unblock: (self: DropdownObject) -> (),
    IsBlocked: (self: DropdownObject) -> boolean,
    Destroy: (self: DropdownObject) -> (),
}

--[[
    Creates a new dropdown component

    @param parent Instance - Parent container
    @param config DropdownConfig - Dropdown configuration
    @return DropdownObject - Dropdown control object
]]
function Dropdown.new(parent: Instance, config: DropdownConfig, window): DropdownObject
    local self
    config = config or {}

    local name = config.Name or DropdownDefaults.Name or "Dropdown"
    local rawOptions = config.Options
        or DropdownDefaults.Options
        or { "Option 1", "Option 2", "Option 3" }
    local options, optionIcons = NormalizeOptions(rawOptions, config.OptionIcons)
    local multiSelect = if config.MultiSelect == nil
        then (DropdownDefaults.MultiSelect or false)
        else config.MultiSelect
    local callback = config.Callback or function() end
    local searchEnabled, searchPlaceholder = ResolveSearchConfig(config.Search, name)
    local description = Create.GetDescription(config)
    local hasDescription = description ~= nil
    local height = hasDescription
            and (DropdownSizes.HeightWithDescription or CommonDefaults.HeightWithDescription or 50)
        or Sizes.Dropdown.Height

    local selected = if multiSelect
        then (if type(config.Default) == "table" then config.Default else {})
        else config.Default or options[1]

    self = BaseComponent.new(Dropdown, {
        Parent = parent,
        Size = UDim2.new(1, 0, 0, height),
        Blockable = true,
        Flag = config.Flag,
        Window = window,
    })

    if self._isSectionRow then
        height = if hasDescription then 46 else 36
        self._frame.Size = UDim2.new(1, 0, 0, height)
    end

    self._options = options
    self._optionIcons = optionIcons
    self._defaultOptionIcon = config.DefaultOptionIcon or OPTION_DEFAULT_ICON
    self._multiSelect = multiSelect
    self._callback = callback
    self._expanded = false
    self._selected = selected
    self._searchEnabled = searchEnabled
    self._searchPlaceholder = searchPlaceholder
    self._searchText = ""
    self._animToken = 0
    self._animateEntries = false
    self._targetPopupPos = UDim2.new()
    self._popupOpenUp = false
    self._name = name
    self._inline = (config.FullWidth == true or (config.Inline == true and not self._isSectionRow))
        and not hasDescription

    self._label = Create.ComponentLabel(
        self._frame,
        name,
        hasDescription,
        DropdownSizes.LabelRightPadding or 120
    )
    if self._inline then
        self._label.Visible = false
    end

    -- Description
    local descLabel = Create.Description(
        self._frame,
        description,
        UDim2.new(0, Sizes.Component.LabelLeft or 10, 0, Sizes.Component.SectionHeaderHeight or 25),
        UDim2.new(
            1,
            -(DropdownSizes.DescriptionRightPadding or 162),
            0,
            Sizes.Component.DescriptionHeight or 14
        )
    )

    local fitDropLabel = Create.FitLabelText(self._label, 14, 10)
    if fitDropLabel then
        table.insert(self._connections, fitDropLabel)
    end
    if descLabel then
        local fitDropDesc = Create.FitLabelText(descLabel, 11, 9)
        if fitDropDesc then
            table.insert(self._connections, fitDropDesc)
        end
    end

    -- Selected display
    self._display = Create.Instance("Frame", {
        Name = "Display",
        BackgroundColor3 = Colors.SurfaceElevated or Colors.Secondary,
        BackgroundTransparency = if self._inline
            then 1
            else (CommonDefaults.ControlTransparency or 0.04),
        AnchorPoint = if self._inline then Vector2.zero else Vector2.new(1, 0.5),
        Position = if self._inline then UDim2.fromOffset(0, 0) else UDim2.new(1, -10, 0.5, 0),
        BorderSizePixel = 0,
        Size = if self._inline
            then UDim2.fromScale(1, 1)
            else UDim2.new(
                0,
                DropdownSizes.DisplayWidth or 135,
                0,
                if self._isSectionRow then 24 else (DropdownSizes.DisplayHeight or 26)
            ),
        ZIndex = DropdownLayers.Display or 2,
        Parent = self._frame,
    })

    if not self._inline then
        local function syncResponsiveDropdown()
            if not self._frame or not self._frame.Parent or not self._display then
                return
            end
            local absW = self._frame.AbsoluteSize.X
            if absW <= 0 then
                return
            end
            local logicalW = absW / math.max(0.1, Create.GetEffectiveScale(self._frame))
            local displayW =
                math.clamp(math.floor(logicalW * 0.44), 86, DropdownSizes.DisplayWidth or 135)
            local displayH = if self._isSectionRow then 24 else (DropdownSizes.DisplayHeight or 26)
            self._display.Size = UDim2.fromOffset(displayW, displayH)
            self._display.Position = UDim2.new(1, -10, 0.5, 0)
            local padRight = displayW + 22
            if self._label then
                self._label.Size = UDim2.new(1, -padRight, 0, Sizes.Component.LabelHeight or 20)
            end
            if descLabel then
                descLabel.Size = UDim2.new(1, -padRight, 0, Sizes.Component.DescriptionHeight or 14)
            end
        end
        self:Connect(self._frame:GetPropertyChangedSignal("AbsoluteSize"), syncResponsiveDropdown)
        task.defer(syncResponsiveDropdown)
    end

    if not self._inline then
        Create.Corner(self._display, Sizes.Corner.Medium)
        self._displayStroke = Create.Stroke(self._display)
    end

    -- Selected label
    self._selectedLabel = Create.Instance("TextLabel", {
        Name = "SelectedLabel",
        FontFace = Fonts.Regular,
        TextColor3 = Colors.Text,
        Text = self:_GetFormattedDisplayText(),
        TextTruncate = Enum.TextTruncate.AtEnd,
        BackgroundTransparency = 1,
        TextSize = if self._inline then Fonts.Size.Normal else Fonts.Size.Small,
        Size = UDim2.new(1, -(DropdownSizes.SelectedLabelRightPadding or 30), 1, 0),
        Position = UDim2.new(
            0,
            if self._inline then 12 else (DropdownSizes.SelectedLabelPadding or 10),
            0,
            0
        ),
        TextXAlignment = Enum.TextXAlignment.Left,
        ZIndex = DropdownLayers.Display or 2,
        Parent = self._display,
    })

    if self._inline then
        local fitSelected = Create.FitLabelText(self._selectedLabel, 14, 10)
        if fitSelected then
            table.insert(self._connections, fitSelected)
        end
    end

    -- Arrow indicator
    self._arrow = Create.Instance("ImageLabel", {
        Name = "Arrow",
        ImageColor3 = Colors.TextDark,
        BackgroundTransparency = 1,
        Position = UDim2.new(
            1,
            -(DropdownSizes.ArrowRightOffset or 20),
            0.5,
            -(DropdownSizes.ArrowVerticalOffset or 5)
        ),
        Size = UDim2.new(0, DropdownSizes.ArrowSize or 10, 0, DropdownSizes.ArrowSize or 10),
        Rotation = 0,
        ZIndex = DropdownLayers.Display or 2,
        Parent = self._display,
    })
    Create.ApplyIcon(self._arrow, nil, ComponentIcons.Arrow)

    -- Create options container
    self:_CreateOptionsContainer()

    -- Toggle button
    local toggleBtn = Create.Instance("TextButton", {
        Name = "ToggleButton",
        Text = CommonDefaults.EmptyText or "",
        BackgroundTransparency = 1,
        Size = UDim2.new(1, 0, 1, 0),
        ZIndex = DropdownLayers.ToggleButton or 3,
        Parent = self._display,
    })

    self:Connect(toggleBtn.MouseButton1Click, function()
        if self._blocked then
            return
        end

        if self._expanded then
            self:Close()
        else
            self:Open()
        end
    end)

    local normalBg, hoverBg = Create.GetRowTransparencies(self)
    self._hovered = false
    self._optionEntries = {}

    self:Connect(toggleBtn.MouseEnter, function()
        self._hovered = true
        if not self._blocked then
            Tween.Create(self._frame, { BackgroundTransparency = hoverBg }, "Fast")
            if self._stroke then
                Tween.Create(self._stroke, { Color = Colors.AccentBorder or Colors.Border }, "Fast")
            end
            Tween.Create(self._arrow, { ImageColor3 = Colors.Text }, "Fast")
        end
    end)

    self:Connect(toggleBtn.MouseLeave, function()
        self._hovered = false
        if not self._blocked then
            Tween.Create(self._frame, { BackgroundTransparency = normalBg }, "Fast")
            if self._stroke then
                Tween.Create(self._stroke, { Color = Colors.Border }, "Fast")
            end
            if not self._expanded then
                Tween.Create(self._arrow, { ImageColor3 = Colors.TextDark }, "Fast")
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
        if self._display and not self._inline then
            self._display.BackgroundColor3 = Colors.SurfaceElevated or Colors.Secondary
        end
        if self._displayStroke then
            self._displayStroke.Color = Colors.Border
        end
        if self._selectedLabel then
            self._selectedLabel.TextColor3 = Colors.Text
        end
        if self._arrow then
            self._arrow.ImageColor3 = if self._expanded or self._hovered
                then Colors.Text
                else Colors.TextDark
        end
        if self._optionsContainer then
            self._optionsContainer.BackgroundColor3 = Colors.Background
        end
        if self._popupStroke then
            self._popupStroke.Color = Colors.Border
        end
        for _, entry in ipairs(self._optionEntries) do
            local isSel = self:_IsSelected(entry.Option)
            if entry.Indicator and entry.Indicator.Parent then
                entry.Indicator.BackgroundColor3 = Colors.Accent or Colors.Text
            end
            if entry.Icon and entry.Icon.Parent then
                entry.Icon.ImageColor3 = if isSel
                    then (Colors.Accent or Colors.Text)
                    else Colors.TextDark
            end
            if entry.Text and entry.Text.Parent then
                entry.Text.TextColor3 = if isSel then Colors.Text else Colors.TextDark
            end
        end
    end)

    local contentContainer = self:_GetContentContainer()
    if contentContainer then
        self:Connect(contentContainer:GetPropertyChangedSignal("CanvasPosition"), function()
            if self._expanded then
                self:Close()
            end
        end)
    end

    self:Connect(Services.UserInputService.InputChanged, function(input)
        if self:_ShouldCloseForScrollInput(input) then
            self:Close()
        end
    end)

    if self._window and self._window.GetMinimizedSignal then
        local ok, minimizedSignal = pcall(function()
            return self._window:GetMinimizedSignal()
        end)

        if ok and minimizedSignal then
            self:Connect(minimizedSignal, function(minimized: boolean)
                if minimized and self._expanded then
                    self:Close()
                end
            end)
        end
    end

    local popupParent = self:_GetPopupParent()
    self:Connect(popupParent:GetPropertyChangedSignal("AbsoluteSize"), function()
        if self._expanded then
            self:_PositionOptionsContainer(#self:_GetFilteredOptions())
        end
    end)

    self:Connect(self._display:GetPropertyChangedSignal("AbsolutePosition"), function()
        if self._expanded then
            self:_PositionOptionsContainer(#self:_GetFilteredOptions())
        end
    end)

    self:Connect(self._display:GetPropertyChangedSignal("AbsoluteSize"), function()
        if self._expanded then
            self:_PositionOptionsContainer(#self:_GetFilteredOptions())
        end
    end)

    local baseBlock = self.Block
    self.Block = function(component, text: string?)
        component:Close()
        baseBlock(component, text)
    end

    Create.Configurable(self, self._flag, "Dropdown", function()
        return self._selected
    end, function(value)
        if self._multiSelect then
            if type(value) == "table" then
                self:SetValue(value, true)
            end
        elseif type(value) == "string" then
            self:SetValue(value, true)
        end
    end)

    self:BindTooltip(function()
        if self._inline then
            return {
                Title = self:_GetFormattedDisplayText(),
                Text = description,
                Tooltip = config.Tooltip,
                Labels = { self._selectedLabel },
                Trigger = toggleBtn,
            }
        end

        local labels = { self._label, self._selectedLabel }
        if descLabel then
            table.insert(labels, descLabel)
        end
        return {
            Title = self._name,
            Text = description,
            Tooltip = config.Tooltip,
            Labels = labels,
        }
    end)

    return self
end

function Dropdown:_GetDisplayText(): string
    if self._multiSelect then
        if #self._selected == 0 then
            return DropdownDefaults.NoneText or "None"
        end
        return table.concat(self._selected, DropdownDefaults.Separator or ", ")
    end
    return tostring(self._selected)
end

function Dropdown:_GetFormattedDisplayText(): string
    local text = self:_GetDisplayText()
    if self._inline and self._name and self._name ~= "" then
        return self._name .. ": " .. text
    end
    return text
end

function Dropdown:_GetSearchAreaHeight(): number
    if not self._searchEnabled then
        return 0
    end

    return DropdownSizes.SearchHeight or 40
end

function Dropdown:_GetFilteredOptions(): { string }
    local searchText = string.lower(tostring(self._searchText or ""))
    if not self._searchEnabled or searchText == "" then
        return self._options
    end

    local filtered = {}
    for _, option in ipairs(self._options) do
        if string.find(string.lower(tostring(option)), searchText, 1, true) then
            table.insert(filtered, option)
        end
    end

    return filtered
end

function Dropdown:_IsSelected(option: string): boolean
    if self._multiSelect then
        return table.find(self._selected, option) ~= nil
    end

    return self._selected == option
end

function Dropdown:_GetOptionsCanvasHeight(visibleCount: number): number
    local optionHeight = DropdownSizes.OptionHeight or Sizes.Dropdown.OptionHeight
    if visibleCount <= 0 then
        return 0
    end
    return visibleCount * optionHeight + math.max(0, visibleCount - 1) * 2 + 10
end

function Dropdown:_GetPopupHeight(visibleCount: number): number
    local maxVisible = DropdownSizes.MaxVisibleOptions or Sizes.Dropdown.MaxVisibleOptions
    local searchAreaHeight = self:_GetSearchAreaHeight()
    local contentHeight = if visibleCount == 0
        then (DropdownSizes.EmptyHeight or 42)
        else self:_GetOptionsCanvasHeight(math.min(visibleCount, maxVisible))

    return searchAreaHeight + contentHeight
end

function Dropdown:_GetPopupParent(): Instance
    if self._window and self._window.GetPopupLayer then
        local ok, popupLayer = pcall(function()
            return self._window:GetPopupLayer()
        end)

        if ok and popupLayer then
            return popupLayer
        end
    end

    return self._frame
end

function Dropdown:_GetContentContainer(): ScrollingFrame?
    if self._window and self._window.GetContentContainer then
        local ok, contentContainer = pcall(function()
            return self._window:GetContentContainer()
        end)

        if ok and contentContainer then
            return contentContainer
        end
    end

    return nil
end

function Dropdown:_ShouldCloseForScrollInput(input: InputObject): boolean
    if input.UserInputType ~= Enum.UserInputType.MouseWheel then
        return false
    end
    if not self._expanded then
        return false
    end

    local point = Vector2.new(input.Position.X, input.Position.Y)
    return not IsPointInsideGui(self._optionsContainer, point)
        and not IsPointInsideGui(self._display, point)
end

function Dropdown:_GetPopupWidth(): number
    if self._inline and self._display and self._display.AbsoluteSize.X > 0 then
        return self._display.AbsoluteSize.X
    end
    return DropdownSizes.DisplayWidth or 135
end

function Dropdown:_UpdateOptionsLayout(visibleCount: number, popupHeight: number?)
    local width = self:_GetPopupWidth()
    local searchAreaHeight = self:_GetSearchAreaHeight()
    local resolvedPopupHeight = popupHeight or self:_GetPopupHeight(visibleCount)
    local scrollHeight = math.max(0, resolvedPopupHeight - searchAreaHeight)

    self._optionsContainer.Size = UDim2.new(0, width, 0, resolvedPopupHeight)
    self._optionsScroll.Position = UDim2.new(0, 0, 0, searchAreaHeight)
    self._optionsScroll.Size = UDim2.new(1, 0, 0, scrollHeight)
    self._optionsScroll.CanvasSize = UDim2.new(0, 0, 0, self:_GetOptionsCanvasHeight(visibleCount))

    if self._emptyState then
        self._emptyState.Position = UDim2.new(0, 0, 0, searchAreaHeight)
        self._emptyState.Size = UDim2.new(1, 0, 0, scrollHeight)
    end
end

function Dropdown:_PositionOptionsContainer(visibleCount: number)
    local popupParent = self:_GetPopupParent()
    if self._optionsContainer.Parent ~= popupParent then
        self._optionsContainer.Parent = popupParent
    end

    local margin = DropdownSizes.PopupMargin or 4
    local width = self:_GetPopupWidth()
    local desiredHeight = self:_GetPopupHeight(visibleCount)
    local parentPosition = popupParent.AbsolutePosition
    local parentSize = popupParent.AbsoluteSize
    local displayPosition = self._display.AbsolutePosition
    local displaySize = self._display.AbsoluteSize

    local relativeX = displayPosition.X - parentPosition.X
    local belowY = displayPosition.Y
        - parentPosition.Y
        + displaySize.Y
        - (DropdownSizes.PopupOverlap or 1)
    local aboveBottomY = displayPosition.Y - parentPosition.Y + (DropdownSizes.PopupOverlap or 1)
    local availableBelow = parentSize.Y - belowY - margin
    local availableAbove = aboveBottomY - margin
    local openUp = desiredHeight > availableBelow and availableAbove > availableBelow
    local availableHeight = math.max(0, if openUp then availableAbove else availableBelow)
    local resolvedHeight = math.min(desiredHeight, availableHeight)

    if resolvedHeight <= 0 then
        resolvedHeight = math.min(desiredHeight, parentSize.Y)
    end

    local maxX = math.max(margin, parentSize.X - width - margin)
    local relativeY = if openUp then aboveBottomY - resolvedHeight else belowY
    local maxY = math.max(margin, parentSize.Y - resolvedHeight - margin)

    self._popupOpenUp = openUp
    self._targetPopupPos =
        UDim2.new(0, math.clamp(relativeX, margin, maxX), 0, math.clamp(relativeY, margin, maxY))
    self._optionsContainer.Position = self._targetPopupPos
    self:_UpdateOptionsLayout(visibleCount, resolvedHeight)
end

function Dropdown:_CreateOptionsContainer()
    local totalHeight = self:_GetPopupHeight(#self._options)

    self._optionsContainer = Create.Instance("Frame", {
        Name = "OptionsContainer",
        BackgroundColor3 = Colors.Secondary,
        BackgroundTransparency = 0,
        Position = UDim2.new(
            1,
            -(DropdownSizes.DisplayRightOffset or 145),
            0,
            self._frame.AbsoluteSize.Y - (DropdownSizes.PopupOverlap or 1)
        ),
        BorderSizePixel = 0,
        Size = UDim2.new(0, DropdownSizes.DisplayWidth or 135, 0, totalHeight),
        Visible = false,
        ZIndex = POPUP_ZINDEX,
        ClipsDescendants = true,
        Parent = self:_GetPopupParent(),
    })

    Create.Corner(self._optionsContainer, Sizes.Corner.Large or 10)
    self._popupStroke = Create.Stroke(self._optionsContainer, Colors.Border, 0.15, 1, {
        BorderStrokePosition = Enum.BorderStrokePosition.Inner,
        LineJoinMode = Enum.LineJoinMode.Round,
    })
    Create.Shadow(self._optionsContainer, {
        Transparency = 0.35,
        BlurRadius = 14,
        Offset = UDim2.fromOffset(0, 6),
        ShowBehindParent = false,
    })
    self._popupScale = Create.Instance("UIScale", {
        Scale = 1,
        Parent = self._optionsContainer,
    })

    if self._searchEnabled then
        local searchAreaH = self:_GetSearchAreaHeight()
        self._searchContainer = Create.Instance("Frame", {
            Name = "Search",
            BackgroundTransparency = 1,
            Size = UDim2.new(1, 0, 0, searchAreaH),
            ZIndex = POPUP_ZINDEX + 1,
            Parent = self._optionsContainer,
        })

        local searchPill = Create.Instance("Frame", {
            Name = "SearchPill",
            BackgroundColor3 = Colors.Canvas or Colors.Background,
            BorderSizePixel = 0,
            Position = UDim2.new(0, 8, 0, 6),
            Size = UDim2.new(1, -16, 0, searchAreaH - 12),
            ZIndex = POPUP_ZINDEX + 1,
            Parent = self._searchContainer,
        })
        Create.Corner(searchPill, Sizes.Corner.Small or 6)
        local searchPillStroke = Create.Stroke(searchPill, Colors.Border, 0.2, 1)

        local searchIcon = Create.Instance("ImageLabel", {
            Name = "SearchIcon",
            ImageColor3 = Colors.TextDark,
            BackgroundTransparency = 1,
            Position = UDim2.new(0, 9, 0.5, -7),
            Size = UDim2.new(0, 14, 0, 14),
            ZIndex = POPUP_ZINDEX + 2,
            Parent = searchPill,
        })
        Create.ApplyIcon(searchIcon, nil, SEARCH_ICON)

        self._searchInput = Create.Instance("TextBox", {
            Name = "SearchInput",
            FontFace = Fonts.Regular,
            TextColor3 = Colors.Text,
            PlaceholderText = self._searchPlaceholder,
            PlaceholderColor3 = Colors.TextDark,
            Text = "",
            TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd,
            BackgroundTransparency = 1,
            ClearTextOnFocus = false,
            TextSize = Fonts.Size.Small,
            Position = UDim2.new(0, 29, 0, 0),
            Size = UDim2.new(1, -37, 1, 0),
            ZIndex = POPUP_ZINDEX + 2,
            Parent = searchPill,
        })

        self:Connect(self._searchInput.Focused, function()
            Tween.Create(searchPillStroke, { Color = Colors.AccentBorder or Colors.Accent }, "Fast")
            Tween.Create(searchIcon, { ImageColor3 = Colors.Text }, "Fast")
        end)

        self:Connect(self._searchInput.FocusLost, function()
            Tween.Create(searchPillStroke, { Color = Colors.Border }, "Fast")
            Tween.Create(searchIcon, { ImageColor3 = Colors.TextDark }, "Fast")
        end)

        self:Connect(self._searchInput:GetPropertyChangedSignal("Text"), function()
            self._searchText = self._searchInput.Text
            self:_PopulateOptions()
        end)

        Create.Instance("Frame", {
            Name = "SearchSeparator",
            BackgroundColor3 = Colors.Border,
            BackgroundTransparency = 0.2,
            BorderSizePixel = 0,
            Position = UDim2.new(0, 8, 1, -1),
            Size = UDim2.new(1, -16, 0, 1),
            ZIndex = POPUP_ZINDEX + 1,
            Parent = self._searchContainer,
        })
    end

    self._optionsScroll = Create.Instance("ScrollingFrame", {
        Name = "Scroll",
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Position = UDim2.new(0, 0, 0, self:_GetSearchAreaHeight()),
        Size = UDim2.new(1, 0, 1, -self:_GetSearchAreaHeight()),
        CanvasSize = UDim2.new(0, 0, 0, self:_GetOptionsCanvasHeight(#self._options)),
        ScrollBarThickness = 0,
        ScrollBarImageColor3 = Colors.Scrollbar,
        ScrollBarImageTransparency = 1,
        ZIndex = POPUP_ZINDEX + 1,
        Parent = self._optionsContainer,
    })

    Create.ListLayout(self._optionsScroll, 2)
    Create.Padding(self._optionsScroll, 5, 5, 6, 6)

    self._emptyState = Create.Instance("TextLabel", {
        Name = "EmptyState",
        FontFace = Fonts.Regular,
        TextColor3 = Colors.TextDark,
        Text = "Not found any",
        BackgroundTransparency = 1,
        TextSize = Fonts.Size.Small,
        TextXAlignment = Enum.TextXAlignment.Center,
        TextYAlignment = Enum.TextYAlignment.Center,
        Position = UDim2.new(0, 0, 0, self:_GetSearchAreaHeight()),
        Size = UDim2.new(1, 0, 1, -self:_GetSearchAreaHeight()),
        Visible = false,
        ZIndex = POPUP_ZINDEX + 2,
        Parent = self._optionsContainer,
    })

    self:_PopulateOptions()
end

function Dropdown:_PopulateOptions()
    for _, child in ipairs(self._optionsScroll:GetChildren()) do
        if child:IsA("TextButton") then
            child:Destroy()
        end
    end
    self._optionEntries = {}

    local filteredOptions = self:_GetFilteredOptions()
    local hasOptions = #filteredOptions > 0
    if self._expanded then
        self:_PositionOptionsContainer(#filteredOptions)
    else
        self:_UpdateOptionsLayout(#filteredOptions)
    end
    self._optionsScroll.Visible = hasOptions
    if self._emptyState then
        self._emptyState.Visible = not hasOptions
    end

    local animateEntries = self._animateEntries == true
    local currentToken = self._animToken

    for index, option in ipairs(filteredOptions) do
        local selected = self:_IsSelected(option)
        local optionIconAsset = (self._optionIcons and self._optionIcons[option])
            or self._defaultOptionIcon
        local optionBtn = Create.Instance("TextButton", {
            Name = "Option_" .. option,
            Text = CommonDefaults.EmptyText or "",
            AutoButtonColor = false,
            BackgroundColor3 = Colors.SurfaceElevated or Colors.Secondary,
            BackgroundTransparency = if selected then 0.08 else 1,
            BorderSizePixel = 0,
            Size = UDim2.new(1, 0, 0, DropdownSizes.OptionHeight or Sizes.Dropdown.OptionHeight),
            ZIndex = POPUP_ZINDEX + 1,
            Parent = self._optionsScroll,
        })
        Create.Corner(optionBtn, Sizes.Corner.Small or 6)

        local selectedIndicator = Create.Instance("Frame", {
            Name = "SelectedIndicator",
            BackgroundColor3 = Colors.Accent or Colors.Text,
            BorderSizePixel = 0,
            AnchorPoint = Vector2.new(0, 0.5),
            Position = UDim2.new(0, 5, 0.5, 0),
            Size = UDim2.new(0, 2.5, 0, if selected then 14 else 0),
            Visible = selected,
            ZIndex = POPUP_ZINDEX + 2,
            Parent = optionBtn,
        })
        Create.Corner(selectedIndicator, Sizes.Corner.Full or 100)

        local optionIcon = Create.Instance("ImageLabel", {
            Name = "OptionIcon",
            ImageColor3 = selected and (Colors.Accent or Colors.Text) or Colors.TextDark,
            ImageTransparency = if animateEntries then 0.7 else (if selected then 0 else 0.15),
            BackgroundTransparency = 1,
            AnchorPoint = Vector2.new(0, 0.5),
            Position = UDim2.new(0, DropdownSizes.OptionIconLeft or 12, 0.5, 0),
            Size = UDim2.new(
                0,
                DropdownSizes.OptionIconSize or 14,
                0,
                DropdownSizes.OptionIconSize or 14
            ),
            ScaleType = Enum.ScaleType.Fit,
            ZIndex = POPUP_ZINDEX + 2,
            Parent = optionBtn,
        })
        Create.ApplyIcon(optionIcon, optionIconAsset, OPTION_DEFAULT_ICON)

        local hasIcon = optionIcon.Visible
        local textLeft = if hasIcon then (DropdownSizes.OptionTextLeft or 34) else 14

        local optionText = Create.Instance("TextLabel", {
            Name = "OptionText",
            FontFace = if selected then Fonts.Medium else Fonts.Regular,
            TextColor3 = selected and Colors.Text or Colors.TextDark,
            TextTransparency = if animateEntries then 0.7 else 0,
            Text = option,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd,
            BackgroundTransparency = 1,
            TextSize = Fonts.Size.Small,
            Position = UDim2.new(0, textLeft, 0, 0),
            Size = UDim2.new(1, -(textLeft + (DropdownSizes.OptionTextRightPadding or 10)), 1, 0),
            ZIndex = POPUP_ZINDEX + 2,
            Parent = optionBtn,
        })

        table.insert(self._optionEntries, {
            Option = option,
            Indicator = selectedIndicator,
            Icon = optionIcon,
            Text = optionText,
        })

        if animateEntries then
            local delaySec = math.min(index - 1, 6) * 0.018
            local stagger = function()
                if self._animToken ~= currentToken or not optionBtn.Parent then
                    return
                end
                Tween.Create(optionText, { TextTransparency = 0 }, "Fast")
                if optionIcon.Visible then
                    Tween.Create(
                        optionIcon,
                        { ImageTransparency = if selected then 0 else 0.15 },
                        "Fast"
                    )
                end
            end
            if delaySec > 0 then
                task.delay(delaySec, stagger)
            else
                stagger()
            end
        end

        local function setHoverVisual(hovering: boolean)
            local backgroundTransparency = if hovering
                then (if selected then 0 else 0.42)
                else (if selected then 0.08 else 1)
            local textColor = if hovering or selected then Colors.Text else Colors.TextDark
            local iconColor = if selected
                then (Colors.Accent or Colors.Text)
                elseif hovering then Colors.Text
                else Colors.TextDark

            Tween.Create(optionBtn, { BackgroundTransparency = backgroundTransparency }, "Fast")
            Tween.Create(optionText, { TextColor3 = textColor }, "Fast")
            if optionIcon.Visible then
                Tween.Create(optionIcon, {
                    ImageColor3 = iconColor,
                    ImageTransparency = if hovering or selected then 0 else 0.15,
                }, "Fast")
            end
        end

        optionBtn.MouseEnter:Connect(function()
            setHoverVisual(true)
        end)

        optionBtn.MouseLeave:Connect(function()
            setHoverVisual(false)
        end)

        optionBtn.MouseButton1Click:Connect(function()
            if self._blocked then
                return
            end

            if self._multiSelect then
                local selectedIndex = table.find(self._selected, option)
                if selectedIndex then
                    table.remove(self._selected, selectedIndex)
                else
                    table.insert(self._selected, option)
                end
                self:_UpdateDisplay()
                self:_PopulateOptions()
                self._callback(self._selected)
            else
                self._selected = option
                self:_UpdateDisplay()
                self:_PopulateOptions()
                self._callback(self._selected)
                self:Close()
            end
        end)
    end
end

function Dropdown:_UpdateDisplay()
    self._selectedLabel.Text = self:_GetFormattedDisplayText()
end

function Dropdown:Open()
    if self._blocked then
        return
    end

    self._animToken += 1
    self._expanded = true
    self._animateEntries = true
    self:_PopulateOptions()
    self._animateEntries = false

    local slideDelta = if self._popupOpenUp then 7 else -7
    local targetPos = self._targetPopupPos or self._optionsContainer.Position
    self._optionsContainer.Position = UDim2.new(
        targetPos.X.Scale,
        targetPos.X.Offset,
        targetPos.Y.Scale,
        targetPos.Y.Offset + slideDelta
    )
    self._optionsContainer.BackgroundTransparency = 0.25
    if self._popupStroke then
        self._popupStroke.Transparency = 0.75
    end
    if self._popupScale then
        self._popupScale.Scale = 0.93
    end
    self._optionsContainer.Visible = true

    Tween.Create(
        self._optionsContainer,
        { Position = targetPos, BackgroundTransparency = 0 },
        "Normal",
        Enum.EasingStyle.Exponential,
        Enum.EasingDirection.Out
    )
    if self._popupStroke then
        Tween.Create(self._popupStroke, { Transparency = 0.15 }, "Normal")
    end
    if self._popupScale then
        Tween.Create(
            self._popupScale,
            { Scale = 1 },
            "Normal",
            Enum.EasingStyle.Back,
            Enum.EasingDirection.Out
        )
    end
    if self._stroke then
        Tween.Create(self._stroke, { Color = Colors.AccentBorder or Colors.Border }, "Fast")
    end
    Tween.Create(
        self._arrow,
        { Rotation = 180, ImageColor3 = Colors.Text },
        "Normal",
        Enum.EasingStyle.Back,
        Enum.EasingDirection.Out
    )
end

function Dropdown:Close()
    if not self._expanded and not self._optionsContainer.Visible then
        return
    end
    self._expanded = false
    self._animToken += 1
    local token = self._animToken

    local slideDelta = if self._popupOpenUp then 5 else -5
    local targetPos = self._targetPopupPos or self._optionsContainer.Position
    local exitPos = UDim2.new(
        targetPos.X.Scale,
        targetPos.X.Offset,
        targetPos.Y.Scale,
        targetPos.Y.Offset + slideDelta
    )

    Tween.Create(
        self._optionsContainer,
        { Position = exitPos, BackgroundTransparency = 1 },
        "Fast",
        Enum.EasingStyle.Quart,
        Enum.EasingDirection.Out
    )
    if self._popupStroke then
        Tween.Create(self._popupStroke, { Transparency = 1 }, "Fast")
    end

    if self._popupScale then
        local closeTween = Tween.Create(
            self._popupScale,
            { Scale = 0.94 },
            "Fast",
            Enum.EasingStyle.Quart,
            Enum.EasingDirection.Out
        )
        if closeTween then
            closeTween.Completed:Connect(function()
                if not self._expanded and self._animToken == token and self._optionsContainer then
                    self._optionsContainer.Visible = false
                    self._optionsContainer.BackgroundTransparency = 0
                    self._popupScale.Scale = 1
                end
            end)
        else
            self._optionsContainer.Visible = false
        end
    else
        self._optionsContainer.Visible = false
    end

    if self._stroke then
        Tween.Create(self._stroke, { Color = Colors.Border }, "Fast")
    end
    Tween.Create(
        self._arrow,
        { Rotation = 0, ImageColor3 = Colors.TextDark },
        "Fast",
        Enum.EasingStyle.Quart,
        Enum.EasingDirection.Out
    )
end

function Dropdown:SetValue(value: string | { string }, silent: boolean?)
    if self._multiSelect then
        if type(value) == "table" then
            self._selected = value
        end
    else
        self._selected = value
    end
    self:_UpdateDisplay()
    if self._optionsScroll then
        self:_PopulateOptions()
    end
    if not silent then
        self._callback(self._selected)
    end
end

function Dropdown:GetValue(): string | { string }
    return self._selected
end

function Dropdown:Refresh(options: { any }, optionIcons: { [string]: any }?)
    local normalizedOptions, normalizedIcons =
        NormalizeOptions(options, optionIcons or self._optionIcons)
    self._options = normalizedOptions
    self._optionIcons = normalizedIcons
    self:_PopulateOptions()
end

function Dropdown:Destroy()
    if self._optionsContainer then
        self._optionsContainer:Destroy()
        self._optionsContainer = nil
    end

    BaseComponent.Destroy(self)
end

return Dropdown
