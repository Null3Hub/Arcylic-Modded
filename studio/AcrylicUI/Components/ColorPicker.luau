local Create = require(script.Parent.Parent.Utils.Create)
local Tween = require(script.Parent.Parent.Utils.Tween)
local BaseComponent = require(script.Parent.Parent.Core.BaseComponent)
local Colors = require(script.Parent.Parent.Constants.Colors)
local Sizes = require(script.Parent.Parent.Constants.Sizes)
local Fonts = require(script.Parent.Parent.Constants.Fonts)
local Defaults = require(script.Parent.Parent.Constants.Defaults)
local Icons = require(script.Parent.Parent.Constants.Icons)
local Layers = require(script.Parent.Parent.Constants.Layers)
local Services = require(script.Parent.Parent.Utils.Services)

local ColorPicker = {}
ColorPicker.__index = ColorPicker
setmetatable(ColorPicker, { __index = BaseComponent })
local ComponentDefaults = Defaults.Components or {}
local CommonDefaults = ComponentDefaults.Common or {}
local ColorPickerDefaults = ComponentDefaults.ColorPicker or {}
local ComponentIcons = Icons.Components or {}
local ColorPickerLayers = Layers.ColorPicker or {}
local ColorPickerSizes = Sizes.ColorPicker or {}

local DEFAULT_PRESETS = {
    Color3.fromRGB(255, 255, 255),
    Color3.fromRGB(190, 190, 190),
    Color3.fromRGB(48, 48, 48),
    Color3.fromRGB(239, 68, 68),
    Color3.fromRGB(245, 158, 11),
    Color3.fromRGB(34, 197, 94),
    Color3.fromRGB(59, 130, 246),
    Color3.fromRGB(168, 85, 247),
}

local function colorToHex(color: Color3): string
    local r = math.clamp(math.round(color.R * 255), 0, 255)
    local g = math.clamp(math.round(color.G * 255), 0, 255)
    local b = math.clamp(math.round(color.B * 255), 0, 255)
    return string.format("#%02X%02X%02X", r, g, b)
end

local function hexToColor(hexText: string): Color3?
    local cleaned = hexText:gsub("^%s+", ""):gsub("%s+$", ""):gsub("^#", "")
    if #cleaned == 3 then
        local c1, c2, c3 = cleaned:sub(1, 1), cleaned:sub(2, 2), cleaned:sub(3, 3)
        cleaned = c1 .. c1 .. c2 .. c2 .. c3 .. c3
    end
    if #cleaned ~= 6 or cleaned:match("[^%x]") then
        return nil
    end

    local r = tonumber(cleaned:sub(1, 2), 16)
    local g = tonumber(cleaned:sub(3, 4), 16)
    local b = tonumber(cleaned:sub(5, 6), 16)
    if not r or not g or not b then
        return nil
    end

    return Color3.fromRGB(r, g, b)
end

