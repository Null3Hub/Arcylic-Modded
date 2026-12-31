--[[
    AcrylicUI - Studio Bento Components

    Reusable dashboard stat cards, action cards, and progress/action item rows
    built on top of BaseComponent, Create, and Tween.
]]

local Create = require(script.Parent.Parent.Utils.Create)
local Device = require(script.Parent.Parent.Utils.Device)
local Tween = require(script.Parent.Parent.Utils.Tween)
local BaseComponent = require(script.Parent.Parent.Core.BaseComponent)
local Colors = require(script.Parent.Parent.Constants.Colors)
local Sizes = require(script.Parent.Parent.Constants.Sizes)
local Fonts = require(script.Parent.Parent.Constants.Fonts)
local Defaults = require(script.Parent.Parent.Constants.Defaults)

local Bento = {}

local CommonDefaults = Defaults.Components and Defaults.Components.Common or {}

function Bento.SectionHeader(parent: Instance, config)
    config = if type(config) == "table" then config else { Title = tostring(config or "Section") }
    local title = tostring(config.Title or config.Name or "Section")
    local actionText = config.ActionText
    local actionCallback = config.ActionCallback

    local header = BaseComponent.new(nil, {
        Parent = parent,
        Size = UDim2.new(1, 0, 0, 26),
        BackgroundTransparency = 1,
        Corner = false,
        Stroke = false,
        Blockable = false,
        Properties = {
            Name = "SectionHeaderRow",
        },
    })

    local titleLabel = Create.Instance("TextLabel", {
        Name = "Title",
        FontFace = Fonts.Bold,
        TextColor3 = Colors.Text,
        Text = title,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Center,
        BackgroundTransparency = 1,
        TextSize = 16,
        Position = UDim2.new(0, 2, 0, 0),
        Size = UDim2.new(1, -90, 1, 0),
        Parent = header._frame,
    })

    local actionBtn
    if actionText and actionText ~= "" then
        actionBtn = Create.Instance("TextButton", {
            Name = "ActionLink",
            FontFace = Fonts.Medium,
            TextColor3 = Colors.Link or Colors.Accent,
            Text = tostring(actionText),
            TextXAlignment = Enum.TextXAlignment.Right,
            BackgroundTransparency = 1,
            TextSize = 12,
            AnchorPoint = Vector2.new(1, 0.5),
            Position = UDim2.new(1, -2, 0.5, 0),
            Size = UDim2.new(0, 80, 1, 0),
            Parent = header._frame,
        })

        header:Connect(actionBtn.MouseEnter, function()
            Tween.Create(actionBtn, { TextTransparency = 0.25 }, "Fast")
        end)
        header:Connect(actionBtn.MouseLeave, function()
            Tween.Create(actionBtn, { TextTransparency = 0 }, "Fast")
        end)
        header:Connect(actionBtn.MouseButton1Click, function()
            if type(actionCallback) == "function" then
                actionCallback()
            end
        end)

        header:OnThemeChanged(function()
            actionBtn.TextColor3 = Colors.Link or Colors.Accent
        end)
    end

    function header:SetTitle(newTitle: string)
        titleLabel.Text = newTitle
    end

    return header
end

