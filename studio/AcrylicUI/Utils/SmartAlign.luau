--[[
    AcrylicUI - Smart Alignment Guides

    Renders subtle crisp white screen-space guide lines during dragging and
    magnetically snaps elements to predefined viewport centers, quarters, and margins.
]]

local Services = require(script.Parent.Services)
local Colors = require(script.Parent.Parent.Constants.Colors)

local SmartAlign = {}

export type AlignOptions = {
    SnapThreshold: number?,
    EdgeMargin: number?,
    TopMargin: number?,
    BottomMargin: number?,
    UseQuarters: boolean?,
    LineColor: Color3?,
    ZIndex: number?,
}

type GuideRig = {
    Folder: Frame,
    Vertical: Frame,
    VerticalMarker: Frame,
    Horizontal: Frame,
    HorizontalMarker: Frame,
    HideToken: number,
}

local _rigs: { [Instance]: GuideRig } = setmetatable({}, { __mode = "k" }) :: any

local function findScreenGuiAncestor(inst: Instance?): Instance?
    local cursor = inst
    while cursor do
        if cursor:IsA("ScreenGui") then
            return cursor
        end
        cursor = cursor.Parent
    end
    return inst and inst.Parent or nil
end

local function getViewportSize(): Vector2
    local camera = workspace.CurrentCamera
    if camera and camera.ViewportSize.X > 1 and camera.ViewportSize.Y > 1 then
        return camera.ViewportSize
    end
    return Vector2.new(1280, 720)
end

local function getParentAbs(container: Instance?): Vector2
    if container and container:IsA("GuiBase2d") then
        return container.AbsolutePosition
    end
    return Vector2.zero
end

local function createCornerRadius(parent: Instance, radius: number)
    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, radius)
    corner.Parent = parent
end

local function ensureRig(parentHint: Instance?, zIndex: number?): GuideRig?
    local host = findScreenGuiAncestor(parentHint)
    if not host then
        return nil
    end

    local existing = _rigs[host]
    if existing and existing.Folder and existing.Folder.Parent == host then
        return existing
    end

    local baseZ = zIndex or 4800
    local guideColor = Color3.fromRGB(255, 255, 255)

    local folder = Instance.new("Frame")
    folder.Name = "_AcrylicSmartAlign"
    folder.BackgroundTransparency = 1
    folder.BorderSizePixel = 0
    folder.Size = UDim2.fromScale(1, 1)
    folder.ClipsDescendants = false
    folder.ZIndex = baseZ
    folder.Parent = host

    local vertical = Instance.new("Frame")
    vertical.Name = "VerticalGuide"
    vertical.BackgroundColor3 = guideColor
    vertical.BackgroundTransparency = 1
    vertical.BorderSizePixel = 0
    vertical.AnchorPoint = Vector2.new(0.5, 0)
    vertical.Size = UDim2.new(0, 1, 1, 0)
    vertical.Visible = false
    vertical.ZIndex = baseZ + 1
    vertical.Parent = folder

    local vMarker = Instance.new("Frame")
    vMarker.Name = "Marker"
    vMarker.BackgroundColor3 = guideColor
    vMarker.BackgroundTransparency = 1
    vMarker.BorderSizePixel = 0
    vMarker.AnchorPoint = Vector2.new(0.5, 0.5)
    vMarker.Position = UDim2.fromScale(0.5, 0.5)
    vMarker.Size = UDim2.fromOffset(5, 5)
    vMarker.ZIndex = baseZ + 2
    createCornerRadius(vMarker, 99)
    vMarker.Parent = vertical

    local horizontal = Instance.new("Frame")
    horizontal.Name = "HorizontalGuide"
    horizontal.BackgroundColor3 = guideColor
    horizontal.BackgroundTransparency = 1
    horizontal.BorderSizePixel = 0
    horizontal.AnchorPoint = Vector2.new(0, 0.5)
    horizontal.Size = UDim2.new(1, 0, 0, 1)
    horizontal.Visible = false
    horizontal.ZIndex = baseZ + 1
    horizontal.Parent = folder

    local hMarker = Instance.new("Frame")
    hMarker.Name = "Marker"
    hMarker.BackgroundColor3 = guideColor
    hMarker.BackgroundTransparency = 1
    hMarker.BorderSizePixel = 0
    hMarker.AnchorPoint = Vector2.new(0.5, 0.5)
    hMarker.Position = UDim2.fromScale(0.5, 0.5)
    hMarker.Size = UDim2.fromOffset(5, 5)
    hMarker.ZIndex = baseZ + 2
    createCornerRadius(hMarker, 99)
    hMarker.Parent = horizontal

    local rig: GuideRig = {
        Folder = folder,
        Vertical = vertical,
        VerticalMarker = vMarker,
        Horizontal = horizontal,
        HorizontalMarker = hMarker,
        HideToken = 0,
    }
    _rigs[host] = rig
    return rig
