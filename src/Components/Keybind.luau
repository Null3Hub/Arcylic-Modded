local Services = require(script.Parent.Parent.Utils.Services)

local Create = require(script.Parent.Parent.Utils.Create)
local Tween = require(script.Parent.Parent.Utils.Tween)
local BaseComponent = require(script.Parent.Parent.Core.BaseComponent)
local Colors = require(script.Parent.Parent.Constants.Colors)
local Sizes = require(script.Parent.Parent.Constants.Sizes)
local Fonts = require(script.Parent.Parent.Constants.Fonts)
local Defaults = require(script.Parent.Parent.Constants.Defaults)

local Keybind = {}
Keybind.__index = Keybind
setmetatable(Keybind, { __index = BaseComponent })
local ComponentDefaults = Defaults.Components or {}
local CommonDefaults = ComponentDefaults.Common or {}
local KeybindDefaults = ComponentDefaults.Keybind or {}
local KeybindSizes = Sizes.Keybind or {}

function Keybind.new(parent: Instance, config, window)
    config = config or {}

    local name = config.Name or KeybindDefaults.Name or "Keybind"
    local default = config.Default or KeybindDefaults.Key or Enum.KeyCode.F
    local callback = config.Callback or function() end
    local description = Create.GetDescription(config)
    local hasDescription = description ~= nil
    local height = hasDescription
            and (KeybindSizes.HeightWithDescription or CommonDefaults.HeightWithDescription or 50)
        or Sizes.Button.Height

    local self = BaseComponent.new(Keybind, {
        Parent = parent,
        Size = UDim2.new(1, 0, 0, height),
        Blockable = true,
        Flag = config.Flag,
        Window = window,
    })

    if self._isSectionRow then
        height = hasDescription and 46 or 36
        self._frame.Size = UDim2.new(1, 0, 0, height)
    end

    self._titleLabel = Create.ComponentLabel(self._frame, name, hasDescription, 90)

    local descLabel = Create.Description(
        self._frame,
        description,
        UDim2.new(0, Sizes.Component.LabelLeft or 10, 0, Sizes.Component.DescriptionTop or 27),
        UDim2.new(1, -90, 0, Sizes.Component.DescriptionHeight or 14)
    )

    local fitKbTitle = Create.FitLabelText(self._titleLabel, 14, 10)
    if fitKbTitle then
        table.insert(self._connections, fitKbTitle)
    end
    if descLabel then
        local fitKbDesc = Create.FitLabelText(descLabel, 11, 9)
        if fitKbDesc then
            table.insert(self._connections, fitKbDesc)
        end
    end

    self._box = Create.Instance("Frame", {
        Name = "KeyBox",
        BackgroundColor3 = Colors.Canvas or Colors.Secondary,
        BackgroundTransparency = CommonDefaults.ControlTransparency or 0.04,
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, -(KeybindSizes.BoxRightOffset or 12), 0.5, 0),
        BorderSizePixel = 0,
        Size = UDim2.new(
            0,
            KeybindSizes.BoxWidth or KeybindDefaults.BoxWidth or 62,
            0,
            KeybindSizes.BoxHeight or 24
        ),
        Parent = self._frame,
    })

    Create.Corner(self._box, Sizes.Corner.Small)
    local boxStroke = Create.Stroke(self._box, Colors.Border, 0.2, 1)
    Create.Shadow(self._box, {
        Transparency = 0.58,
        BlurRadius = 5,
        Offset = UDim2.fromOffset(0, 2),
        ShowBehindParent = false,
    })

    self._label = Create.Instance("TextLabel", {
        Name = "Key",
        FontFace = Fonts.Medium,
        TextColor3 = Colors.TextDark,
        Text = "[" .. default.Name .. "] Press",
        TextTruncate = Enum.TextTruncate.AtEnd,
        BackgroundTransparency = 1,
        TextSize = Fonts.Size.Small,
        Size = UDim2.new(1, -8, 1, 0),
        Position = UDim2.fromOffset(4, 0),
        Parent = self._box,
    })

    self._listenBtn = Create.Instance("TextButton", {
        Name = "Listen",
        Text = CommonDefaults.EmptyText or "",
        BackgroundTransparency = 1,
        Size = UDim2.new(1, 0, 1, 0),
        Parent = self._box,
    })

    self._currentKey = default
    self._listening = false
    self._onKeyChanged = config.OnKeyChanged
    self._registerGlobal = config.RegisterGlobal ~= false

    if self._registerGlobal and window and window.RegisterKeybind then
        self._id = name
            .. "_"
            .. tostring(math.floor(os.clock() * (KeybindDefaults.IdClockScale or 1000)))
        window:RegisterKeybind(self._id, self._currentKey, function()
            if self._blocked then
                return
            end

            callback()
        end)
    end

    local compactStyle = config.Compact == true

    local function refresh()
        if self._listening then
            self._label.Text = KeybindDefaults.ListeningText or "..."
            Tween.Create(self._label, { TextColor3 = Colors.Accent }, "Fast")
            Tween.Create(
                boxStroke,
                { Color = Colors.AccentBorder or Colors.Accent, Transparency = 0 },
                "Fast"
            )
            Tween.Create(self._box, {
                Size = UDim2.new(
                    0,
                    KeybindSizes.ListeningWidth or KeybindDefaults.ListeningWidth or 48,
                    0,
                    KeybindSizes.BoxHeight or 24
                ),
            }, "Fast")
        else
            local keyName = self._currentKey.Name
            local displayText = if compactStyle then keyName else ("[" .. keyName .. "] Press")
            local w = if compactStyle
                then math.max(
                    #keyName * (KeybindDefaults.TextWidthScale or 9)
                        + (KeybindDefaults.TextWidthPadding or 10),
                    KeybindDefaults.MinWidth or 24
                )
                else math.max(#displayText * 7 + 16, 62)
            local frameW = self._frame.AbsoluteSize.X
            if frameW > 0 then
                local logicalW = frameW / math.max(0.1, Create.GetEffectiveScale(self._frame))
                local maxBoxW = math.max(48, logicalW - 84)
                w = math.min(w, maxBoxW)
            end
            Tween.Create(
                self._box,
                { Size = UDim2.new(0, w, 0, KeybindSizes.BoxHeight or 24) },
                "Fast"
            )
            self._label.Text = displayText
            Tween.Create(self._label, { TextColor3 = Colors.TextDark }, "Fast")
            Tween.Create(boxStroke, { Color = Colors.Border, Transparency = 0.2 }, "Fast")
            local padRight = w + 28
            self._titleLabel.Size = UDim2.new(1, -padRight, 0, Sizes.Component.LabelHeight or 20)
            if descLabel then
                descLabel.Size = UDim2.new(1, -padRight, 0, Sizes.Component.DescriptionHeight or 14)
            end
        end
    end

    local normalBg, hoverBg = Create.GetRowTransparencies(self)
    self._hovered = false

    self:Connect(self._frame.MouseEnter, function()
        self._hovered = true
        if not self._blocked then
            Tween.Create(self._frame, { BackgroundTransparency = hoverBg }, "Fast")
            if self._stroke then
                Tween.Create(self._stroke, { Color = Colors.AccentBorder or Colors.Border }, "Fast")
            end
        end
    end)

    self:Connect(self._frame.MouseLeave, function()
        self._hovered = false
        if not self._blocked then
            Tween.Create(self._frame, { BackgroundTransparency = normalBg }, "Fast")
            if self._stroke then
                Tween.Create(self._stroke, { Color = Colors.Border }, "Fast")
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
        self._box.BackgroundColor3 = Colors.Canvas or Colors.Secondary
        if self._listening then
            self._label.TextColor3 = Colors.Accent
            boxStroke.Color = Colors.AccentBorder or Colors.Accent
        else
            self._label.TextColor3 = Colors.TextDark
            boxStroke.Color = Colors.Border
        end
    end)

    self:Connect(self._listenBtn.MouseButton1Click, function()
        if self._blocked then
            return
        end

        self._listening = true
        refresh()
    end)

    self:Connect(Services.UserInputService.InputBegan, function(input, _gameProcessed)
        if self._blocked then
            return
        end

        if not self._listening then
            return
        end
        if input.UserInputType == Enum.UserInputType.Keyboard then
            self._currentKey = input.KeyCode
            self._listening = false
            if self._id and window and window.UpdateKeybind then
                window:UpdateKeybind(self._id, self._currentKey)
            end
            refresh()
            if type(self._onKeyChanged) == "function" then
                self._onKeyChanged(self._currentKey)
            end
        end
    end)

    self._refresh = refresh

    local baseBlock = self.Block
    self.Block = function(component, text: string?)
        component._listening = false
        component._refresh()
        baseBlock(component, text)
    end

    Create.Configurable(self, self._flag, "Keybind", function()
        return self._currentKey.Name
    end, function(value)
        if type(value) == "string" and Enum.KeyCode[value] then
            self:SetKey(Enum.KeyCode[value])
        elseif typeof(value) == "EnumItem" then
            self:SetKey(value)
        end
    end)

    refresh()

    self:Connect(self._frame:GetPropertyChangedSignal("AbsoluteSize"), refresh)
    task.defer(refresh)

    self:BindTooltip({
        Title = name,
        Text = description,
        Tooltip = config.Tooltip,
        Labels = if descLabel then { self._titleLabel, descLabel } else { self._titleLabel },
    })

    return self
end

function Keybind:SetKey(key: Enum.KeyCode, silent: boolean?)
    self._currentKey = key
    if self._id and self._window and self._window.UpdateKeybind then
        self._window:UpdateKeybind(self._id, self._currentKey)
    end
    self._refresh()
    if not silent and type(self._onKeyChanged) == "function" then
        self._onKeyChanged(self._currentKey)
    end
end

function Keybind:GetKey(): Enum.KeyCode
    return self._currentKey
end

return Keybind