function Bento.CardRow(parent: Instance, window, config)
    config = config or {}
    local columns = math.max(1, config.Columns or 4)
    local gap = config.Gap or 10
    local height = config.Height or 128

    local row = BaseComponent.new(nil, {
        Parent = parent,
        Size = UDim2.new(1, 0, 0, height),
        BackgroundTransparency = 1,
        Corner = false,
        Stroke = false,
        Blockable = false,
        Window = window,
        Properties = {
            Name = "BentoCardRow",
        },
    })
    row._cards = {}

    local gapOffset = math.ceil((gap * (columns - 1)) / columns) + 1
    local grid = Create.GridLayout(
        row._frame,
        UDim2.new(1 / columns, -gapOffset, 1, 0),
        UDim2.new(0, gap, 0, gap)
    )
    grid.FillDirectionMaxCells = columns

    function row:StatCard(cardConfig)
        cardConfig = cardConfig or {}
        local card = BaseComponent.new(nil, {
            Parent = row._frame,
            Size = UDim2.new(1, 0, 1, 0),
            CornerRadius = Sizes.Corner.Card or 12,
            Blockable = false,
            Window = window,
            Properties = {
                Name = "StatCard",
            },
        })

        local badge = Create.Instance("Frame", {
            Name = "IconBadge",
            BackgroundColor3 = Colors.SurfaceElevated or Colors.Secondary,
            BackgroundTransparency = 0.05,
            BorderSizePixel = 0,
            Position = UDim2.new(0, 14, 0, 14),
            Size = UDim2.new(0, 34, 0, 34),
            Parent = card._frame,
        })
        Create.Corner(badge, Sizes.Corner.Full)
        Create.Stroke(badge, Colors.Border, 0.2, 1)

        local iconLabel = Create.Instance("ImageLabel", {
            Name = "Icon",
            BackgroundTransparency = 1,
            ImageColor3 = cardConfig.IconColor or Colors.Text,
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.new(0.5, 0, 0.5, 0),
            Size = UDim2.new(0, 16, 0, 16),
            Parent = badge,
        })
        Create.ApplyIcon(iconLabel, cardConfig.Icon)

        local valueLabel = Create.Instance("TextLabel", {
            Name = "Value",
            FontFace = Fonts.Bold,
            TextColor3 = Colors.Text,
            Text = tostring(cardConfig.Value or "0"),
            TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd,
            BackgroundTransparency = 1,
            TextSize = 20,
            Position = UDim2.new(0, 14, 1, -52),
            Size = UDim2.new(1, -28, 0, 24),
            Parent = card._frame,
        })

        local subtitleLabel = Create.Instance("TextLabel", {
            Name = "Subtitle",
            FontFace = Fonts.Light,
            TextColor3 = Colors.TextDark,
            Text = tostring(cardConfig.Subtitle or ""),
            TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd,
            BackgroundTransparency = 1,
            TextSize = 11,
            Position = UDim2.new(0, 14, 1, -26),
            Size = UDim2.new(1, -28, 0, 15),
            Parent = card._frame,
        })

        if type(cardConfig.Callback) == "function" then
            local click = Create.Instance("TextButton", {
                Name = "ClickArea",
                Text = CommonDefaults.EmptyText or "",
                BackgroundTransparency = 1,
                Size = UDim2.fromScale(1, 1),
                Parent = card._frame,
            })
            card:Connect(click.MouseButton1Click, cardConfig.Callback)
            local enter, leave = Create.HoverEffect(
                click,
                card._frame,
                CommonDefaults.HoverTransparency or 0.02,
                CommonDefaults.SurfaceTransparency or 0.08
            )
            table.insert(card._connections, enter)
            table.insert(card._connections, leave)
        end

        card.SetValue = function(_card, newValue: string)
            valueLabel.Text = tostring(newValue)
        end

        card.SetSubtitle = function(_card, newSubtitle: string)
            subtitleLabel.Text = tostring(newSubtitle)
        end

        card.SetIcon = function(_card, newIcon)
            Create.ApplyIcon(iconLabel, newIcon)
        end

        table.insert(row._cards, card)
        return card
    end

    function row:ActionCard(cardConfig)
        cardConfig = cardConfig or {}
        local card = BaseComponent.new(nil, {
            Parent = row._frame,
            Size = UDim2.new(1, 0, 1, 0),
            CornerRadius = Sizes.Corner.Card or 12,
            Blockable = false,
            Window = window,
            Properties = {
                Name = "ActionCard",
            },
        })

        local badge = Create.Instance("Frame", {
            Name = "ActionBadge",
            BackgroundColor3 = Colors.Text,
            BackgroundTransparency = 0,
            BorderSizePixel = 0,
            AnchorPoint = Vector2.new(0.5, 0),
            Position = UDim2.new(0.5, 0, 0, 14),
            Size = UDim2.new(0, 30, 0, 34),
            Parent = card._frame,
        })
        Create.Corner(badge, Sizes.Corner.Small or 6)

        local iconLabel = Create.Instance("ImageLabel", {
            Name = "Icon",
            BackgroundTransparency = 1,
            ImageColor3 = Colors.Background,
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.new(0.5, 0, 0.5, 0),
            Size = UDim2.new(0, 16, 0, 16),
            Parent = badge,
        })
        Create.ApplyIcon(iconLabel, cardConfig.Icon)

        local captionLabel = Create.Instance("TextLabel", {
            Name = "Caption",
            FontFace = Fonts.Medium,
            TextColor3 = Colors.TextFade,
            Text = tostring(cardConfig.Caption or ""),
            TextXAlignment = Enum.TextXAlignment.Center,
            TextTruncate = Enum.TextTruncate.AtEnd,
            BackgroundTransparency = 1,
            TextSize = 8,
            Position = UDim2.new(0, 8, 0, 52),
            Size = UDim2.new(1, -16, 0, 11),
            Parent = card._frame,
        })

        local titleLabel = Create.Instance("TextLabel", {
            Name = "Title",
            FontFace = Fonts.Regular,
            TextColor3 = Colors.Text,
            Text = tostring(cardConfig.Title or "Select item"),
            TextWrapped = true,
            TextXAlignment = Enum.TextXAlignment.Center,
            BackgroundTransparency = 1,
            TextSize = 10,
            Position = UDim2.new(0, 10, 0, 65),
            Size = UDim2.new(1, -20, 0, 26),
            Parent = card._frame,
        })

        local button = Create.Instance("TextButton", {
            Name = "ActionButton",
            FontFace = Fonts.Bold,
            TextColor3 = Colors.Background,
            BackgroundColor3 = Colors.Text,
            Text = tostring(cardConfig.ButtonText or "Browse"),
            TextSize = 11,
            BorderSizePixel = 0,
            AnchorPoint = Vector2.new(0.5, 1),
            Position = UDim2.new(0.5, 0, 1, -12),
            Size = UDim2.new(1, -26, 0, 24),
            Parent = card._frame,
        })
        Create.Corner(button, Sizes.Corner.Full)

        card:Connect(button.MouseEnter, function()
            Tween.Create(button, { BackgroundTransparency = 0.15 }, "Fast")
        end)
        card:Connect(button.MouseLeave, function()
            Tween.Create(button, { BackgroundTransparency = 0 }, "Fast")
        end)
        card:Connect(button.MouseButton1Click, function()
            if type(cardConfig.Callback) == "function" then
                cardConfig.Callback()
            end
        end)

        card.SetButtonText = function(_card, text: string)
            button.Text = tostring(text)
        end

        card.SetTitle = function(_card, text: string)
            titleLabel.Text = tostring(text)
        end

        card.SetCaption = function(_card, text: string)
            captionLabel.Text = tostring(text)
        end

        table.insert(row._cards, card)
        return card
    end

    local baseDestroy = row.Destroy
    row.Destroy = function(self)
        for _, card in ipairs(self._cards) do
            if card.Destroy then
                card:Destroy()
            end
        end
        table.clear(self._cards)
        baseDestroy(self)
    end

    return row