end

local function tweenProperty(inst: Instance, duration: number, props: { [string]: any })
    local info = TweenInfo.new(duration, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)
    local ok, tween = pcall(function()
        return Services.TweenService:Create(inst, info, props)
    end)
    if ok and tween then
        tween:Play()
    else
        for k, v in pairs(props) do
            (inst :: any)[k] = v
        end
    end
end

local function showAxisLine(
    line: Frame,
    marker: Frame,
    linePos: UDim2,
    markerPos: UDim2,
    color: Color3
)
    line.Position = linePos
    line.BackgroundColor3 = color
    marker.Position = markerPos
    marker.BackgroundColor3 = color

    if not line.Visible then
        line.Visible = true
        line.BackgroundTransparency = 0.85
        marker.BackgroundTransparency = 0.85
    end

    tweenProperty(line, 0.1, { BackgroundTransparency = 0.35 })
    tweenProperty(marker, 0.1, { BackgroundTransparency = 0.1 })
end

local function hideAxisLine(line: Frame, marker: Frame)
    if not line.Visible then
        return
    end
    line.Visible = false
    line.BackgroundTransparency = 1
    marker.BackgroundTransparency = 1
end

--[[
    Resolves snapped parent-local coordinates for a dragged element and updates
    crisp white screen-space anchor guides.
]]
function SmartAlign.Resolve(
    parentHint: Instance?,
    rawLocalX: number,
    rawLocalY: number,
    width: number,
    height: number,
    options: AlignOptions?
): (number, number, boolean, boolean)
    local opts = options or {}
    local host = findScreenGuiAncestor(parentHint)
    local rig = ensureRig(host, opts.ZIndex)
    if not host or not rig then
        return rawLocalX, rawLocalY, false, false
    end

    rig.HideToken += 1

    local vp = getViewportSize()
    local hostAbs = getParentAbs(host)
    local elemParent = if parentHint and parentHint:IsA("ScreenGui")
        then parentHint
        else (if parentHint then parentHint.Parent else host)
    local elemParentAbs = getParentAbs(elemParent)

    -- Convert candidate top-left to host (ScreenGui) coordinates for global guide alignment
    local candHostX = rawLocalX + (elemParentAbs.X - hostAbs.X)
    local candHostY = rawLocalY + (elemParentAbs.Y - hostAbs.Y)

    local threshold = opts.SnapThreshold or 13
    local edgeMargin = opts.EdgeMargin or 16
    local topMargin = opts.TopMargin or 12
    local bottomMargin = opts.BottomMargin or 16
    local useQuarters = if opts.UseQuarters ~= nil then opts.UseQuarters else true
    local lineColor = opts.LineColor or Colors.Accent or Color3.fromRGB(255, 255, 255)

    -- Vertical X targets (targetElemHostX, guideLineHostX)
    local xTargets = {
        { elemX = edgeMargin, lineX = edgeMargin },
        { elemX = math.round((vp.X - width) * 0.5), lineX = math.round(vp.X * 0.5) },
        { elemX = math.round(vp.X - width - edgeMargin), lineX = math.round(vp.X - edgeMargin) },
    }
    if useQuarters then
        table.insert(xTargets, {
            elemX = math.round(vp.X * 0.25 - width * 0.5),
            lineX = math.round(vp.X * 0.25),
        })
        table.insert(xTargets, {
            elemX = math.round(vp.X * 0.75 - width * 0.5),
            lineX = math.round(vp.X * 0.75),
        })
    end

    -- Horizontal Y targets (targetElemHostY, guideLineHostY)
    local yTargets = {
        { elemY = topMargin, lineY = topMargin },
        { elemY = math.round((vp.Y - height) * 0.5), lineY = math.round(vp.Y * 0.5) },
        {
            elemY = math.round(vp.Y - height - bottomMargin),
            lineY = math.round(vp.Y - bottomMargin),
        },
    }
    if useQuarters then
        table.insert(yTargets, {
            elemY = math.round(vp.Y * 0.25 - height * 0.5),
            lineY = math.round(vp.Y * 0.25),
        })
        table.insert(yTargets, {
            elemY = math.round(vp.Y * 0.75 - height * 0.5),
            lineY = math.round(vp.Y * 0.75),
        })
    end

    local bestXDist = threshold + 1
    local bestXTarget: { elemX: number, lineX: number }? = nil
    for _, target in ipairs(xTargets) do
        local dist = math.abs(candHostX - target.elemX)
        if dist < bestXDist then
            bestXDist = dist
            bestXTarget = target
        end
    end

    local bestYDist = threshold + 1
    local bestYTarget: { elemY: number, lineY: number }? = nil
    for _, target in ipairs(yTargets) do
        local dist = math.abs(candHostY - target.elemY)
        if dist < bestYDist then
            bestYDist = dist
            bestYTarget = target
        end
    end

    local snappedHostX = if bestXTarget then bestXTarget.elemX else candHostX
    local snappedHostY = if bestYTarget then bestYTarget.elemY else candHostY
    local snappedX = bestXTarget ~= nil
    local snappedY = bestYTarget ~= nil

    if bestXTarget then
        local markerY = math.clamp(snappedHostY + height * 0.5, 0, vp.Y)
        showAxisLine(
            rig.Vertical,
            rig.VerticalMarker,
            UDim2.fromOffset(bestXTarget.lineX, 0),
            UDim2.fromOffset(0, markerY),
            lineColor
        )
    else
        hideAxisLine(rig.Vertical, rig.VerticalMarker)
    end

    if bestYTarget then
        local markerX = math.clamp(snappedHostX + width * 0.5, 0, vp.X)
        showAxisLine(
            rig.Horizontal,
            rig.HorizontalMarker,
            UDim2.fromOffset(0, bestYTarget.lineY),
            UDim2.fromOffset(markerX, 0),
            lineColor
        )
    else
        hideAxisLine(rig.Horizontal, rig.HorizontalMarker)
    end

    local resolvedLocalX = snappedHostX - (elemParentAbs.X - hostAbs.X)
    local resolvedLocalY = snappedHostY - (elemParentAbs.Y - hostAbs.Y)
    return resolvedLocalX, resolvedLocalY, snappedX, snappedY
