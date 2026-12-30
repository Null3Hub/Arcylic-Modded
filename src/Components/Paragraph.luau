local Create = require(script.Parent.Parent.Utils.Create)
local Colors = require(script.Parent.Parent.Constants.Colors)
local Sizes = require(script.Parent.Parent.Constants.Sizes)
local Fonts = require(script.Parent.Parent.Constants.Fonts)
local Defaults = require(script.Parent.Parent.Constants.Defaults)
local Icons = require(script.Parent.Parent.Constants.Icons)
local BaseComponent = require(script.Parent.Parent.Core.BaseComponent)

local Paragraph = {}
Paragraph.__index = Paragraph
setmetatable(Paragraph, { __index = BaseComponent })
local ComponentDefaults = Defaults.Components or {}
local ParagraphDefaults = ComponentDefaults.Paragraph or {}

function Paragraph.new(parent: Instance, config)
    local self = BaseComponent.new(Paragraph, {
        Parent = parent,
        Size = UDim2.new(1, 0, 0, 0),
        Blockable = false,
        Properties = {
            AutomaticSize = Enum.AutomaticSize.Y,
        },
    })
    local title = (config and config.Title) or ParagraphDefaults.Title or "Paragraph"
    local content = (config and config.Content)
        or ParagraphDefaults.Content
        or "Description text here."

    local bodyFrame = Create.Instance("Frame", {
        Name = "Body",
        BackgroundTransparency = 1,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        ZIndex = self._frame.ZIndex,
        Parent = self._frame,
    })

    if self._isSectionRow then
        Create.Padding(bodyFrame, 6, 8, 10, 10)
    else
        Create.Padding(bodyFrame, 10, 10, 12, 12)
    end

    local iconName = config and config.Icon
    if iconName ~= nil then
        local imgIcon = Create.Instance("ImageLabel", {
            Name = "Icon",
            BackgroundTransparency = 1,
            ImageColor3 = Colors.TextDark,
            Position = UDim2.new(0, 0, 0, 2),
            Size = UDim2.new(0, 16, 0, 16),
            Parent = bodyFrame,
        })
        Create.ApplyIcon(imgIcon, iconName, Icons.Notification and Icons.Notification.Default)
    else
        local infoBadge = Create.Instance("Frame", {
            Name = "InfoBadge",
            BackgroundColor3 = Colors.TextDark,
            BorderSizePixel = 0,
            Position = UDim2.new(0, 0, 0, 2),
            Size = UDim2.new(0, 16, 0, 16),
            Parent = bodyFrame,
        })
        Create.Corner(infoBadge, Sizes.Corner.Full or 100)
        Create.Instance("TextLabel", {
            Name = "InfoGlyph",
            FontFace = Fonts.Bold,
            Text = "i",
            TextColor3 = Colors.Canvas or Colors.Background,
            TextSize = 11,
            BackgroundTransparency = 1,
            Size = UDim2.fromScale(1, 1),
            Parent = infoBadge,
        })
    end

    self._title = Create.Instance("TextLabel", {
        Name = "Title",
        FontFace = Fonts.Bold,
        TextColor3 = Colors.Text,
        Text = title,
        TextXAlignment = Enum.TextXAlignment.Left,
        BackgroundTransparency = 1,
        TextSize = Fonts.Size.Normal,
        Position = UDim2.new(0, 24, 0, 0),
        Size = UDim2.new(1, -24, 0, Sizes.Paragraph.TitleHeight or 20),
        Parent = bodyFrame,
    })

    self._content = Create.Instance("TextLabel", {
        Name = "Content",
        FontFace = Fonts.Regular,
        TextColor3 = Colors.TextDark,
        Text = content,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextWrapped = true,
        BackgroundTransparency = 1,
        TextSize = Fonts.Size.Small,
        Position = UDim2.new(0, 24, 0, Sizes.Paragraph.ContentTop or 22),
        Size = UDim2.new(1, -24, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        Parent = bodyFrame,
    })

    return self
end

function Paragraph:SetTitle(text: string)
    self._title.Text = text
end

function Paragraph:SetContent(text: string)
    self._content.Text = text
end

return Paragraph
