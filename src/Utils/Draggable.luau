--[[
    AcrylicUI - Draggable Utility

    Makes UI elements draggable with mouse and touch support.
]]

local Services = require(script.Parent.Services)
local SmartAlign = require(script.Parent.SmartAlign)

local Draggable = {}

export type DraggableConnection = {
    Disconnect: () -> (),
}

export type DraggableOptions = {
    SmartAlign: boolean?,
    AlignOptions: SmartAlign.AlignOptions?,
}

--[[
    Makes a frame draggable with optional magnetic screen alignment guides.

    @param frame GuiObject - The frame to make draggable
    @param handle GuiObject? - Optional handle element (defaults to frame)
    @param options DraggableOptions? - Optional smart alignment configuration
    @return DraggableConnection - Connection object to disconnect
]]
function Draggable.Enable(
    frame: GuiObject,
    handle: GuiObject?,
    options: DraggableOptions?
): DraggableConnection
    local targetHandle = handle or frame
    local resolvedOptions = options or {}
    local enableAlign = if resolvedOptions.SmartAlign ~= nil
        then resolvedOptions.SmartAlign
        else true

    local dragging = false
    local dragStartPos: Vector2
    local startFramePos: UDim2
    local startLocalPos: Vector2
    local scaleOrigin: Vector2
    local activeTouchInput: InputObject?
    local renderConn: RBXScriptConnection?
    local endConn: RBXScriptConnection?

    local connections: { RBXScriptConnection } = {}

    local function stopDrag()
        local wasDragging = dragging
        dragging = false
        activeTouchInput = nil
        if renderConn then
            renderConn:Disconnect()
            renderConn = nil
        end
        if endConn then
            endConn:Disconnect()
            endConn = nil
        end
        if wasDragging and enableAlign then
            SmartAlign.Hide(frame)
        end
    end

    local function applyDelta(deltaX: number, deltaY: number)
        local rawLocalX = startLocalPos.X + deltaX
        local rawLocalY = startLocalPos.Y + deltaY

        if enableAlign then
            local absSize = frame.AbsoluteSize
            local snappedX, snappedY = SmartAlign.Resolve(
                frame,
                rawLocalX,
                rawLocalY,
                absSize.X,
                absSize.Y,
                resolvedOptions.AlignOptions
            )
            frame.Position = UDim2.new(
                startFramePos.X.Scale,
                snappedX - scaleOrigin.X,
                startFramePos.Y.Scale,
                snappedY - scaleOrigin.Y
            )
            return
        end

        frame.Position = UDim2.new(
            startFramePos.X.Scale,
            startFramePos.X.Offset + deltaX,
            startFramePos.Y.Scale,
            startFramePos.Y.Offset + deltaY
        )
    end

    local function onInputBegan(input: InputObject)
        if
            input.UserInputType ~= Enum.UserInputType.MouseButton1
            and input.UserInputType ~= Enum.UserInputType.Touch
        then
            return
        end

        stopDrag()
        dragging = true
        startFramePos = frame.Position
        local parentAbs = if frame.Parent and frame.Parent:IsA("GuiBase2d")
            then frame.Parent.AbsolutePosition
            else Vector2.zero
        startLocalPos = frame.AbsolutePosition - parentAbs
        scaleOrigin = Vector2.new(
            startLocalPos.X - startFramePos.X.Offset,
            startLocalPos.Y - startFramePos.Y.Offset
        )

        if input.UserInputType == Enum.UserInputType.MouseButton1 then
            dragStartPos = Services.UserInputService:GetMouseLocation()
            local lastMousePos = dragStartPos

            renderConn = Services.RunService.RenderStepped:Connect(function()
                if not dragging then
                    return
                end
                if
                    not Services.UserInputService:IsMouseButtonPressed(
                        Enum.UserInputType.MouseButton1
                    )
                then
                    stopDrag()
                    return
                end

                local currentPos = Services.UserInputService:GetMouseLocation()
                if currentPos ~= lastMousePos then
                    lastMousePos = currentPos
                    local delta = currentPos - dragStartPos
                    applyDelta(delta.X, delta.Y)
                end
            end)
        else
            activeTouchInput = input
            dragStartPos = Vector2.new(input.Position.X, input.Position.Y)
        end

        local dragInputRef = input
        endConn = Services.UserInputService.InputEnded:Connect(function(endInput)
            if endInput == dragInputRef then
                stopDrag()
            end
        end)
    end

    table.insert(connections, targetHandle.InputBegan:Connect(onInputBegan))

    table.insert(
        connections,
        Services.UserInputService.InputChanged:Connect(function(input: InputObject)
            if
                dragging
                and activeTouchInput
                and input == activeTouchInput
                and input.UserInputType == Enum.UserInputType.Touch
            then
                applyDelta(input.Position.X - dragStartPos.X, input.Position.Y - dragStartPos.Y)
            end
        end)
    )

    return {
        Disconnect = function()
            stopDrag()
            for _, connection in ipairs(connections) do
                connection:Disconnect()
            end
            table.clear(connections)
        end,
    }
end

return Draggable