function ColorPicker.new(parent: Instance, config, window)
    config = config or {}

    local name = config.Name or ColorPickerDefaults.Name or "Color Picker"
    local presets = if type(config.Presets) == "table" and #config.Presets > 0
        then config.Presets
        else (ColorPickerDefaults.Presets or DEFAULT_PRESETS)
    local defaultColor = config.Default or presets[1] or Color3.fromRGB(255, 255, 255)
    local description = Create.GetDescription(config)
    local hasDescription = description ~= nil
    local height = hasDescription
            and (ColorPickerSizes.HeightWithDescription or CommonDefaults.HeightWithDescription or 54)
        or Sizes.Button.Height

    local normalBg = CommonDefaults.SurfaceTransparency or 0.22
    local hoverBg = CommonDefaults.HoverTransparency or 0.1

    local self = BaseComponent.new(ColorPicker, {
        Parent = parent,
        Size = UDim2.new(1, 0, 0, height),
        BackgroundTransparency = normalBg,
        Blockable = true,
        Flag = config.Flag,
        Window = window,
    })

    if self._isSectionRow then
        height = hasDescription and 46 or 36
        self._frame.Size = UDim2.new(1, 0, 0, height)
        normalBg, hoverBg = Create.GetRowTransparencies(self)
        self._frame.BackgroundTransparency = normalBg
    end

    self._callback = config.Callback or function() end
    self._defaultColor = defaultColor
    self._color = defaultColor
    local initialH, initialS, initialV = Color3.toHSV(defaultColor)
    self._hue = initialH
    self._sat = initialS
    self._val = initialV
    self._isOpen = false
    self._animToken = 0
    self._svDragging = false
    self._hueDragging = false

    local titleLabel = Create.ComponentLabel(self._frame, name, hasDescription, 142)

    local descLabel = Create.Description(
        self._frame,
        description,
        UDim2.new(0, Sizes.Component.LabelLeft or 10, 0, Sizes.Component.DescriptionTop or 27),
        UDim2.new(1, -142, 0, Sizes.Component.DescriptionHeight or 14)
    )

    local fitCpTitle = Create.FitLabelText(titleLabel, 14, 10)
    if fitCpTitle then
        table.insert(self._connections, fitCpTitle)
    end
    if descLabel then
        local fitCpDesc = Create.FitLabelText(descLabel, 11, 9)
        if fitCpDesc then
            table.insert(self._connections, fitCpDesc)
        end
    end

    local hexBadge = Create.Instance("Frame", {
        Name = "HexPill",
        BackgroundColor3 = Colors.Canvas or Colors.Background,
        BackgroundTransparency = 0.08,
        BorderSizePixel = 0,
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, -66, 0.5, 0),
        Size = UDim2.new(0, 58, 0, 22),
        Parent = self._frame,
    })
    Create.Corner(hexBadge, Sizes.Corner.Small or 6)
    Create.Stroke(hexBadge, Colors.Border, 0.25, 1)

    self._hexPillLabel = Create.Instance("TextLabel", {
        Name = "HexText",
        FontFace = Fonts.Medium,
        TextColor3 = Colors.TextDark,
        Text = colorToHex(self._color),
        TextSize = 10,
        BackgroundTransparency = 1,
        Size = UDim2.fromScale(1, 1),
        Parent = hexBadge,
    })

    self._preview = Create.Instance("Frame", {
        Name = "Preview",
        BackgroundColor3 = self._color,
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, -38, 0.5, 0),
        Size = UDim2.new(0, 20, 0, 20),
        Parent = self._frame,
    })
    Create.Corner(self._preview, Sizes.Corner.Small or 6)
    Create.Stroke(self._preview, Colors.TextDark, 0.25, 1)

    if config.Icon ~= nil then
        self._paletteIcon = Create.Instance("ImageLabel", {
            Name = "PaletteIcon",
            BackgroundTransparency = 1,
            ImageColor3 = Colors.TextDark,
            AnchorPoint = Vector2.new(1, 0.5),
            Position = UDim2.new(1, -12, 0.5, 0),
            Size = UDim2.new(0, 16, 0, 16),
            Parent = self._frame,
        })
        Create.ApplyIcon(
            self._paletteIcon,
            config.Icon,
            ComponentIcons.ColorPicker or ComponentIcons.Config or "rbxassetid://10723356507"
        )
    else
        local paletteDisc = Create.Instance("Frame", {
            Name = "PaletteBadge",
            BackgroundColor3 = Colors.SurfaceElevated or Colors.Secondary,
            BorderSizePixel = 0,
            AnchorPoint = Vector2.new(1, 0.5),
            Position = UDim2.new(1, -12, 0.5, 0),
            Size = UDim2.new(0, 18, 0, 18),
            Parent = self._frame,
        })
        Create.Corner(paletteDisc, Sizes.Corner.Full or 100)
        Create.Stroke(paletteDisc, Colors.Border, 0.2, 1)

        local dotDefs = {
            { x = 4, y = 4, color = Color3.fromRGB(230, 230, 230) },
            { x = 10, y = 4, color = Color3.fromRGB(160, 160, 160) },
            { x = 4, y = 10, color = Color3.fromRGB(105, 105, 105) },
            { x = 10, y = 10, color = Colors.Background },
        }
        for _, dot in ipairs(dotDefs) do
            local dotFrame = Create.Instance("Frame", {
                BackgroundColor3 = dot.color,
                BorderSizePixel = 0,
                Position = UDim2.new(0, dot.x, 0, dot.y),
                Size = UDim2.new(0, 4, 0, 4),
                Parent = paletteDisc,
            })
            Create.Corner(dotFrame, Sizes.Corner.Full or 100)
        end
    end

    local function syncHexBadgeWidth()
        local absW = self._frame.AbsoluteSize.X
        if absW <= 0 then
            return
        end
        local logicalW = absW / math.max(0.1, Create.GetEffectiveScale(self._frame))
        local showHex = logicalW >= 235
        hexBadge.Visible = showHex
        local rightPad = if showHex then 142 else 76
        titleLabel.Size = UDim2.new(1, -rightPad, 0, titleLabel.Size.Y.Offset)
        if descLabel then
            descLabel.Size = UDim2.new(1, -rightPad, 0, Sizes.Component.DescriptionHeight or 14)
        end
    end
    syncHexBadgeWidth()
    self:Connect(self._frame:GetPropertyChangedSignal("AbsoluteSize"), syncHexBadgeWidth)

    local previewBtn = Create.Instance("TextButton", {
        Name = "PickerTrigger",
        Text = CommonDefaults.EmptyText or "",
        BackgroundTransparency = 1,
        Size = UDim2.fromScale(1, 1),
        ZIndex = 2,
        Parent = self._frame,
    })

    local popupParent: Instance = parent
    if window and window.GetPopupLayer then
        local ok, layer = pcall(function()
            return window:GetPopupLayer()
        end)
        if ok and layer then
            popupParent = layer
        end
    end

    local paletteZ = ColorPickerLayers.Palette or 2000
    local POPUP_W = 240
    local POPUP_H = 216

    self._palette = Create.Instance("Frame", {
        Name = "Palette",
        BackgroundColor3 = Colors.Secondary,
        BackgroundTransparency = 0.02,
        BorderSizePixel = 0,
        Size = UDim2.new(0, POPUP_W, 0, POPUP_H),
        Visible = false,
        ZIndex = paletteZ,
        Parent = popupParent,
    })
    Create.Corner(self._palette, Sizes.Corner.Large or 10)
    Create.Stroke(self._palette, Colors.Border, 0.12, 1)
    Create.Shadow(self._palette, {
        Transparency = 0.35,
        BlurRadius = 14,
        Offset = UDim2.fromOffset(0, 6),
        ShowBehindParent = false,
    })

    local paletteScale = Create.Instance("UIScale", {
        Scale = 1,
        Parent = self._palette,
    })

    local innerPad = Create.Instance("Frame", {
        Name = "Inner",
        BackgroundTransparency = 1,
        Position = UDim2.new(0, 12, 0, 12),
        Size = UDim2.new(1, -24, 1, -24),
        ZIndex = paletteZ + 1,
        Parent = self._palette,
    })

    -- Saturation / Value Canvas (188x122)
    local svContainer = Create.Instance("Frame", {
        Name = "SVContainer",
        BackgroundTransparency = 1,
        Position = UDim2.fromOffset(0, 0),
        Size = UDim2.new(1, -28, 0, 122),
        ClipsDescendants = false,
        ZIndex = paletteZ + 1,
        Parent = innerPad,
    })

    local svBox = Create.Instance("Frame", {
        Name = "SVBox",
        BackgroundColor3 = Color3.fromHSV(self._hue, 1, 1),
        BorderSizePixel = 0,
        Size = UDim2.fromScale(1, 1),
        ClipsDescendants = true,
        ZIndex = paletteZ + 1,
        Parent = svContainer,
    })
    local svCorner = Sizes.Corner.Medium or 8
    Create.Corner(svBox, svCorner)
    Create.Stroke(svBox, Colors.Border, 0.2, 1)

    local whiteOverlay = Create.Instance("Frame", {
        Name = "WhiteOverlay",
        BackgroundColor3 = Color3.new(1, 1, 1),
        BorderSizePixel = 0,
        Size = UDim2.fromScale(1, 1),
        ZIndex = paletteZ + 2,
        Parent = svBox,
    })
    Create.Corner(whiteOverlay, svCorner)
    Create.Instance("UIGradient", {
        Transparency = NumberSequence.new({
            NumberSequenceKeypoint.new(0, 0),
            NumberSequenceKeypoint.new(1, 1),
        }),
        Parent = whiteOverlay,
    })

    local blackOverlay = Create.Instance("Frame", {
        Name = "BlackOverlay",
        BackgroundColor3 = Color3.new(0, 0, 0),
        BorderSizePixel = 0,
        Size = UDim2.fromScale(1, 1),
        ZIndex = paletteZ + 3,
        Parent = svBox,
    })
    Create.Corner(blackOverlay, svCorner)
    Create.Instance("UIGradient", {
        Rotation = 90,
        Transparency = NumberSequence.new({
            NumberSequenceKeypoint.new(0, 1),
            NumberSequenceKeypoint.new(1, 0),
        }),
        Parent = blackOverlay,
    })

    local svCursor = Create.Instance("Frame", {
        Name = "SVCursor",
        BackgroundTransparency = 1,
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromScale(self._sat, 1 - self._val),
        Size = UDim2.new(0, 12, 0, 12),
        ZIndex = paletteZ + 5,
        Parent = svContainer,
    })
    Create.Corner(svCursor, Sizes.Corner.Full or 100)
    Create.Stroke(svCursor, Color3.new(1, 1, 1), 0, 1.5)

    local svCursorInner = Create.Instance("Frame", {
        BackgroundTransparency = 1,
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromScale(0.5, 0.5),
        Size = UDim2.new(1, -3, 1, -3),
        ZIndex = paletteZ + 4,
        Parent = svCursor,
    })
    Create.Corner(svCursorInner, Sizes.Corner.Full or 100)
    Create.Stroke(svCursorInner, Color3.new(0, 0, 0), 0.25, 1)

    -- Vertical Hue Slider
    local hueBar = Create.Instance("Frame", {
        Name = "HueBar",
        BackgroundColor3 = Color3.new(1, 1, 1),
        BorderSizePixel = 0,
        AnchorPoint = Vector2.new(1, 0),
        Position = UDim2.new(1, 0, 0, 0),
        Size = UDim2.new(0, 18, 0, 122),
        ZIndex = paletteZ + 1,
        Parent = innerPad,
    })
    Create.Corner(hueBar, Sizes.Corner.Medium or 8)
    Create.Stroke(hueBar, Colors.Border, 0.2, 1)

    Create.Instance("UIGradient", {
        Rotation = 90,
        Color = ColorSequence.new({
            ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 0, 0)),
            ColorSequenceKeypoint.new(1 / 6, Color3.fromRGB(255, 255, 0)),
            ColorSequenceKeypoint.new(2 / 6, Color3.fromRGB(0, 255, 0)),
            ColorSequenceKeypoint.new(3 / 6, Color3.fromRGB(0, 255, 255)),
            ColorSequenceKeypoint.new(4 / 6, Color3.fromRGB(0, 0, 255)),
            ColorSequenceKeypoint.new(5 / 6, Color3.fromRGB(255, 0, 255)),
            ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 0, 0)),
        }),
        Parent = hueBar,
    })

    local hueThumb = Create.Instance("Frame", {
        Name = "HueThumb",
        BackgroundColor3 = Color3.new(1, 1, 1),
        BorderSizePixel = 0,
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.new(0.5, 0, self._hue, 0),
        Size = UDim2.new(1, 4, 0, 6),
        ZIndex = paletteZ + 3,
        Parent = hueBar,
    })
    Create.Corner(hueThumb, Sizes.Corner.Full or 100)
    Create.Stroke(hueThumb, Color3.new(0, 0, 0), 0.25, 1)

    -- Middle Controls: Live Swatch + Editable Hex + Reset Button
    local controlsRow = Create.Instance("Frame", {
        Name = "ControlsRow",
        BackgroundTransparency = 1,
        Position = UDim2.new(0, 0, 0, 132),
        Size = UDim2.new(1, 0, 0, 28),
        ZIndex = paletteZ + 1,
        Parent = innerPad,
    })

    local popupSwatch = Create.Instance("Frame", {
        Name = "PopupSwatch",
        BackgroundColor3 = self._color,
        BorderSizePixel = 0,
        Size = UDim2.new(0, 28, 0, 28),
        ZIndex = paletteZ + 2,
        Parent = controlsRow,
    })
    Create.Corner(popupSwatch, Sizes.Corner.Small or 6)
    Create.Stroke(popupSwatch, Colors.TextDark, 0.25, 1)

    local hexFrame = Create.Instance("Frame", {
        Name = "HexFrame",
        BackgroundColor3 = Colors.Canvas or Colors.Background,
        BorderSizePixel = 0,
        Position = UDim2.new(0, 36, 0, 0),
        Size = UDim2.new(1, -94, 0, 28),
        ZIndex = paletteZ + 2,
        Parent = controlsRow,
    })
    Create.Corner(hexFrame, Sizes.Corner.Small or 6)
    local hexStroke = Create.Stroke(hexFrame, Colors.Border, 0.15, 1)

    local hexInput = Create.Instance("TextBox", {
        Name = "HexInput",
        FontFace = Fonts.Medium,
        Text = colorToHex(self._color),
        PlaceholderText = "#FFFFFF",
        PlaceholderColor3 = Colors.TextDark,
        TextColor3 = Colors.Text,
        TextSize = 12,
        TextXAlignment = Enum.TextXAlignment.Left,
        ClearTextOnFocus = false,
        BackgroundTransparency = 1,
        Position = UDim2.new(0, 8, 0, 0),
        Size = UDim2.new(1, -16, 1, 0),
        ZIndex = paletteZ + 3,
        Parent = hexFrame,
    })

    local resetBtn = Create.Instance("TextButton", {
        Name = "ResetBtn",
        FontFace = Fonts.Medium,
        Text = "Reset",
        TextColor3 = Colors.TextDark,
        TextSize = 11,
        AutoButtonColor = false,
        BackgroundColor3 = Colors.SurfaceElevated or Colors.Canvas,
        BorderSizePixel = 0,
        AnchorPoint = Vector2.new(1, 0),
        Position = UDim2.new(1, 0, 0, 0),
        Size = UDim2.new(0, 50, 0, 28),
        ZIndex = paletteZ + 2,
        Parent = controlsRow,
    })
    Create.Corner(resetBtn, Sizes.Corner.Small or 6)
    local resetStroke = Create.Stroke(resetBtn, Colors.Border, 0.2, 1)

    -- Bottom Presets Row
    local presetsHolder = Create.Instance("Frame", {
        Name = "PresetsHolder",
        BackgroundTransparency = 1,
        Position = UDim2.new(0, 0, 0, 168),
        Size = UDim2.new(1, 0, 0, 22),
        ZIndex = paletteZ + 1,
        Parent = innerPad,
    })
    local presetsLayout = Create.ListLayout(
        presetsHolder,
        6,
        Enum.SortOrder.LayoutOrder,
        Enum.FillDirection.Horizontal
    )
    presetsLayout.VerticalAlignment = Enum.VerticalAlignment.Center

    local swatchStrokes = {}

    local function refreshControlsUI()
        local hex = colorToHex(self._color)
        self._preview.BackgroundColor3 = self._color
        self._hexPillLabel.Text = hex
        popupSwatch.BackgroundColor3 = self._color
        if not hexInput:IsFocused() then
            hexInput.Text = hex
        end
        svBox.BackgroundColor3 = Color3.fromHSV(self._hue, 1, 1)
        Tween.Create(svCursor, { Position = UDim2.fromScale(self._sat, 1 - self._val) }, "Instant")
        Tween.Create(hueThumb, { Position = UDim2.new(0.5, 0, self._hue, 0) }, "Instant")

        for _, entry in ipairs(swatchStrokes) do
            local isMatch = math.abs(entry.Color.R - self._color.R) < 0.02
                and math.abs(entry.Color.G - self._color.G) < 0.02
                and math.abs(entry.Color.B - self._color.B) < 0.02
            Tween.Create(entry.Stroke, {
                Color = if isMatch then Colors.Text else Colors.Border,
                Thickness = if isMatch then 1.5 else 1,
            }, "Fast")
        end
    end
    self._refreshControlsUI = refreshControlsUI

    local function applyHSV(h: number, s: number, v: number)
        self._hue = math.clamp(h, 0, 1)
        self._sat = math.clamp(s, 0, 1)
        self._val = math.clamp(v, 0, 1)
        self._color = Color3.fromHSV(self._hue, self._sat, self._val)
        refreshControlsUI()
        self._callback(self._color)
    end

    local function updateSVFromInput(input: InputObject)
        local boxPos = svBox.AbsolutePosition
        local boxSize = svBox.AbsoluteSize
        if boxSize.X <= 0 or boxSize.Y <= 0 then
            return
        end
        local s = math.clamp((input.Position.X - boxPos.X) / boxSize.X, 0, 1)
        local v = math.clamp(1 - (input.Position.Y - boxPos.Y) / boxSize.Y, 0, 1)
        applyHSV(self._hue, s, v)
    end

    local function updateHueFromInput(input: InputObject)
        local barPos = hueBar.AbsolutePosition
        local barSize = hueBar.AbsoluteSize
        if barSize.Y <= 0 then
            return
        end
        local h = math.clamp((input.Position.Y - barPos.Y) / barSize.Y, 0, 1)
        applyHSV(h, self._sat, self._val)
    end

    self:Connect(svBox.InputBegan, function(input)
        if self._blocked then
            return
        end
        if
            input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch
        then
            self._svDragging = true
            updateSVFromInput(input)
        end
    end)

    self:Connect(hueBar.InputBegan, function(input)
        if self._blocked then
            return
        end
        if
            input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch
        then
            self._hueDragging = true
            updateHueFromInput(input)
        end
    end)

    self:Connect(Services.UserInputService.InputChanged, function(input)
        if self._blocked then
            return
        end
        if
            input.UserInputType == Enum.UserInputType.MouseMovement
            or input.UserInputType == Enum.UserInputType.Touch
        then
            if self._svDragging then
                updateSVFromInput(input)
            elseif self._hueDragging then
                updateHueFromInput(input)
            end
        end
    end)

    self:Connect(Services.UserInputService.InputEnded, function(input)
        if
            input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch
        then
            self._svDragging = false
            self._hueDragging = false
        end
    end)

    self:Connect(hexInput.Focused, function()
        Tween.Create(hexStroke, { Color = Colors.Accent }, "Fast")
    end)

    self:Connect(hexInput.FocusLost, function()
        Tween.Create(hexStroke, { Color = Colors.Border }, "Fast")
        local parsed = hexToColor(hexInput.Text)
        if parsed then
            self:SetColor(parsed)
        else
            hexInput.Text = colorToHex(self._color)
        end
    end)

    self:Connect(resetBtn.MouseEnter, function()
        Tween.Create(resetBtn, { TextColor3 = Colors.Text }, "Fast")
        Tween.Create(resetStroke, { Color = Colors.AccentBorder or Colors.Accent }, "Fast")
    end)

    self:Connect(resetBtn.MouseLeave, function()
        Tween.Create(resetBtn, { TextColor3 = Colors.TextDark }, "Fast")
        Tween.Create(resetStroke, { Color = Colors.Border }, "Fast")
    end)

    self:Connect(resetBtn.MouseButton1Click, function()
        if not self._blocked then
            self:SetColor(self._defaultColor)
        end
    end)

    for idx, col in ipairs(presets) do
        if idx > 8 then
            break
        end
        local swatch = Create.Instance("TextButton", {
            Name = "Swatch_" .. tostring(idx),
            BackgroundColor3 = col,
            Text = CommonDefaults.EmptyText or "",
            AutoButtonColor = false,
            Size = UDim2.new(0, 21, 0, 21),
            LayoutOrder = idx,
            ZIndex = paletteZ + 2,
            Parent = presetsHolder,
        })
        Create.Corner(swatch, Sizes.Corner.Small or 6)
        local stroke = Create.Stroke(swatch, Colors.Border, 0.15, 1)
        table.insert(swatchStrokes, { Color = col, Stroke = stroke })

        local swatchScale = Create.Instance("UIScale", { Scale = 1, Parent = swatch })
        self:Connect(swatch.MouseEnter, function()
            Tween.Create(swatchScale, { Scale = 1.1 }, "Fast")
        end)
        self:Connect(swatch.MouseLeave, function()
            Tween.Create(swatchScale, { Scale = 1 }, "Fast")
        end)
        self:Connect(swatch.MouseButton1Click, function()
            if self._blocked then
                return
            end
            self:SetColor(col)
        end)
    end

    local function close()
        if not self._isOpen then
            return
        end
        self._isOpen = false
        self._svDragging = false
        self._hueDragging = false
        self._animToken += 1
        local token = self._animToken

        if self._outsideClickConn then
            self._outsideClickConn:Disconnect()
            self._outsideClickConn = nil
        end

        Tween.Create(paletteScale, { Scale = 0.94 }, "Fast")
        local fadeTween = Tween.Create(self._palette, { BackgroundTransparency = 0.45 }, "Fast")
        if fadeTween then
            fadeTween.Completed:Connect(function()
                if not self._isOpen and self._animToken == token and self._palette then
                    self._palette.Visible = false
                    self._palette.BackgroundTransparency = 0.02
                    paletteScale.Scale = 1
                end
            end)
        elseif self._palette then
            self._palette.Visible = false
        end
    end
    self._closeFn = close

    local function open()
        if self._blocked then
            return
        end

        self._animToken += 1
        local p = self._frame.AbsolutePosition
        local frameSize = self._frame.AbsoluteSize
        if popupParent:IsA("GuiBase2d") then
            local parentPos = popupParent.AbsolutePosition
            local parentSize = popupParent.AbsoluteSize
            local relX = p.X - parentPos.X + frameSize.X - POPUP_W
            local relY = p.Y - parentPos.Y + frameSize.Y + 4
            if relY + POPUP_H > parentSize.Y - 6 then
                relY = p.Y - parentPos.Y - POPUP_H - 4
            end
            self._palette.Position = UDim2.new(
                0,
                math.clamp(relX, 6, math.max(6, parentSize.X - POPUP_W - 6)),
                0,
                math.max(6, relY)
            )
        else
            self._palette.Position =
                UDim2.new(0, p.X + frameSize.X - POPUP_W, 0, p.Y + frameSize.Y + 4)
        end

        refreshControlsUI()
        paletteScale.Scale = 0.94
        self._palette.BackgroundTransparency = 0.35
        self._palette.Visible = true
        self._isOpen = true
        Tween.Create(paletteScale, { Scale = 1 }, "Normal")
        Tween.Create(self._palette, { BackgroundTransparency = 0.02 }, "Fast")

        if not self._outsideClickConn then
            self._outsideClickConn = self:Connect(
                Services.UserInputService.InputBegan,
                function(input, _gameProcessed)
                    if
                        input.UserInputType ~= Enum.UserInputType.MouseButton1
                        and input.UserInputType ~= Enum.UserInputType.Touch
                    then
                        return
                    end

                    if not self._isOpen or self._svDragging or self._hueDragging then
                        return
                    end

                    local clickPos = input.Position
                    local palPos = self._palette.AbsolutePosition
                    local palSize = self._palette.AbsoluteSize
                    if
                        clickPos.X >= palPos.X
                        and clickPos.X <= palPos.X + palSize.X
                        and clickPos.Y >= palPos.Y
                        and clickPos.Y <= palPos.Y + palSize.Y
                    then
                        return
                    end

                    local trigPos = previewBtn.AbsolutePosition
                    local trigSize = previewBtn.AbsoluteSize
                    if
                        clickPos.X >= trigPos.X
                        and clickPos.X <= trigPos.X + trigSize.X
                        and clickPos.Y >= trigPos.Y
                        and clickPos.Y <= trigPos.Y + trigSize.Y
                    then
                        return
                    end

                    close()
                end
            )
        end
    end

    if window and window.GetContentContainer then
        local ok, scroller = pcall(function()
            return window:GetContentContainer()
        end)
        if ok and scroller then
            self:Connect(scroller:GetPropertyChangedSignal("CanvasPosition"), function()
                if self._isOpen then
                    close()
                end
            end)
        end
    end

    if window and window.GetMinimizedSignal then
        local ok, minimizedSignal = pcall(function()
            return window:GetMinimizedSignal()
        end)
        if ok and minimizedSignal then
            self:Connect(minimizedSignal, function(minimized: boolean)
                if minimized and self._isOpen then
                    close()
                end
            end)
        end
    end

    self:Connect(previewBtn.MouseButton1Click, function()
        if self._blocked then
            return
        end

        if self._isOpen then
            close()
        else
            open()
        end
    end)

    self:Connect(previewBtn.MouseEnter, function()
        if not self._blocked then
            Tween.Create(self._frame, { BackgroundTransparency = hoverBg }, "Fast")
            if self._stroke then
                Tween.Create(self._stroke, { Color = Colors.AccentBorder or Colors.Border }, "Fast")
            end
        end
    end)

    self:Connect(previewBtn.MouseLeave, function()
        if not self._blocked then
            Tween.Create(self._frame, { BackgroundTransparency = normalBg }, "Fast")
            if self._stroke then
                Tween.Create(self._stroke, { Color = Colors.Border }, "Fast")
            end
        end
    end)

    local baseBlock = self.Block
    self.Block = function(component, text: string?)
        close()
        baseBlock(component, text)
    end

    Create.Configurable(self, self._flag, "ColorPicker", function()
        return {
            R = self._color.R,
            G = self._color.G,
            B = self._color.B,
        }
    end, function(value)
        if
            type(value) == "table"
            and type(value.R) == "number"
            and type(value.G) == "number"
            and type(value.B) == "number"
        then
            self:SetColor(Color3.new(value.R, value.G, value.B))
        elseif typeof(value) == "Color3" then
            self:SetColor(value)
        end
    end)

    local labels = { titleLabel }
    if descLabel then
        table.insert(labels, descLabel)
    end
    self:BindTooltip({
        Title = name,
        Text = description,
        Tooltip = config.Tooltip,
        Labels = labels,
        Trigger = previewBtn,
    })

    refreshControlsUI()
    return self
end

function ColorPicker:SetColor(color: Color3, silent: boolean?)
    self._color = color
    local h, s, v = Color3.toHSV(color)
    if s > 0.001 then
        self._hue = h
    end
    self._sat = s
    self._val = v
    if self._refreshControlsUI then
        self._refreshControlsUI()
    else
        self._preview.BackgroundColor3 = color
    end
    if not silent then
        self._callback(color)
    end
end

function ColorPicker:GetColor(): Color3
    return self._color
end

function ColorPicker:Close()
    if self._closeFn then
        self._closeFn()
    end
end

function ColorPicker:Destroy()
    if self._palette then
        self._palette:Destroy()
        self._palette = nil
    end

    BaseComponent.Destroy(self)
end

return ColorPicker
