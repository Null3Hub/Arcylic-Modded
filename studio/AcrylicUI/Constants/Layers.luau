--[[
    AcrylicUI - ZIndex Layer Constants

    Named ZIndex defaults for overlays and popup controls.
]]

local Layers = {
    DisplayOrder = 2147483647,

    Window = {
        Shadow = 0,
        Container = 1,
        TopBarDragArea = 5,
        TopBarControls = 6,
        PopupLayer = 900,
        ResizeHandle = 1000,
        DockGuide = 1002,
    },

    Dropdown = {
        Base = 1,
        Label = 1,
        Display = 2,
        ToggleButton = 3,
        Open = 10,
        Options = 100,
    },

    Blocker = {
        Overlay = 1000,
        Label = 1001,
    },

    ColorPicker = {
        Palette = 2000,
    },

    TrackerCard = {
        Container = 2950,
    },

    DynamicIsland = {
        Container = 3000,
    },

    Tooltip = {
        Container = 5000,
    },
}

return Layers
