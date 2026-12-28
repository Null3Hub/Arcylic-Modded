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
    Icon = "rbxassetid://94586681223401",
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

local sec1 = generalSub:CreateSection("SECTION 1: Basic Elements")

local row1 = sec1:CreateRow({ 0.5, 0.25, 0.25 })
row1:Button({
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

row1:Toggle({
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

row1:Toggle({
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

local row2 = sec1:CreateRow({ 0.5, 0.5 })
row2:Slider({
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

row2:Keybind({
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

local sec2 = generalSub:CreateSection("SECTION 2: Selection & Inputs")

local row3 = sec2:CreateRow({ 0.5, 0.5 })
row3:Dropdown({
    Name = "Select Region",
    Inline = true,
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

row3:ColorPicker({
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

local _, leftCol, rightCol = sec2:CreateColumns({ 0.5, 0.5 })

leftCol:TextBox({
    Name = "",
    Inline = true,
    Placeholder = "Enter custom value...",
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

local sec3 = leftCol:CreateSection("SECTION 3: Media & Status")
statusCard = sec3:StatusCard({
    Title = "Active Component:",
    Value = "f77319-6-final",
    Width = 148,
    Height = 62,
})

rightCol:Paragraph({
    Title = "Paragraph",
    Content = "This component displays descriptive information, system messages, or changelogs dynamically inside sections.",
})

-- Visuals Sub-Tab (3-Column Narrow Fit + Checkbox Showcase)
local visSec = visualsSub:CreateSection("SECTION 1: Visual Overlays")
local visRow = visSec:CreateRow({ 0.34, 0.33, 0.33 })
visRow:Toggle({
    Name = "Show Level",
    Default = true,
    Flag = "VisualLevel",
    Callback = function() end,
})
visRow:Toggle({
    Name = "Show Distance",
    Default = true,
    Flag = "VisualDistance",
    Callback = function() end,
})
visRow:Toggle({
    Name = "Player Outline",
    Default = false,
    Flag = "VisualOutline",
    Callback = function() end,
})

local visRow2 = visSec:CreateRow({ 0.5, 0.5 })
visRow2:Checkbox({
    Name = "Team Check",
    Default = true,
    Flag = "VisualTeamCheck",
    Callback = function() end,
})
visRow2:Checkbox({
    Name = "Show Healthbar",
    Default = true,
    Flag = "VisualHealthbar",
    Callback = function() end,
})

visSec:Slider({
    Name = "FOV Circle Radius",
    Min = 40,
    Max = 360,
    Default = 140,
    Increment = 5,
    Flag = "VisualFov",
    Callback = function() end,
})
visSec:Paragraph({
    Title = "Visual Settings",
    Content = "Configure ESP rendering, capture exclusion, and highlight tint colors here.",
})

-- Sub Controls Tab
local subCtrlSec = subControlsSub:CreateSection("SECTION 1: Sub-Tab Controls")
subCtrlSec:Dropdown({
    Name = "Active Preset",
    Inline = true,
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
-- Controls Tab (Full-width standard controls)
-- ============================================================================
local interactiveSection = controlsTab:CreateSection({
    Title = "SECTION 1: Workspace Controls",
    Description = "Full-width standard controls reusing the same shared components.",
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

print("[AcrylicStudioDemo] Acrylic Studio UI started successfully")
