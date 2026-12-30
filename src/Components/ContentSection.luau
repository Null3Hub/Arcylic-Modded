local Create = require(script.Parent.Parent.Utils.Create)
local Services = require(script.Parent.Parent.Utils.Services)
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

local ContentSection = {}
ContentSection.__index = ContentSection
setmetatable(ContentSection, { __index = BaseComponent })

local ComponentDefaults = Defaults.Components or {}
local ConfigUIDefaults = ComponentDefaults.ConfigUI or {}
local ConfigDefaults = Defaults.Config or {}
local MessageDefaults = Defaults.Messages or {}
local NotificationDefaults = Defaults.Notification or {}
local ComponentIcons = Icons.Components or {}
local NotificationIcons = Icons.Notification or {}

local function escapeRichText(str: string): string
    return (str:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;"))
end

local function formatSectionTitle(prefix: string?, title: string): (string, boolean)
    local dimColor = Colors.TextDark or Color3.fromRGB(115, 115, 115)
    local colorTag = string.format(
        "rgb(%d,%d,%d)",
        math.round(dimColor.R * 255),
        math.round(dimColor.G * 255),
        math.round(dimColor.B * 255)
    )

    if prefix and prefix ~= "" then
        return string.format(
            '<font color="%s">%s</font> %s',
            colorTag,
            escapeRichText(tostring(prefix)),
            escapeRichText(title)
        ),
            true
    end

    local matchedPrefix, rest = title:match("^(SECTION%s+[^:]+:)%s*(.+)$")
    if matchedPrefix and rest then
        return string.format(
            '<font color="%s">%s</font> %s',
            colorTag,
            escapeRichText(matchedPrefix),
            escapeRichText(rest)
        ),
            true
    end

    return title, false
end

function ContentSection.new(tab, config)
    local sectionConfig = if type(config) == "table" then config else { Title = config }
    local title = tostring(sectionConfig.Title or sectionConfig.Name or "Section")
    local formattedTitle, usesRichText = formatSectionTitle(sectionConfig.Prefix, title)
    local description = Create.GetDescription(sectionConfig)
    local hasDescription = description ~= nil
    local actionText = sectionConfig.ActionText
    local actionCallback = sectionConfig.ActionCallback
    local headerHeight = if hasDescription then 46 else 34

    local sectionGrid = tab._sectionGrid
    if not sectionGrid and type(tab._EnsureSectionGrid) == "function" then
        sectionGrid = tab:_EnsureSectionGrid()
    end
    local targetParent = if sectionGrid and type(sectionGrid.GetAttachTarget) == "function"
        then sectionGrid:GetAttachTarget()
        else (tab._body or tab._content)

    local self = BaseComponent.new(ContentSection, {
        Parent = targetParent,
        Size = UDim2.new(1, 0, 0, 0),
        BackgroundColor3 = Colors.Background,
        BackgroundTransparency = 0.02,
        Corner = true,
        CornerRadius = Sizes.Corner.Large or 12,
        StrokeColor = Colors.Border,
        StrokeTransparency = 0.18,
        Shadow = {
            Transparency = 0.48,
            BlurRadius = 10,
            Offset = UDim2.fromOffset(0, 3),
            ShowBehindParent = false,
        },
        Blockable = false,
        SectionRow = false,
        Window = tab._window,
        Properties = {
            AutomaticSize = Enum.AutomaticSize.Y,
            ClipsDescendants = false,
        },
    })

    if self._stroke then
        self._stroke.BorderStrokePosition = Enum.BorderStrokePosition.Inner
        self._stroke.LineJoinMode = Enum.LineJoinMode.Round
    end

    self._tab = tab
    self._window = tab._window
    self._title = title
    self._sectionConfig = sectionConfig
    self._elements = {}
    Create.ListLayout(self._frame, 0)

    self._header = Create.Instance("Frame", {
        Name = "Header",
        BackgroundTransparency = 1,
        Size = UDim2.new(1, 0, 0, headerHeight),
        LayoutOrder = 0,
        Parent = self._frame,
    })

    self._icon = Create.Instance("ImageLabel", {
        Name = "Icon",
        BackgroundTransparency = 1,
        ImageColor3 = Colors.Accent,
        Position = UDim2.fromOffset(12, 10),
        Size = UDim2.fromOffset(14, 14),
        ScaleType = Enum.ScaleType.Fit,
        Parent = self._header,
    })
    Create.ApplyIcon(
        self._icon,
        sectionConfig.Icon,
        ComponentIcons.Tab or ComponentIcons.Button or "rbxassetid://10734898355"
    )

    local rightLabelInset = if actionText and actionText ~= "" then 116 else 44
    self._label = Create.Instance("TextLabel", {
        Name = "Title",
        FontFace = Fonts.Bold,
        TextColor3 = Colors.Text,
        Text = formattedTitle,
        RichText = usesRichText,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
        BackgroundTransparency = 1,
        TextSize = 13,
        Position = UDim2.fromOffset(32, 8),
        Size = UDim2.new(1, -rightLabelInset, 0, 18),
        Parent = self._header,
    })

    local fitTitleConn = Create.FitLabelText(self._label, 13, 10)
    if fitTitleConn then
        table.insert(self._connections, fitTitleConn)
    end

    if actionText and actionText ~= "" then
        local actionBtn = Create.Instance("TextButton", {
            Name = "ActionLink",
            FontFace = Fonts.Medium,
            TextColor3 = Colors.Link or Colors.Accent,
            Text = tostring(actionText),
            TextXAlignment = Enum.TextXAlignment.Right,
            BackgroundTransparency = 1,
            TextSize = 11,
            AnchorPoint = Vector2.new(1, 0),
            Position = UDim2.new(1, -12, 0, 7),
            Size = UDim2.new(0, 76, 0, 20),
            Parent = self._header,
        })
        self:Connect(actionBtn.MouseButton1Click, function()
            if type(actionCallback) == "function" then
                actionCallback()
            end
        end)

        self:OnThemeChanged(function()
            actionBtn.TextColor3 = Colors.Link or Colors.Accent
        end)
    end

    self._description = Create.Instance("TextLabel", {
        Name = "Description",
        FontFace = Fonts.Light,
        TextColor3 = Colors.TextDark,
        Text = description or "",
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
        BackgroundTransparency = 1,
        TextSize = Fonts.Size.Tiny,
        Position = UDim2.fromOffset(32, 26),
        Size = UDim2.new(1, -44, 0, Sizes.Component.DescriptionHeight or 14),
        Visible = hasDescription,
        Parent = self._header,
    })

    self._separator = Create.Instance("Frame", {
        Name = "Separator",
        BackgroundColor3 = Colors.Border,
        BackgroundTransparency = 0.25,
        BorderSizePixel = 0,
        Size = UDim2.new(1, 0, 0, 1),
        Visible = true,
        LayoutOrder = 1,
        Parent = self._frame,
    })

    self._container = Create.Instance("Frame", {
        Name = "Elements",
        BackgroundTransparency = 1,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        LayoutOrder = 2,
        Parent = self._frame,
    })
    self._container:SetAttribute("SectionCardBody", true)

    Create.Padding(self._container, 4, 6, 6, 6)
    Create.ListLayout(self._container, 2)

    if sectionGrid and type(sectionGrid.RegisterSection) == "function" then
        sectionGrid:RegisterSection(self, sectionConfig)
    end

    self:OnThemeChanged(function()
        self._frame.BackgroundColor3 = Colors.Background
        if self._stroke then
            self._stroke.Color = Colors.Border
        end
        self._icon.ImageColor3 = Colors.Accent
        local updatedText, updatedRich = formatSectionTitle(sectionConfig.Prefix, title)
        self._label.RichText = updatedRich
        self._label.Text = updatedText
        self._label.TextColor3 = Colors.Text
        self._description.TextColor3 = Colors.TextDark
        self._separator.BackgroundColor3 = Colors.Border
    end)

    return self
end

function ContentSection:_AddElement(element)
    table.insert(self._elements, element)
    return element
end

function ContentSection:Paragraph(config)
    local Paragraph = require(script.Parent.Paragraph)
    return self:_AddElement(Paragraph.new(self._container, config))
end

function ContentSection:Button(config)
    return self:_AddElement(Button.new(self._container, config, self._window))
end

function ContentSection:Toggle(config)
    return self:_AddElement(Toggle.new(self._container, config, self._window))
end

function ContentSection:Checkbox(config)
    return self:_AddElement(Checkbox.new(self._container, config, self._window))
end

function ContentSection:Slider(config)
    return self:_AddElement(Slider.new(self._container, config, self._window))
end

function ContentSection:Dropdown(config)
    return self:_AddElement(Dropdown.new(self._container, config, self._window))
end

function ContentSection:Keybind(config)
    local Keybind = require(script.Parent.Keybind)
    return self:_AddElement(Keybind.new(self._container, config, self._window))
end

function ContentSection:ColorPicker(config)
    local ColorPicker = require(script.Parent.ColorPicker)
    return self:_AddElement(ColorPicker.new(self._container, config, self._window))
end

function ContentSection:TextBox(config)
    return self:_AddElement(TextBox.new(self._container, config, self._window))
end

function ContentSection:Image(config)
    return self:_AddElement(Image.new(self._container, config))
end

function ContentSection:CreateCardRow(config)
    return self:_AddElement(Bento.CardRow(self._container, self._window, config))
end

function ContentSection:ItemRow(config)
    return self:_AddElement(Bento.ItemRow(self._container, self._window, config))
end

function ContentSection:CreateRow(config)
    return self:_AddElement(Bento.Row(self._container, self._window, config))
end

function ContentSection:CreateColumns(config)
    return Bento.Columns(self._container, self._window, config)
end

function ContentSection:StatusCard(config)
    return self:_AddElement(Bento.StatusCard(self._container, self._window, config))
end

function ContentSection:TrackerCard(config)
    local TrackerCard = require(script.Parent.TrackerCard)
    return self:_AddElement(TrackerCard.new(self._container, config, self._window))
end

function ContentSection:CreateConfigSection()
    local function getConfigOptions()
        local configs = self._window:GetConfigs()
        if #configs == 0 then
            return { ConfigDefaults.DefaultName or "default" }
        end
        return configs
    end

    local configNameBox = self:TextBox({
        Name = ConfigUIDefaults.ConfigName or "Config Name",
        Default = self._window._currentConfig,
        Placeholder = ConfigUIDefaults.ConfigPlaceholder or "Enter config name...",
        Callback = function(text)
            self._window._currentConfig = text
        end,
    })

    local configDropdown
    configDropdown = self:Dropdown({
        Name = ConfigUIDefaults.SelectConfig or "Select Config",
        Options = getConfigOptions(),
        Default = self._window._currentConfig,
        Callback = function(selected)
            if type(selected) == "string" then
                configNameBox:SetText(selected)
                self._window._currentConfig = selected
            end
        end,
    })

    self:Button({
        Name = ConfigUIDefaults.SaveConfig or "Save Config",
        Callback = function()
            local configName = configNameBox:GetText()
            if configName ~= "" and self._window:SaveConfig(configName) then
                configDropdown:Refresh(getConfigOptions())
            end
        end,
    })

    self:Button({
        Name = ConfigUIDefaults.LoadConfig or "Load Config",
        Callback = function()
            local configName = configNameBox:GetText()
            if configName ~= "" then
                self._window:LoadConfig(configName)
            end
        end,
    })

    self:Button({
        Name = ConfigUIDefaults.DeleteConfig or "Delete Config",
        Callback = function()
            local configName = configNameBox:GetText()
            if configName ~= "" and self._window:DeleteConfig(configName) then
                configDropdown:Refresh(getConfigOptions())
            end
        end,
    })

    self:Button({
        Name = ConfigUIDefaults.RefreshConfigs or "Refresh Configs",
        Callback = function()
            configDropdown:Refresh(getConfigOptions())
            self._window:Notify({
                Title = MessageDefaults.ConfigsRefreshedTitle or "Configs Refreshed",
                Description = MessageDefaults.ConfigsRefreshedDescription or "Config list updated",
                Duration = NotificationDefaults.SuccessDuration or 2,
                Icon = NotificationIcons.Config
                    or ComponentIcons.Config
                    or "rbxassetid://10723356507",
            })
        end,
    })

    self:Toggle({
        Name = ConfigUIDefaults.AutoSave or "Auto Save",
        Default = false,
        Callback = function(enabled)
            self._window:SetAutoSave(enabled)
        end,
    })

    local autoLoadToggle = self:Toggle({
        Name = ConfigUIDefaults.AutoLoad or "Auto Load",
        Default = self._window:GetAutoLoad(),
        Callback = function(enabled)
            if not self._window:SetAutoLoad(enabled) then
                autoLoadToggle:SetValue(not enabled, true)
            end
        end,
    })

    return {
        RefreshConfigs = function()
            configDropdown:Refresh(getConfigOptions())
        end,
    }
end

function ContentSection:CreateSabotageSection()
    local localPlayer = Services.Players.LocalPlayer
    local displayName = "Player"
    if localPlayer then
        displayName = localPlayer.DisplayName
        if displayName == "" then
            displayName = localPlayer.Name
        end
    end

    local welcomeText = "Welcome to Sabotage, " .. displayName

    local row = Create.Instance("Frame", {
        Name = "SabotageContentRow",
        BackgroundTransparency = 1,
        Parent = self._container,
        Size = UDim2.new(1, 0, 0, 72),
    })
    Create.ListLayout(row, 8, nil, Enum.FillDirection.Horizontal)

    local avatarFrame = BaseComponent.new(nil, {
        Parent = row,
        Size = UDim2.new(0, 74, 0, 72),
        Window = self._window,
        Properties = {
            Name = "SabotageAvatarFrame",
            LayoutOrder = 1,
        },
    })

    local avatar = Create.Instance("ImageLabel", {
        Name = "SabotageAvatar",
        BackgroundTransparency = 1,
        Image = "",
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.new(0.5, 0, 0.5, 1),
        Size = UDim2.new(0, 60, 0, 60),
        Parent = avatarFrame._frame,
    })
    Create.Instance("UICorner", {
        CornerRadius = UDim.new(0, 5),
        Parent = avatar,
    })

    if localPlayer then
        task.spawn(function()
            local ok, thumbnail = pcall(function()
                return Services.Players:GetUserThumbnailAsync(
                    localPlayer.UserId,
                    Enum.ThumbnailType.HeadShot,
                    Enum.ThumbnailSize.Size48x48
                )
            end)
            if ok and avatar.Parent then
                avatar.Image = thumbnail
            end
        end)
    end

    local welcomeFrame = BaseComponent.new(nil, {
        Parent = row,
        Size = UDim2.new(1, -82, 0, 72),
        Window = self._window,
        Properties = {
            Name = "SabotageWelcomeFrame",
            LayoutOrder = 2,
        },
    })

    local welcomeLabel = Create.Instance("TextLabel", {
        Name = "SabotageWelcomeText",
        FontFace = Fonts.Bold,
        TextColor3 = Colors.Text,
        Text = "",
        TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Center,
        TextTruncate = Enum.TextTruncate.AtEnd,
        BackgroundTransparency = 1,
        TextSize = Fonts.Size.Section,
        AnchorPoint = Vector2.new(0, 0.5),
        Position = UDim2.new(0, 10, 0.5, 0),
        Size = UDim2.new(1, -20, 0, 20),
        Parent = welcomeFrame._frame,
    })

    local dateLabel = Create.Instance("TextLabel", {
        Name = "SabotageDateText",
        FontFace = Fonts.Regular,
        TextColor3 = Colors.TextDark,
        Text = os.date("%d/%m/%Y"),
        TextXAlignment = Enum.TextXAlignment.Right,
        TextYAlignment = Enum.TextYAlignment.Center,
        BackgroundTransparency = 1,
        TextSize = Fonts.Size.Small,
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, -60, 1, -16),
        Size = UDim2.new(0, 74, 0, 20),
        Parent = welcomeFrame._frame,
    })

    Create.Instance("Frame", {
        Name = "SabotageDateClockSeparator",
        BackgroundColor3 = Colors.Border,
        BackgroundTransparency = 0.35,
        BorderSizePixel = 0,
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, -55, 1, -16),
        Size = UDim2.new(0, 1, 0, 12),
        Parent = welcomeFrame._frame,
    })

    local clockLabel = Create.Instance("TextLabel", {
        Name = "SabotageClockText",
        FontFace = Fonts.Regular,
        TextColor3 = Colors.TextDark,
        Text = os.date("%H:%M:%S"),
        TextXAlignment = Enum.TextXAlignment.Right,
        TextYAlignment = Enum.TextYAlignment.Center,
        BackgroundTransparency = 1,
        TextSize = Fonts.Size.Small,
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, -5, 1, -16),
        Size = UDim2.new(0, 50, 0, 20),
        Parent = welcomeFrame._frame,
    })

    task.spawn(function()
        for i = 1, #welcomeText do
            if not welcomeLabel.Parent then
                return
            end
            welcomeLabel.Text = string.sub(welcomeText, 1, i)
            task.wait(0.035)
        end
    end)

    task.spawn(function()
        while clockLabel.Parent do
            dateLabel.Text = os.date("%d/%m/%Y")
            clockLabel.Text = os.date("%H:%M:%S")
            task.wait(1)
        end
    end)

    self:_AddElement(avatarFrame)
    self:_AddElement(welcomeFrame)
    return row
end

function ContentSection:Destroy()
    for _, element in ipairs(self._elements) do
        if element.Destroy then
            element:Destroy()
        end
    end
    table.clear(self._elements)

    BaseComponent.Destroy(self)
end

return ContentSection