end

function Bento.ItemRow(parent: Instance, window, config)
    config = config or {}
    local actions = config.Actions or {}
    local actionTileWidth = 72
    local actionGap = 8
    local actionsTotalWidth = #actions > 0 and (#actions * (actionTileWidth + actionGap)) or 0

    local row = BaseComponent.new(nil, {
        Parent = parent,
        Size = UDim2.new(1, 0, 0, 70),
        BackgroundTransparency = 1,
        Corner = false,
        Stroke = false,
        Blockable = false,
        Window = window,
        Properties = {
            Name = "ItemRow",
        },
    })
    row._actionTiles = {}

    local mainCard = BaseComponent.new(nil, {
        Parent = row._frame,
        Size = UDim2.new(1, -actionsTotalWidth, 1, 0),
        CornerRadius = Sizes.Corner.Large or 10,
        Blockable = false,
        Window = window,
        Properties = {
            Name = "ItemCard",
        },
    })

    local thumbBox = Create.Instance("Frame", {
        Name = "ThumbnailBox",
        BackgroundColor3 = Colors.SurfaceElevated or Colors.Secondary,
        BackgroundTransparency = 0.05,
        BorderSizePixel = 0,
        AnchorPoint = Vector2.new(0, 0.5),
        Position = UDim2.new(0, 12, 0.5, 0),
        Size = UDim2.new(0, 50, 0, 50),
        ClipsDescendants = true,
        Parent = mainCard._frame,
    })
    Create.Corner(thumbBox, Sizes.Corner.Medium or 8)
    Create.Stroke(thumbBox, Colors.Border, 0.2, 1)

    local hasThumbnail = type(config.Thumbnail) == "string" and config.Thumbnail ~= ""
    local thumbIcon = Create.Instance("ImageLabel", {
        Name = "Thumbnail",
        BackgroundTransparency = 1,
        ImageColor3 = if hasThumbnail then Color3.new(1, 1, 1) else Colors.Text,
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.new(0.5, 0, 0.5, 0),
        Size = if hasThumbnail then UDim2.fromScale(1, 1) else UDim2.new(0, 22, 0, 22),
        ScaleType = if hasThumbnail then Enum.ScaleType.Crop else Enum.ScaleType.Fit,
        Parent = thumbBox,
    })
    Create.ApplyIcon(thumbIcon, if hasThumbnail then config.Thumbnail else config.Icon)

    local titleLabel = Create.Instance("TextLabel", {
        Name = "Title",
        FontFace = Fonts.Bold,
        TextColor3 = Colors.Text,
        Text = tostring(config.Title or "Item"),
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
        BackgroundTransparency = 1,
        TextSize = 12,
        Position = UDim2.new(0, 74, 0, 11),
        Size = UDim2.new(1, -112, 0, 17),
        Parent = mainCard._frame,
    })

    local metaRow = Create.Instance("Frame", {
        Name = "MetaRow",
        BackgroundTransparency = 1,
        Position = UDim2.new(0, 74, 0, 31),
        Size = UDim2.new(1, -88, 0, 18),
        Parent = mainCard._frame,
    })
    local metaLayout = Create.ListLayout(metaRow, 8, nil, Enum.FillDirection.Horizontal)
    metaLayout.VerticalAlignment = Enum.VerticalAlignment.Center

    local metaLabel = Create.Instance("TextLabel", {
        Name = "MetaText",
        FontFace = Fonts.Light,
        TextColor3 = Colors.TextDark,
        Text = tostring(config.Meta or ""),
        TextXAlignment = Enum.TextXAlignment.Left,
        BackgroundTransparency = 1,
        TextSize = 10,
        Size = UDim2.new(0, 0, 1, 0),
        AutomaticSize = Enum.AutomaticSize.X,
        LayoutOrder = 1,
        Parent = metaRow,
    })

    local badgeColor = config.BadgeColor or Colors.Success or Color3.fromRGB(76, 175, 80)
    local badgeFrame = Create.Instance("Frame", {
        Name = "StatusBadge",
        BackgroundColor3 = badgeColor,
        BorderSizePixel = 0,
        Size = UDim2.new(0, 0, 0, 16),
        AutomaticSize = Enum.AutomaticSize.X,
        Visible = config.Badge ~= nil and config.Badge ~= "",
        LayoutOrder = 2,
        Parent = metaRow,
    })
    Create.Corner(badgeFrame, Sizes.Corner.Full)
    Create.Padding(badgeFrame, 0, 0, 8, 8)

    local badgeLabel = Create.Instance("TextLabel", {
        Name = "BadgeText",
        FontFace = Fonts.Bold,
        TextColor3 = Colors.Text,
        Text = tostring(config.Badge or ""),
        BackgroundTransparency = 1,
        TextSize = 9,
        Size = UDim2.new(0, 0, 1, 0),
        AutomaticSize = Enum.AutomaticSize.X,
        Parent = badgeFrame,
    })

    local progress = math.clamp(tonumber(config.Progress) or 0, 0, 1)
    local progressTrack = Create.Instance("Frame", {
        Name = "ProgressTrack",
        BackgroundColor3 = Colors.SurfaceElevated or Colors.Background,
        BorderSizePixel = 0,
        Position = UDim2.new(0, 74, 1, -15),
        Size = UDim2.new(1, -124, 0, 4),
        Parent = mainCard._frame,
    })
    Create.Corner(progressTrack, Sizes.Corner.Full)

    local progressFill = Create.Instance("Frame", {
        Name = "ProgressFill",
        BackgroundColor3 = config.ProgressColor or Colors.Text,
        BorderSizePixel = 0,
        Size = UDim2.fromScale(progress, 1),
        Parent = progressTrack,
    })
    Create.Corner(progressFill, Sizes.Corner.Full)

    if config.BadgeColor == nil then
        mainCard:OnThemeChanged(function()
            badgeFrame.BackgroundColor3 = Colors.Success or Colors.Accent
        end)
    end

    local percentLabel = Create.Instance("TextLabel", {
        Name = "Percent",
        FontFace = Fonts.Medium,
        TextColor3 = Colors.TextDark,
        Text = tostring(math.floor(progress * 100 + 0.5)) .. "%",
        TextXAlignment = Enum.TextXAlignment.Right,
        BackgroundTransparency = 1,
        TextSize = 10,
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, -12, 1, -13),
        Size = UDim2.new(0, 38, 0, 14),
        Parent = mainCard._frame,
    })

    for index, actionConfig in ipairs(actions) do
        local rightOffset = (#actions - index) * (actionTileWidth + actionGap)
        local tile = BaseComponent.new(nil, {
            Parent = row._frame,
            Size = UDim2.new(0, actionTileWidth, 1, 0),
            CornerRadius = Sizes.Corner.Large or 10,
            Blockable = false,
            Window = window,
            Properties = {
                Name = "ActionTile_" .. tostring(index),
                AnchorPoint = Vector2.new(1, 0),
                Position = UDim2.new(1, -rightOffset, 0, 0),
            },
        })

        local tileIcon = Create.Instance("ImageLabel", {
            Name = "Icon",
            BackgroundTransparency = 1,
            ImageColor3 = Colors.Text,
            AnchorPoint = Vector2.new(0.5, 0),
            Position = UDim2.new(0.5, 0, 0, 16),
            Size = UDim2.new(0, 18, 0, 18),
            Parent = tile._frame,
        })
        Create.ApplyIcon(tileIcon, actionConfig.Icon)

        local tileLabel = Create.Instance("TextLabel", {
            Name = "Label",
            FontFace = Fonts.Regular,
            TextColor3 = Colors.Text,
            Text = tostring(actionConfig.Text or "Action"),
            TextXAlignment = Enum.TextXAlignment.Center,
            TextTruncate = Enum.TextTruncate.AtEnd,
            BackgroundTransparency = 1,
            TextSize = 10,
            Position = UDim2.new(0, 4, 0, 42),
            Size = UDim2.new(1, -8, 0, 16),
            Parent = tile._frame,
        })

        local click = Create.Instance("TextButton", {
            Name = "ClickArea",
            Text = CommonDefaults.EmptyText or "",
            BackgroundTransparency = 1,
            Size = UDim2.fromScale(1, 1),
            Parent = tile._frame,
        })

        tile:Connect(click.MouseButton1Click, function()
            if type(actionConfig.Callback) == "function" then
                actionConfig.Callback(row)
            end
        end)

        local enter, leave = Create.HoverEffect(
            click,
            tile._frame,
            CommonDefaults.HoverTransparency or 0.02,
            CommonDefaults.SurfaceTransparency or 0.08
        )
        table.insert(tile._connections, enter)
        table.insert(tile._connections, leave)

        tile._iconLabel = tileIcon
        tile._textLabel = tileLabel
        table.insert(row._actionTiles, tile)
    end

    function row:SetProgress(value: number, barColor: Color3?)
        local clamped = math.clamp(tonumber(value) or 0, 0, 1)
        Tween.Create(progressFill, { Size = UDim2.fromScale(clamped, 1) }, "Fast")
        if barColor then
            progressFill.BackgroundColor3 = barColor
        end
        percentLabel.Text = tostring(math.floor(clamped * 100 + 0.5)) .. "%"
    end

    function row:SetStatus(text: string?, color: Color3?)
        if text and text ~= "" then
            badgeLabel.Text = text
            if color then
                badgeFrame.BackgroundColor3 = color
            end
            badgeFrame.Visible = true
        else
            badgeFrame.Visible = false
        end
    end

    function row:SetTitle(text: string)
        titleLabel.Text = tostring(text)
    end

    function row:SetMeta(text: string)
        metaLabel.Text = tostring(text)
    end

    function row:UpdateAction(index: number, text: string?, icon: any?)
        local tile = self._actionTiles[index]
        if not tile then
            return
        end
        if text ~= nil then
            tile._textLabel.Text = tostring(text)
        end
        if icon ~= nil then
            Create.ApplyIcon(tile._iconLabel, icon)
        end
    end

    local baseDestroy = row.Destroy
    row.Destroy = function(self)
        mainCard:Destroy()
        for _, tile in ipairs(self._actionTiles) do
            tile:Destroy()
        end
        table.clear(self._actionTiles)
        baseDestroy(self)
    end

    return row
end

local ROW_ELEMENT_CREATORS = {
    Paragraph = function(container: Instance, methodConfig, _window)
        local Paragraph = require(script.Parent.Paragraph)
        return Paragraph.new(container, methodConfig)
    end,
    Toggle = function(container: Instance, methodConfig, window)
        local Toggle = require(script.Parent.Toggle)
        return Toggle.new(container, methodConfig, window)
    end,
    Checkbox = function(container: Instance, methodConfig, window)
        local Checkbox = require(script.Parent.Checkbox)
        return Checkbox.new(container, methodConfig, window)
    end,
    Slider = function(container: Instance, methodConfig, window)
        local Slider = require(script.Parent.Slider)
        return Slider.new(container, methodConfig, window)
    end,
    Dropdown = function(container: Instance, methodConfig, window)
        local Dropdown = require(script.Parent.Dropdown)
        return Dropdown.new(container, methodConfig, window)
    end,
    Keybind = function(container: Instance, methodConfig, window)
        local Keybind = require(script.Parent.Keybind)
        return Keybind.new(container, methodConfig, window)
    end,
    ColorPicker = function(container: Instance, methodConfig, window)
        local ColorPicker = require(script.Parent.ColorPicker)
        return ColorPicker.new(container, methodConfig, window)
    end,
    TextBox = function(container: Instance, methodConfig, window)
        local TextBox = require(script.Parent.TextBox)
        return TextBox.new(container, methodConfig, window)
    end,
    StatusCard = function(container: Instance, methodConfig, window)
        return Bento.StatusCard(container, window, methodConfig)
    end,
    TrackerCard = function(container: Instance, methodConfig, window)
        local TrackerCard = require(script.Parent.TrackerCard)
        return TrackerCard.new(container, methodConfig, window)
    end,
    CreateCardRow = function(container: Instance, methodConfig, window)
        return Bento.CardRow(container, window, methodConfig)
    end,
    ItemRow = function(container: Instance, methodConfig, window)
        return Bento.ItemRow(container, window, methodConfig)
    end,
    CreateSection = function(container: Instance, methodConfig, window)
        local ContentSection = require(script.Parent.ContentSection)
        return ContentSection.new({ _content = container, _window = window }, methodConfig)
    end,
    CreateRow = function(container: Instance, methodConfig, window)
        return Bento.Row(container, window, methodConfig)
    end,
}

function Bento.StatusCard(parent: Instance, window, config)
    config = config or {}
    local title = tostring(config.Title or config.Label or "Active Component:")
    local value = tostring(config.Value or config.Text or "Ready")
    local height = config.Height or 62
    local size = if config.Width
        then UDim2.new(0, config.Width, 0, height)
        else UDim2.new(1, 0, 0, height)

    local card = BaseComponent.new(nil, {
        Parent = parent,
        Size = size,
        BackgroundColor3 = Colors.Secondary,
        BackgroundTransparency = CommonDefaults.SurfaceTransparency or 0.22,
        CornerRadius = Sizes.Corner.Large or 10,
        StrokeColor = Colors.Border,
        StrokeTransparency = 0.2,
        Blockable = false,
        Window = window,
        Properties = {
            Name = "StatusCard",
        },
    })

    local titleLabel = Create.Instance("TextLabel", {
        Name = "Title",
        FontFace = Fonts.Regular,
        TextColor3 = Colors.TextDark,
        Text = title,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Center,
        TextTruncate = Enum.TextTruncate.AtEnd,
        BackgroundTransparency = 1,
        TextSize = 11,
        Position = UDim2.new(0, 12, 0, 10),
        Size = UDim2.new(1, -24, 0, 16),
        Parent = card._frame,
    })

    local valueLabel = Create.Instance("TextLabel", {
        Name = "Value",
        FontFace = Fonts.Bold,
        TextColor3 = config.ValueColor or Colors.Text,
        Text = value,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Center,
        TextTruncate = Enum.TextTruncate.AtEnd,
        BackgroundTransparency = 1,
        TextSize = 13,
        Position = UDim2.new(0, 12, 0, 29),
        Size = UDim2.new(1, -24, 0, 22),
        Parent = card._frame,
    })

    card.SetTitle = function(_self, newTitle: string)
        titleLabel.Text = tostring(newTitle)
    end

    card.SetValue = function(_self, newValue: string, color: Color3?)
        valueLabel.Text = tostring(newValue)
        valueLabel.TextTransparency = 0.45
        Tween.Create(valueLabel, { TextTransparency = 0 }, "Fast")
        if color then
            valueLabel.TextColor3 = color
        end
    end

    card.SetStatus = function(_self, newTitle: string?, newValue: string?, color: Color3?)
        if newTitle ~= nil then
            titleLabel.Text = tostring(newTitle)
        end
        if newValue ~= nil then
            valueLabel.Text = tostring(newValue)
            valueLabel.TextTransparency = 0.45
            Tween.Create(valueLabel, { TextTransparency = 0 }, "Fast")
        end
        if color then
            valueLabel.TextColor3 = color
        end
    end

    card:OnThemeChanged(function()
        card._frame.BackgroundColor3 = Colors.Secondary
        if card._stroke then
            card._stroke.Color = Colors.Border
        end
        titleLabel.TextColor3 = Colors.TextDark
        if config.ValueColor == nil then
            valueLabel.TextColor3 = Colors.Text
        end
    end)

    return card
end

function Bento.Row(parent: Instance, window, configOrWeights)
    local config = if type(configOrWeights) == "table" and configOrWeights.Weights ~= nil
        then configOrWeights
        else { Weights = configOrWeights }
    local rawWeights = if type(config.Weights) == "table" and #config.Weights > 0
        then config.Weights
        else { 0.5, 0.5 }
    local isSectionContext = Create.IsSectionRowParent(parent)
    local gap = config.Gap or (if isSectionContext then 6 else 10)
    local verticalSpacing = config.VerticalSpacing or (if isSectionContext then 2 else 8)
    local maxButtonsPerRow = 2

    local row = BaseComponent.new(nil, {
        Parent = parent,
        Size = UDim2.new(1, 0, 0, 0),
        BackgroundTransparency = 1,
        Corner = false,
        Stroke = false,
        Blockable = false,
        Window = window,
        Properties = {
            Name = "BentoRow",
            AutomaticSize = Enum.AutomaticSize.Y,
        },
    })

    Create.ListLayout(
        row._frame,
        verticalSpacing,
        Enum.SortOrder.LayoutOrder,
        Enum.FillDirection.Vertical
    )

    row._elements = {}
    row._slots = {}
    row._nextSlot = 1

    local nextOrder = 0
    local function nextLayoutOrder(): number
        nextOrder += 1
        return nextOrder
    end

    local activeButtonPair = nil

    local function syncPairVisibility(pairFrame: Frame, slots: { Frame })
        local anyVisible = false
        for _, slotFrame in ipairs(slots) do
            for _, child in ipairs(slotFrame:GetChildren()) do
                if child:IsA("GuiObject") and child.Visible then
                    anyVisible = true
                    break
                end
            end
            if anyVisible then
                break
            end
        end
        pairFrame.Visible = anyVisible
    end

    local function resolvePairWeights(firstIndex: number?, secondIndex: number?): (number, number)
        local i1 = firstIndex or 1
        local i2 = secondIndex or 2
        if i1 == i2 then
            i1 = 1
            i2 = 2
        end
        local w1 = math.max(tonumber(rawWeights[i1]) or 1, 0.01)
        local w2 = math.max(tonumber(rawWeights[i2]) or tonumber(rawWeights[1]) or 1, 0.01)
        local sum = w1 + w2
        return w1 / sum, w2 / sum
    end

    local function allocateButtonParent(slotIndex: number?): (Frame, (buttonObj: any) -> ())
        if activeButtonPair and activeButtonPair.count < maxButtonsPerRow then
            local pair = activeButtonPair
            local order1 = pair.firstSlotIndex or 1
            local order2 = slotIndex or 2
            if order1 == order2 then
                order1 = 1
                order2 = 2
            end

            local n1, n2 = resolvePairWeights(order1, order2)
            local gap1 = math.floor(n1 * gap + 0.5)
            local gap2 = gap - gap1

            pair.firstSlot.Size = UDim2.new(n1, -gap1, 0, 0)
            pair.firstSlot.LayoutOrder = order1

            local secondSlot = Create.Instance("Frame", {
                Name = "ButtonSlot_2",
                BackgroundTransparency = 1,
                Size = UDim2.new(n2, -gap2, 0, 0),
                AutomaticSize = Enum.AutomaticSize.Y,
                LayoutOrder = order2,
                Parent = pair.frame,
            })
            Create.ListLayout(secondSlot, 0)
            table.insert(pair.slots, secondSlot)
            pair.count += 1
            activeButtonPair = nil

            return secondSlot,
                function(buttonObj)
                    if buttonObj and buttonObj._frame then
                        row:Connect(buttonObj._frame:GetPropertyChangedSignal("Visible"), function()
                            syncPairVisibility(pair.frame, pair.slots)
                        end)
                    end
                    syncPairVisibility(pair.frame, pair.slots)
                end
        end

        local pairFrame = Create.Instance("Frame", {
            Name = "BentoButtonPair",
            BackgroundTransparency = 1,
            Size = UDim2.new(1, 0, 0, 0),
            AutomaticSize = Enum.AutomaticSize.Y,
            LayoutOrder = nextLayoutOrder(),
            Parent = row._frame,
        })
        local pairLayout = Create.ListLayout(
            pairFrame,
            gap,
            Enum.SortOrder.LayoutOrder,
            Enum.FillDirection.Horizontal
        )
        pairLayout.VerticalAlignment = Enum.VerticalAlignment.Top

        local firstSlot = Create.Instance("Frame", {
            Name = "ButtonSlot_1",
            BackgroundTransparency = 1,
            Size = UDim2.new(1, 0, 0, 0),
            AutomaticSize = Enum.AutomaticSize.Y,
            LayoutOrder = 1,
            Parent = pairFrame,
        })
        Create.ListLayout(firstSlot, 0)

        local pair = {
            frame = pairFrame,
            count = 1,
            firstSlot = firstSlot,
            firstSlotIndex = slotIndex,
            slots = { firstSlot },
        }
        activeButtonPair = pair

        return firstSlot,
            function(buttonObj)
                if buttonObj and buttonObj._frame then
                    row:Connect(buttonObj._frame:GetPropertyChangedSignal("Visible"), function()
                        syncPairVisibility(pair.frame, pair.slots)
                    end)
                end
                syncPairVisibility(pair.frame, pair.slots)
            end
    end

    local function placeFullWidthElement(factoryCall: () -> any)
        activeButtonPair = nil
        local order = nextLayoutOrder()
        local element = factoryCall()
        if element then
            table.insert(row._elements, element)
            if element._frame then
                element._frame.LayoutOrder = order
            end
        end
        return element
    end

    local slotCount = math.max(1, #rawWeights)
    for index = 1, slotCount do
        local slot = {
            _frame = row._frame,
            _elements = row._elements,
        }

        slot.Button = function(_self, methodConfig)
            local Button = require(script.Parent.Button)
            local buttonParent, onPlaced = allocateButtonParent(index)
            local buttonObj = Button.new(buttonParent, methodConfig, window)
            table.insert(row._elements, buttonObj)
            onPlaced(buttonObj)
            return buttonObj
        end

        for methodName, creator in pairs(ROW_ELEMENT_CREATORS) do
            slot[methodName] = function(_self, methodConfig)
                return placeFullWidthElement(function()
                    return creator(row._frame, methodConfig, window)
                end)
            end
        end

        slot.CreateColumns = function(_self, methodConfig)
            local nestedRow = placeFullWidthElement(function()
                return Bento.Row(row._frame, window, methodConfig)
            end)
            return nestedRow, table.unpack(nestedRow._slots)
        end

        table.insert(row._slots, slot)
    end

    local function nextSlot()
        local slot = row._slots[row._nextSlot] or row._slots[#row._slots]
        if row._nextSlot < #row._slots then
            row._nextSlot += 1
        end
        return slot
    end

    for _, methodName in ipairs({
        "Paragraph",
        "Button",
        "Toggle",
        "Checkbox",
        "Slider",
        "Dropdown",
        "Keybind",
        "ColorPicker",
        "TextBox",
        "StatusCard",
        "TrackerCard",
        "CreateCardRow",
        "ItemRow",
        "CreateSection",
        "CreateRow",
    }) do
        row[methodName] = function(_self, methodConfig)
            if methodName == "Button" then
                local slot = row._slots[1]
                return slot:Button(methodConfig)
            end
            local slot = nextSlot()
            return slot[methodName](slot, methodConfig)
        end
    end

    row.GetSlot = function(_self, index: number)
        return row._slots[index]
    end

    row.GetSlots = function(_self)
        return row._slots
    end

    row.GetColumns = function(_self)
        return table.unpack(row._slots)
    end

    local baseDestroy = row.Destroy
    row.Destroy = function(_self)
        for _, element in ipairs(row._elements) do
            if element and element.Destroy then
                element:Destroy()
            end
        end
        table.clear(row._elements)
        baseDestroy(row)
    end

    return row
end

function Bento.Columns(parent: Instance, window, configOrWeights)
    local row = Bento.Row(parent, window, configOrWeights)
    return row, table.unpack(row._slots)
end

function Bento.SectionGrid(parent: Instance, window, config)
    config = config or {}
    local gridSizes = Sizes.SectionGrid or {}
    local collapseThreshold = config.CollapseWidth or gridSizes.CollapseWidth or 460
    local wideThreshold = config.WideThreshold or gridSizes.WideThreshold or 600

    local gridFrame = Create.Instance("Frame", {
        Name = "SectionGrid",
        BackgroundTransparency = 1,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        LayoutOrder = config.LayoutOrder or 2,
        Parent = parent,
    })

    local gridLayout = Create.ListLayout(
        gridFrame,
        gridSizes.ColumnGap or 12,
        Enum.SortOrder.LayoutOrder,
        Enum.FillDirection.Horizontal
    )
    gridLayout.VerticalAlignment = Enum.VerticalAlignment.Top

    local leftCol = Create.Instance("Frame", {
        Name = "LeftColumn",
        BackgroundTransparency = 1,
        Size = UDim2.new(0.5, -6, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        LayoutOrder = 1,
        Parent = gridFrame,
    })
    local leftLayout = Create.ListLayout(leftCol, gridSizes.RowGap or 12)

    local rightCol = Create.Instance("Frame", {
        Name = "RightColumn",
        BackgroundTransparency = 1,
        Size = UDim2.new(0.5, -6, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        LayoutOrder = 2,
        Parent = gridFrame,
    })
    local rightLayout = Create.ListLayout(rightCol, gridSizes.RowGap or 12)

    local grid = {
        _frame = gridFrame,
        _leftColumn = leftCol,
        _rightColumn = rightCol,
        _entries = {},
        _connections = {},
        _isSingleColumn = false,
        _window = window,
    }

    local function isSectionVisible(entry): boolean
        local sec = entry and entry.section
        return sec ~= nil and sec._frame ~= nil and sec._frame.Parent ~= nil and sec._frame.Visible
    end

    local function reflow()
        if not gridFrame or not gridFrame.Parent then
            return
        end

        local effectiveScale = math.max(0.1, Create.GetEffectiveScale(gridFrame))
        local absW = gridFrame.AbsoluteSize.X
        local logicalW = if absW > 0 then (absW / effectiveScale) else 620
        local viewportW = Device.GetViewportSize().X
        local isSingle = logicalW < collapseThreshold
            or (viewportW < 520 and absW > 0 and absW < collapseThreshold)

        local isWide = logicalW >= wideThreshold
        local colGap = if isSingle
            then 0
            elseif isWide then (gridSizes.ColumnGap or 12)
            else (gridSizes.CompactColumnGap or 8)
        local rowGap = if isSingle
            then (if logicalW < 360 then 8 else 10)
            elseif isWide then (gridSizes.RowGap or 12)
            else (gridSizes.CompactRowGap or 8)

        grid._isSingleColumn = isSingle
        leftLayout.Padding = UDim.new(0, rowGap)
        rightLayout.Padding = UDim.new(0, rowGap)

        if isSingle then
            gridLayout.Padding = UDim.new(0, 0)
            rightCol.Visible = false
            leftCol.Size = UDim2.new(1, 0, 0, 0)
            for _, entry in ipairs(grid._entries) do
                if entry.section and entry.section._frame then
                    entry.section._frame.Parent = leftCol
                    entry.section._frame.LayoutOrder = entry.order
                end
            end
            return
        end

        -- 2-Column balanced masonry distribution (explicit Left/Right or alternating shortest)
        local leftWeight = 0
        local rightWeight = 0
        local rightVisibleCount = 0

        for _, entry in ipairs(grid._entries) do
            local secFrame = entry.section and entry.section._frame
            if secFrame then
                local visible = isSectionVisible(entry)
                local targetCol
                if entry.columnPref == "Left" then
                    targetCol = leftCol
                elseif entry.columnPref == "Right" then
                    targetCol = rightCol
                else
                    targetCol = if leftWeight <= rightWeight then leftCol else rightCol
                end

                secFrame.Parent = targetCol
                secFrame.LayoutOrder = entry.order

                if visible then
                    local estWeight = math.max(1, #(entry.section._elements or {})) + 1
                    if targetCol == leftCol then
                        leftWeight += estWeight
                    else
                        rightWeight += estWeight
                        rightVisibleCount += 1
                    end
                end
            end
        end

        if rightVisibleCount == 0 then
            gridLayout.Padding = UDim.new(0, 0)
            rightCol.Visible = false
            leftCol.Size = UDim2.new(1, 0, 0, 0)
        else
            gridLayout.Padding = UDim.new(0, colGap)
            rightCol.Visible = true
            local leftHalfGap = math.floor(colGap / 2)
            local rightHalfGap = colGap - leftHalfGap
            leftCol.Size = UDim2.new(0.5, -leftHalfGap, 0, 0)
            rightCol.Size = UDim2.new(0.5, -rightHalfGap, 0, 0)
        end
    end

    function grid:GetAttachTarget(): Frame
        return leftCol
    end

    function grid:IsSingleColumn(): boolean
        return self._isSingleColumn
    end

    function grid:Reflow()
        reflow()
    end

    function grid:RegisterSection(section, sectionConfig)
        local pref = "Auto"
        if type(sectionConfig) == "table" then
            if sectionConfig.Column == 1 or sectionConfig.Side == "Left" then
                pref = "Left"
            elseif sectionConfig.Column == 2 or sectionConfig.Side == "Right" then
                pref = "Right"
            end
        end

        table.insert(self._entries, {
            section = section,
            order = #self._entries + 1,
            columnPref = pref,
        })

        if section and section._frame then
            table.insert(
                self._connections,
                section._frame:GetPropertyChangedSignal("Visible"):Connect(function()
                    task.defer(reflow)
                end)
            )
        end
        if section and section._container then
            table.insert(
                self._connections,
                section._container:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
                    task.defer(reflow)
                end)
            )
        end

        reflow()
    end

    table.insert(
        grid._connections,
        gridFrame:GetPropertyChangedSignal("AbsoluteSize"):Connect(reflow)
    )

    function grid:Destroy()
        for _, conn in ipairs(self._connections) do
            conn:Disconnect()
        end
        table.clear(self._connections)
        table.clear(self._entries)
        if self._frame then
            self._frame:Destroy()
            self._frame = nil
        end
    end

    task.defer(reflow)
    return grid
end

return Bento
