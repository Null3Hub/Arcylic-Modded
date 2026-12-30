local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

while not workspace.CurrentCamera do
    workspace:GetPropertyChangedSignal("CurrentCamera"):Wait()
end

RunService.RenderStepped:Wait()

local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
local previousGui = playerGui:FindFirstChild("AcrylicUI")
if previousGui then
    previousGui:Destroy()
end

for _, child in ipairs(Lighting:GetChildren()) do
    if child.Name:match("^AcrylicBlur") then
        child:Destroy()
    end
end

local camera = workspace.CurrentCamera
if camera then
    for _, child in ipairs(camera:GetChildren()) do
        if child.Name:match("^AcrylicBlur") then
            child:Destroy()
        end
    end
end

local AcrylicUI = require(ReplicatedStorage:WaitForChild("AcrylicUI"))

local window
window = AcrylicUI.CreateWindow({
    Title = "Acrylic UI",
    Subtitle = "acrylic.library",
    SearchPlaceholder = "Search for components...",
    Size = { Width = 760, Height = 520 },
    ClampToViewport = true,
    ConfigFolder = "StudioBentoConfigs",
    ToggleKey = Enum.KeyCode.RightControl,
})

local dynamicIsland = window:CreateDynamicIsland({
    Title = "Acrylic UI",
    Icon = "rbxassetid://72589331068814",
    Duration = 4,
})

local navSection = window:CreateSection("")

local componentsTab = navSection:CreateTab("Components", "grid")
local controlsTab = navSection:CreateTab("Controls", "rbxassetid://10734898355")

-- ============================================================================
-- Components Tab (Reference showcase layout)
-- ============================================================================
local generalSub = componentsTab:CreateSubTab("General")
local visualsSub = componentsTab:CreateSubTab("Visuals")
local subControlsSub = componentsTab:CreateSubTab("Controls")

local statusCard
local trackerCard

local sec1 = generalSub:CreateSection({
    Title = "Basic Elements",
    Icon = "rbxassetid://10734898355",
    Column = 1,
})

sec1:Button({
    Name = "Click Me / Execute",
    Variant = "Primary",
    Icon = "rbxassetid://10734898355",
    Callback = function()
        if statusCard then
            statusCard:SetValue("Execute: Triggered")
        end
        dynamicIsland:ShowStatus({
            Title = "Execution Status",
            Counters = { "Modules: Loaded", "FPS: Unlocked", "Theme: Monochrome" },
            State = "Success",
            Duration = 4,
        })
        window:Notify({
            Title = "Action Executed",
            Description = "Primary action executed successfully.",
            Duration = 2,
        })
    end,
})

sec1:Toggle({
    Name = "Enable ESP",
    Default = true,
    Flag = "DemoEnableESP",
    Callback = function(enabled)
        if statusCard then
            statusCard:SetValue("ESP: " .. (enabled and "Enabled" or "Disabled"))
        end
        dynamicIsland:ShowStatus({
            Title = "ESP Telemetry",
            Counters = {
                if enabled then "State: Active" else "State: Paused",
                "Overlay: Capture-Safe",
                "Range: 350m",
            },
            State = if enabled then "Active" else "Idle",
            Duration = 3,
        })
    end,
})

sec1:Toggle({
    Name = "Auto Farm",
    Default = false,
    Flag = "DemoAutoFarm",
    Callback = function(enabled)
        if statusCard then
            statusCard:SetValue("Auto Farm: " .. (enabled and "Active" or "Idle"))
        end
        if enabled then
            if trackerCard then
                trackerCard:SetStatus("Running", "Running")
            end
            dynamicIsland:ShowStatus({
                Title = "AutoFarm Status",
                Zone = "Zone 4",
                Multiplier = "2x EXP",
                Rate = "4,820 EXP/min",
                Items = 128,
                Npc = "Shadow Sentinel",
                State = "Active",
                Duration = 4,
            })
        else
            if trackerCard then
                trackerCard:SetStatus("Paused", "Paused")
            end
            dynamicIsland:ShowStatus({
                Title = "AutoFarm Status",
                Counters = { "Zone 4", "Paused", "Session: 128 Items" },
                State = "Idle",
                Duration = 3,
            })
        end
    end,
})

sec1:Slider({
    Name = "Walkspeed",
    Min = 16,
    Max = 150,
    Default = 75,
    Increment = 1,
    Flag = "DemoWalkspeed",
    Callback = function(value)
        if statusCard then
            statusCard:SetValue("Walkspeed: " .. tostring(value))
        end
    end,
})