end

--[[
    Fades out and hides active smart alignment guide lines cleanly.
]]
function SmartAlign.Hide(parentHint: Instance?)
    local host = findScreenGuiAncestor(parentHint)
    if not host then
        return
    end

    local rig = _rigs[host]
    if not rig then
        return
    end

    rig.HideToken += 1
    local token = rig.HideToken

    for _, pair in ipairs({
        { line = rig.Vertical, marker = rig.VerticalMarker },
        { line = rig.Horizontal, marker = rig.HorizontalMarker },
    }) do
        if pair.line.Visible then
            tweenProperty(pair.line, 0.14, { BackgroundTransparency = 1 })
            tweenProperty(pair.marker, 0.14, { BackgroundTransparency = 1 })
        end
    end

    task.delay(0.15, function()
        if rig.HideToken == token then
            hideAxisLine(rig.Vertical, rig.VerticalMarker)
            hideAxisLine(rig.Horizontal, rig.HorizontalMarker)
        end
    end)
end

function SmartAlign.Cleanup(parentHint: Instance?)
    local host = findScreenGuiAncestor(parentHint)
    if not host then
        return
    end
    local rig = _rigs[host]
    if rig then
        rig.HideToken += 1
        if rig.Folder and rig.Folder.Parent then
            rig.Folder:Destroy()
        end
        _rigs[host] = nil
    end
end

return SmartAlign
