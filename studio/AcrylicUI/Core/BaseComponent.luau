--[[
    AcrylicUI - Base Component

    Shared lifecycle helpers for UI components.
]]

local Create = require(script.Parent.Parent.Utils.Create)
local Tooltip = require(script.Parent.Parent.Utils.Tooltip)
local Colors = require(script.Parent.Parent.Constants.Colors)
local Sizes = require(script.Parent.Parent.Constants.Sizes)
local Defaults = require(script.Parent.Parent.Constants.Defaults)
local RandomString = require(script.Parent.Parent.Utils.RandomString)

local BaseComponent = {}
BaseComponent.__index = BaseComponent

local ComponentDefaults = Defaults.Components or {}
local CommonDefaults = ComponentDefaults.Common or {}

export type BaseConfig = {
    Parent: Instance,
    Class: string?,
    Size: UDim2?,
    BackgroundColor3: Color3?,
    BackgroundTransparency: number?,
    Properties: { [string]: any }?,
    Corner: boolean?,
    CornerRadius: number?,
    Stroke: boolean?,
    StrokeColor: Color3?,
    StrokeTransparency: number?,
    StrokeThickness: number?,
    Shadow: (boolean | { [string]: any })?,
    Blockable: boolean?,
    SectionRow: boolean?,
    SectionForceBackground: boolean?,
    ForceStroke: boolean?,
    Flag: string?,
    Window: any?,
}

local function buildFrameProperties(config: BaseConfig, isSectionRow: boolean): { [string]: any }
    local defaultBgTrans = if isSectionRow and not config.SectionForceBackground
        then 1
        elseif config.BackgroundTransparency ~= nil then config.BackgroundTransparency
        else CommonDefaults.SurfaceTransparency or 0.1
    local frameProperties = {
        Name = RandomString.new(),
        PreserveName = true,
        BackgroundColor3 = config.BackgroundColor3 or Colors.Secondary,
        BackgroundTransparency = defaultBgTrans,
        BorderSizePixel = 0,
        Size = config.Size or UDim2.new(1, 0, 0, 44),
        Parent = config.Parent,
    }

    for property, value in pairs(config.Properties or {}) do
        frameProperties[property] = value
    end

    return frameProperties
end

function BaseComponent.new(classTable: any?, config: BaseConfig)
    config = config or {}

    if classTable and classTable.__index == nil then
        classTable.__index = classTable
    end

    if classTable and getmetatable(classTable) == nil then
        setmetatable(classTable, { __index = BaseComponent })
    end

    local isSectionRow = config.SectionRow ~= false and Create.IsSectionRowParent(config.Parent)

    local self = setmetatable({}, classTable or BaseComponent)
    self._connections = {}
    self._blocked = false
    self._isSectionRow = isSectionRow
    self._flag = config.Flag
    self._window = config.Window

    self._frame =
        Create.Instance(config.Class or "Frame", buildFrameProperties(config, isSectionRow))

    if config.Corner ~= false then
        local radius = if isSectionRow
            then (config.CornerRadius or Sizes.Corner.Medium or 8)
            else (config.CornerRadius or Sizes.Corner.Large)
        Create.Corner(self._frame, radius)
    end

    local useStroke = if isSectionRow
        then (config.ForceStroke == true and config.Stroke ~= false)
        else (config.Stroke ~= false)

    if useStroke then
        self._stroke = Create.Stroke(
            self._frame,
            config.StrokeColor,
            if config.StrokeTransparency ~= nil then config.StrokeTransparency else 0.25,
            config.StrokeThickness
        )
    end

    local bgTransparency = if isSectionRow and not config.SectionForceBackground
        then 1
        elseif config.BackgroundTransparency ~= nil then config.BackgroundTransparency
        else CommonDefaults.SurfaceTransparency or 0.1
    local shouldAttachShadow = if isSectionRow
        then false
        elseif config.Shadow ~= nil then config.Shadow ~= false
        else (config.Stroke ~= false and bgTransparency < 1)

    if shouldAttachShadow then
        local shadowConfig = if type(config.Shadow) == "table"
            then config.Shadow
            else {
                Transparency = 0.45,
                BlurRadius = 10,
                Offset = UDim2.fromOffset(0, 3),
                ShowBehindParent = false,
            }
        self._shadow = Create.Shadow(self._frame, shadowConfig)
    end

    if config.Blockable == true then
        Create.Blockable(self, self._frame)
    end

    return self
end

function BaseComponent:Connect(signal: RBXScriptSignal, callback: (...any) -> ())
    local connection = signal:Connect(callback)
    table.insert(self._connections, connection)
    return connection
end

function BaseComponent:DisconnectAll()
    for _, connection in ipairs(self._connections) do
        connection:Disconnect()
    end
    table.clear(self._connections)
end

function BaseComponent:OnThemeChanged(callback: (theme: { [string]: any }) -> ())
    if type(Colors.OnThemeChanged) ~= "function" then
        return nil
    end

    local connection = Colors:OnThemeChanged(function(theme)
        if not self._frame or not self._frame.Parent then
            return
        end
        callback(theme)
    end)

    if connection then
        table.insert(self._connections, connection)
    end

    return connection
end

function BaseComponent:BindTooltip(options: Tooltip.TooltipPayload | () -> Tooltip.TooltipPayload)
    if not self._frame then
        return nil
    end

    local getPayload = if type(options) == "function"
        then options
        else function()
            return options
        end

    local payloadSample = getPayload()
    local trigger = if payloadSample and payloadSample.Trigger then payloadSample.Trigger else nil
    local binding = Tooltip.Attach(self._frame, getPayload, trigger, self._window)
    if binding then
        table.insert(self._connections, binding)
    end

    return binding
end

function BaseComponent:Destroy()
    self:DisconnectAll()

    if self._id and self._window and self._window.UnregisterKeybind then
        self._window:UnregisterKeybind(self._id)
    end

    if self._flag and self._window and self._window.UnregisterConfigElement then
        self._window:UnregisterConfigElement(self._flag)
    end

    if self._frame then
        self._frame:Destroy()
        self._frame = nil
    end
end

return BaseComponent