sec1:Keybind({
    Name = "Teleport Bind",
    Default = Enum.KeyCode.F,
    Flag = "DemoTeleportKey",
    Callback = function()
        if statusCard then
            statusCard:SetValue("Teleport Bind [F]")
        end
        window:Notify({
            Title = "Teleport Bind",
            Description = "Triggered teleport keybind action.",
            Duration = 2,
        })
    end,
})

local sec2 = generalSub:CreateSection({
    Title = "Selection & Inputs",
    Icon = "rbxassetid://10723407389",
    Column = 2,
})

sec2:Dropdown({
    Name = "Select Region",
    Options = { "North America", "Europe", "South America", "Asia Pacific" },
    DefaultOptionIcon = "rbxassetid://88132848916505",
    Default = "North America",
    Search = true,
    Flag = "DemoRegion",
    Callback = function(selected)
        if statusCard then
            statusCard:SetValue("Region: " .. tostring(selected))
        end
        dynamicIsland:ShowStatus({
            Title = "Server Region",
            Counters = { "Region: " .. tostring(selected), "Routing: Optimal" },
            State = "Active",
            Duration = 3,
        })
    end,
})

sec2:ColorPicker({
    Name = "Accent Color",
    Default = Color3.fromRGB(255, 255, 255),
    Flag = "DemoAccentColor",
    Callback = function(color)
        AcrylicUI.SetTheme({ Accent = color })
        if statusCard then
            statusCard:SetValue(
                string.format(
                    "RGB(%d,%d,%d)",
                    math.round(color.R * 255),
                    math.round(color.G * 255),
                    math.round(color.B * 255)
                )
            )
        end
    end,
})

sec2:TextBox({
    Name = "Custom Value",
    Placeholder = "Enter value...",
    Flag = "DemoCustomValue",
    Callback = function(text, enterPressed)
        if statusCard and text ~= "" then
            statusCard:SetValue(text)
        end
        if enterPressed then
            window:Notify({
                Title = "Custom Value Saved",
                Description = "Updated active value to: " .. tostring(text),
                Duration = 2,
            })
        end
    end,
})

local sec3 = generalSub:CreateSection({
    Title = "Media & Status",
    Icon = "rbxassetid://10709775704",
    Column = 1,
})
statusCard = sec3:StatusCard({
    Title = "Active Component:",
    Value = "f77319-6-final",
    Height = 62,
})

local sec4 = generalSub:CreateSection({
    Title = "Notes & Info",
    Icon = "rbxassetid://10709775704",
    Column = 2,
})
sec4:Paragraph({
    Title = "Paragraph",
    Content = "This component displays descriptive information, system messages, or changelogs dynamically inside sections.",
})

-- Visuals Sub-Tab (2-Column Section Card Grid + Aligned Rows)
local visSec1 = visualsSub:CreateSection({
    Title = "Player Overlays",
    Icon = "rbxassetid://112235310154264",
    Column = 1,
})
visSec1:Toggle({
    Name = "Show Level",
    Default = true,
    Flag = "VisualLevel",
    Callback = function() end,
})
visSec1:Toggle({
    Name = "Show Distance",
    Default = true,
    Flag = "VisualDistance",
    Callback = function() end,
})
visSec1:Toggle({
    Name = "Player Outline",
    Default = false,
    Flag = "VisualOutline",
    Callback = function() end,
})
visSec1:Checkbox({
    Name = "Team Check",
    Default = true,
    Flag = "VisualTeamCheck",
    Callback = function() end,
})
visSec1:Checkbox({
    Name = "Show Healthbar",
    Default = true,
    Flag = "VisualHealthbar",
    Callback = function() end,
})

local visSec2 = visualsSub:CreateSection({
    Title = "FOV & Rendering",
    Icon = "rbxassetid://10734898355",
    Column = 2,
})
visSec2:Slider({
    Name = "FOV Circle Radius",
    Min = 40,
    Max = 360,
    Default = 140,
    Increment = 5,
    Flag = "VisualFov",
    Callback = function() end,
})
visSec2:Paragraph({
    Title = "Visual Settings",
    Content = "Configure ESP rendering, capture exclusion, and highlight tint colors here.",
})

-- Sub Controls Tab
local subCtrlSec = subControlsSub:CreateSection({
    Title = "Sub-Tab Controls",
    Icon = "rbxassetid://10723356507",
    Column = 1,
})
subCtrlSec:Dropdown({
    Name = "Active Preset",
    Options = { "Legit", "Semi-Rage", "Minimal" },
    Default = "Legit",
    Callback = function() end,
})
subCtrlSec:Button({
    Name = "Reset All Defaults",
    Variant = "Primary",
    Callback = function()
        window:Notify({
            Title = "Defaults Restored",
            Description = "Reset sub-tab controls to defaults.",
            Duration = 2,
        })
    end,
})

