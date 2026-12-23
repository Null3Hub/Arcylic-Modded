--[[
    AcrylicUI - Image Component

    Displays an image from an asset ID, numeric ID, or HTTP URL.
    HTTP sources are fetched and cached locally via MediaManager.
]]

local Create = require(script.Parent.Parent.Utils.Create)
local BaseComponent = require(script.Parent.Parent.Core.BaseComponent)
local Sizes = require(script.Parent.Parent.Constants.Sizes)
local Defaults = require(script.Parent.Parent.Constants.Defaults)
local MediaManager = require(script.Parent.Parent.Utils.MediaManager)

local Image = {}
Image.__index = Image
setmetatable(Image, { __index = BaseComponent })

local ComponentDefaults = Defaults.Components or {}
local ImageDefaults = ComponentDefaults.Image or {}

local function parseAspectRatio(ratio: (number | string)?): number
    if type(ratio) == "number" then
        return ratio
    end

    if type(ratio) == "string" then
        local w, h = ratio:match("(%d+):(%d+)")
        if w and h then
            local wNum = tonumber(w)
            local hNum = tonumber(h)
            if wNum and hNum and hNum > 0 then
                return wNum / hNum
            end
        end
    end

    return 16 / 9
end

function Image.new(parent: Instance, config)
    config = config or {}

    local source = config.Image or ""
    local aspectRatio = config.AspectRatio or ImageDefaults.AspectRatio or "16:9"
    local radius = config.Radius or ImageDefaults.Radius or Sizes.Corner.Medium
    local scaleType = config.ScaleType or ImageDefaults.ScaleType or Enum.ScaleType.Fit

    local self = BaseComponent.new(Image, {
        Parent = parent,
        Size = UDim2.new(1, 0, 0, 0),
        Blockable = false,
        Stroke = false,
        Properties = {
            AutomaticSize = Enum.AutomaticSize.Y,
            BackgroundTransparency = 1,
        },
    })

    self._source = source
    self._aspectRatio = aspectRatio
    self._radius = radius

    local initialRatio = parseAspectRatio(self._aspectRatio)
    local initialHeight = math.min(Sizes.Image.DefaultHeight, Sizes.Image.MaxHeight)

    self._wrapper = Create.Instance("Frame", {
        Name = "ImageWrapper",
        Size = UDim2.new(1, 0, 0, initialHeight),
        BackgroundTransparency = 1,
        ClipsDescendants = true,
        Parent = self._frame,
    })

    self._imageLabel = Create.Instance("ImageLabel", {
        Name = "Image",
        Size = UDim2.fromScale(1, 1),
        BackgroundTransparency = 1,
        ScaleType = scaleType,
        Parent = self._wrapper,
    })

    Create.Corner(self._imageLabel, self._radius)

    self._aspectConstraint = Create.Instance("UIAspectRatioConstraint", {
        AspectRatio = initialRatio,
        AspectType = Enum.AspectType.FitWithinMaxSize,
        DominantAxis = Enum.DominantAxis.Width,
        Parent = self._imageLabel,
    })

    self:Connect(self._wrapper:GetPropertyChangedSignal("AbsoluteSize"), function()
        self:_UpdateHeight()
    end)

    task.defer(function()
        if self._wrapper and self._wrapper.Parent then
            self:_UpdateHeight()
        end
    end)

    if source ~= "" then
        self:_ApplySource(source)
    end

    return self
end

function Image:_UpdateHeight()
    if not self._wrapper then
        return
    end
    local width = self._wrapper.AbsoluteSize.X
    if width <= 0 then
        return
    end
    local ratio = parseAspectRatio(self._aspectRatio)
    local targetHeight = math.clamp(math.floor(width / ratio), 1, Sizes.Image.MaxHeight)
    self._wrapper.Size = UDim2.new(1, 0, 0, targetHeight)
end

function Image:_ApplySource(source: string)
    if source:match("^https?://") then
        self._imageLabel.Image = ""
        task.spawn(function()
            local resolved = MediaManager:Image(source)
            if self._source == source and self._imageLabel and self._imageLabel.Parent then
                self._imageLabel.Image = resolved
            end
        end)
    else
        self._imageLabel.Image = MediaManager:Image(source)
    end
end

function Image:SetImage(source: string)
    self._source = source or ""
    if self._source ~= "" then
        self:_ApplySource(self._source)
    else
        self._imageLabel.Image = ""
    end
end

function Image:GetImage(): string
    return self._source
end

function Image:SetAspectRatio(ratio: (number | string)?)
    self._aspectRatio = ratio
    self._aspectConstraint.AspectRatio = parseAspectRatio(ratio)
    self:_UpdateHeight()
end

function Image:SetRadius(radius: number?)
    self._radius = radius or Sizes.Corner.Medium
    local corner = self._imageLabel:FindFirstChildOfClass("UICorner")
    if not corner then
        corner = Create.Corner(self._imageLabel, self._radius)
    else
        corner.CornerRadius = UDim.new(0, self._radius)
    end
end

function Image:SetScaleType(scaleType: Enum.ScaleType?)
    self._imageLabel.ScaleType = scaleType or Enum.ScaleType.Fit
end

return Image