-- ============================================================================
-- External Standalone Tracker Card (Controlled via DynamicIsland Gear Button)
-- ============================================================================
local function formatClockHms(totalSeconds: number): string
    local clamped = math.max(0, math.floor(totalSeconds))
    local hrs = math.floor(clamped / 3600)
    local mins = math.floor((clamped % 3600) / 60)
    local secs = clamped % 60
    return string.format("%02dh %02dm %02ds", hrs, mins, secs)
end

local shortJob = if game.JobId ~= "" then string.sub(game.JobId, 1, 8) else "184"
trackerCard = window:CreateTrackerCard({
    Title = "AutoFarm Tracker v2.4",
    Subtitle = "Zone 4: Highlands  •  Server #" .. shortJob,
    StatusText = "Running",
    StatusState = "Running",
    DockEdge = "Right",
    Metrics = {
        { Label = "Farm Rate", Value = "14.2k/h", Trend = "+2.4k vs avg", TrendPrefix = "↗ " },
        {
            Label = "EXP Gained",
            Value = "3.82M",
            Trend = "+18% 2x Multiplier",
            TrendPrefix = "↗ ",
        },
        { Label = "Ping / Latency", Value = "18ms", Trend = "Stable", TrendPrefix = "• " },
        {
            Label = "Total Items",
            Value = "4,528",
            Trend = "+842 this session",
            TrendPrefix = "↗ ",
        },
    },
    UptimeText = "Uptime: 03h 14m 22s",
    InventoryText = "Inventory: 84% full",
    RightFooterText = "Auto-saving...",
})

task.spawn(function()
    while not window._destroyed and trackerCard do
        local serverSec = workspace.DistributedGameTime
        local pingMs = 0
        pcall(function()
            local dp = game:GetService("Stats").Network.ServerStatsItem["Data Ping"]
            pingMs = math.max(0, math.round((dp :: any):GetValue()))
        end)
        trackerCard:UpdateMetric(
            3,
            tostring(pingMs) .. "ms",
            if pingMs < 100 then "• Stable" else "• Elevated"
        )
        trackerCard:SetFooter("Uptime: " .. formatClockHms(serverSec))
        task.wait(1)
    end
end)

-- ============================================================================
-- Controls Tab (2-Column Section Card Grid)
-- ============================================================================
local interactiveSection = controlsTab:CreateSection({
    Title = "Workspace Controls",
    Description = "Aligned label-control rows inside responsive cards.",
    Icon = "rbxassetid://10734898355",
    Column = 1,
})

interactiveSection:Toggle({
    Name = "Auto Sync Workspace",
    Description = "Automatically updates dashboard progress.",
    Default = true,
    Flag = "StudioAutoSync",
    Callback = function(enabled)
        window:Notify({
            Title = "Auto Sync",
            Description = enabled and "Enabled" or "Disabled",
            Duration = 2,
        })
    end,
})

interactiveSection:Slider({
    Name = "Farm Rate Target",
    Description = "Adjust tracker target output (k/h).",
    Min = 5,
    Max = 40,
    Default = 14,
    Increment = 1,
    Flag = "StudioFarmRate",
    Callback = function(value)
        if trackerCard then
            trackerCard:UpdateMetric(1, tostring(value) .. ".2k/h", "+2.4k vs avg")
        end
    end,
})

interactiveSection:TextBox({
    Name = "Custom Label",
    Default = "Acrylic Studio",
    Placeholder = "Enter label...",
    Flag = "StudioCustomLabel",
    Callback = function(text, enterPressed)
        if enterPressed then
            print("[Studio] Label:", text)
        end
    end,
})

local trackerActionsSection = controlsTab:CreateSection({
    Title = "Tracker Output",
    Description = "Quick status & telemetry presets.",
    Icon = "rbxassetid://10723356507",
    Column = 2,
})

trackerActionsSection:Toggle({
    Name = "Highlight Status",
    Default = true,
    Callback = function(enabled)
        if trackerCard then
            trackerCard:SetStatus(enabled and "Running" or "Idle", enabled and "Running" or "Idle")
        end
    end,
})

trackerActionsSection:Button({
    Name = "Test Island Alert",
    Variant = "Primary",
    Callback = function()
        dynamicIsland:ShowStatus({
            Title = "Workspace Test",
            Counters = { "Layout: 2-Column Grid", "Mode: Monochrome" },
            State = "Success",
            Duration = 3,
        })
    end,
})

print("[AcrylicStudioDemo] Acrylic Studio UI started successfully")
