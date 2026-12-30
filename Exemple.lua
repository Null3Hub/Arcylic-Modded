--[[
    Arcylic-Modded Full UI Executor Example

    This file is intended for executor/loadstring usage only.
    For Roblox Studio or published games, use require(...) instead of loadstring.
]]

local LIBRARY_URL =
    "https://raw.githubusercontent.com/Null3Hub/Arcylic-Modded/refs/heads/main/src.lua.txt"

local function getExecutorEnv()
    local genv = if type(_G) == "table" then rawget(_G, "getgenv") else nil
    if type(genv) == "function" then
        local ok, env = pcall(genv)
        if ok and type(env) == "table" then
            return env
        end
    end

    return _G
end

local function getRequestFunction()
    local env = getExecutorEnv()
    if type(env) ~= "table" then
        return nil
    end

    if type(env.request) == "function" then
        return env.request
    end
    if type(env.http_request) == "function" then
        return env.http_request
    end
    if type(env.syn) == "table" and type(env.syn.request) == "function" then
        return env.syn.request
    end
    if type(env.http) == "table" and type(env.http.request) == "function" then
        return env.http.request
    end

    return nil
end

local function fetchLibrary(url)
    local httpGet = game["HttpGet"]
    if type(httpGet) == "function" then
        local ok, body = pcall(httpGet, game, url, true)
        if ok and type(body) == "string" and body ~= "" then
            return body
        end
    end

    local request = getRequestFunction()
    if request then
        local ok, response = pcall(request, {
            Url = url,
            Method = "GET",
        })

        if ok then
            if
                type(response) == "table"
                and type(response.Body) == "string"
                and response.Body ~= ""
            then
                return response.Body
            end
            if type(response) == "string" and response ~= "" then
                return response
            end
        end
    end

    error(
        "[AcrylicUI] Seu executor nao disponibilizou game:HttpGet/request para baixar a library.",
        2
    )
end

local function loadLibrary(url)
    local compile = loadstring
    if type(compile) ~= "function" and type(_G) == "table" then
        compile = rawget(_G, "load")
    end
    if type(compile) ~= "function" then
        error("[AcrylicUI] Seu executor nao disponibilizou loadstring/load.", 2)
    end

    local source = fetchLibrary(url)
    local chunk, compileError = compile(source)
    if type(chunk) ~= "function" then
        error("[AcrylicUI] Falha ao compilar src.lua.txt: " .. tostring(compileError), 2)
    end

    local ok, libraryOrError = pcall(chunk)
    if not ok then
        error("[AcrylicUI] Falha ao inicializar src.lua.txt: " .. tostring(libraryOrError), 2)
    end

    return libraryOrError
end

local Library = loadLibrary(LIBRARY_URL)

Library.AddIcons("example", {
    layered = {
        Image = "rbxassetid://10709775704",
        ImageRectSize = Vector2.new(0, 0),
        ImageRectPosition = Vector2.new(0, 0),
        Parts = { "layered-overlay" },
    },
    ["layered-overlay"] = "rbxassetid://10734898355",
})

local Players = game:GetService("Players")
local Stats = game:GetService("Stats")

local function joinValues(values)
    if type(values) ~= "table" then
        return tostring(values)
    end

    local parts = {}
    for _, value in ipairs(values) do
        table.insert(parts, tostring(value))
    end

    return table.concat(parts, ", ")
end

local function getHumanoid()
    local player = Players.LocalPlayer
    local character = player and player.Character
    if not character then
        return nil
    end

    return character:FindFirstChildOfClass("Humanoid")
end

local function formatClockHms(totalSeconds)
    local whole = math.max(0, math.floor(totalSeconds))
    local hrs = math.floor(whole / 3600)
    local mins = math.floor((whole % 3600) / 60)
    local secs = whole % 60
    return string.format("%02dh %02dm %02ds", hrs, mins, secs)
end

-- Start with factory monochrome theme; customizable anytime via Library.SetTheme(...)
Library.ResetTheme()

local libraryInfo = Library.GetInfo()
local themeSnapshot = Library.GetTheme()

-- ============================================================================
-- 1. Main Window + Standalone External HUDs (DynamicIsland & TrackerCard)
--    Dashboard & UI Settings (topbar gear) are built-in & immutable.
-- ============================================================================
local trackerCard

local window = Library.CreateWindow({
    Title = "Acrylic UI",
    Subtitle = "acrylic.library",
    ConfigFolder = "ArcylicExecutorExample",
    Logo = "rbxassetid://72589331068814",
    Size = { Width = 760, Height = 520 },
    ToggleKey = Enum.KeyCode.RightControl,
    ClampToViewport = true,
})

local dynamicIsland = window:CreateDynamicIsland({
    Title = "Acrylic UI",
    Icon = "rbxassetid://72589331068814",
    Duration = 4,
})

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
    UptimeText = "Uptime: 00h 00m 00s",
    InventoryText = "Inventory: 84% full",
    RightFooterText = "Auto-saving...",
})

window:Notify({
    Title = "Arcylic Loaded",
    Description = "Press RightControl to toggle. Use the Dynamic Island gear button for HUD controls.",
    Duration = 4,
    Icon = "rbxassetid://10709775704",
})

-- ============================================================================
-- 2. Sidebar Navigation (Dashboard & Topbar Settings are built automatically)
-- ============================================================================
local navSection = window:CreateSection("")

local componentsTab = navSection:CreateTab("Components", "grid")
local controlsTab = navSection:CreateTab("Controls", "rbxassetid://10734898355")

-- ============================================================================
-- 3. Components Tab (Sub-Tabs, Bento Rows, Icons, Checkbox, ColorPicker, Image)
-- ============================================================================
local generalSub = componentsTab:CreateSubTab("General")

local visualsSub = componentsTab:CreateSubTab("Visuals")
local runtimeSub = componentsTab:CreateSubTab("Runtime API")

local statusCard
local sec1 = generalSub:CreateSection({
    Title = "Basic Elements",
    Icon = "rbxassetid://10734898355",
    Column = 1,
})

local actionButton = sec1:Button({
    Name = "Run Action",
    Tooltip = "Executes the primary hub action and pushes Dynamic Island telemetry.",
    Variant = "Primary",
    Icon = "example:layered",
    Callback = function()
        if statusCard then
            statusCard:SetValue("Action: Executed")
        end
        dynamicIsland:ShowStatus({
            Title = "Execution Status",
            Counters = { "Modules: Loaded", "HUD: External", "Theme: Active" },
            State = "Success",
            Duration = 4,
        })
        window:Notify({
            Title = "Action Executed",
            Description = "Primary action callback fired.",
            Duration = 2,
        })
    end,
})

local espToggle = sec1:Toggle({
    Name = "Enable ESP",
    Default = true,
    Flag = "EnableESP",
    Callback = function(enabled)
        if statusCard then
            statusCard:SetValue("ESP: " .. (enabled and "Enabled" or "Disabled"))
        end
        dynamicIsland:ShowStatus({
            Title = "ESP Telemetry",
            Counters = {
                if enabled then "State: Active" else "State: Paused",
                "Overlay: Clean",
                "Range: 350m",
            },
            State = if enabled then "Active" else "Idle",
            Duration = 3,
        })
    end,
})

local autoFarmToggle = sec1:Toggle({
    Name = "Auto Farm",
    Default = false,
    Flag = "AutoFarm",
    Callback = function(enabled)
        if statusCard then
            statusCard:SetValue("Auto Farm: " .. (enabled and "Active" or "Idle"))
        end
        if trackerCard then
            trackerCard:SetStatus(
                if enabled then "Running" else "Paused",
                if enabled then "Running" else "Paused"
            )
        end
        dynamicIsland:ShowStatus({
            Title = "AutoFarm Status",
            Zone = "Zone 4",
            Multiplier = "2x EXP",
            Rate = "4,820 EXP/min",
            Items = 128,
            Npc = "Shadow Sentinel",
            State = if enabled then "Active" else "Idle",
            Duration = 4,
        })
    end,
})

local walkSpeedSlider = sec1:Slider({
    Name = "Walkspeed",
    Min = 16,
    Max = 200,
    Default = 16,
    Increment = 1,
    Flag = "WalkSpeed",
    Callback = function(value)
        if statusCard then
            statusCard:SetValue("Speed: " .. tostring(value))
        end
        local humanoid = getHumanoid()
        if humanoid then
            humanoid.WalkSpeed = value
        end
    end,
})

local flyKeybind = sec1:Keybind({
    Name = "Teleport Bind",
    Default = Enum.KeyCode.F,
    Flag = "FlyKeybind",
    Callback = function()
        if statusCard then
            statusCard:SetValue("Keybind: Triggered")
        end
        window:Notify({
            Title = "Keybind",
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

local targetDropdown = sec2:Dropdown({
    Name = "Select Region",
    Options = { "North America", "Europe", "South America", "Asia Pacific" },
    DefaultOptionIcon = "rbxassetid://88132848916505",
    Default = "North America",
    Search = true,
    Flag = "TargetRegion",
    Callback = function(selected)
        if statusCard then
            statusCard:SetValue("Region: " .. tostring(selected))
        end
    end,
})

local accentPicker = sec2:ColorPicker({
    Name = "Accent Color",
    Default = themeSnapshot.Accent,
    Flag = "AccentColor",
    Callback = function(color)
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
        Library.SetTheme({
            Accent = color,
            Toggle = {
                Enabled = color,
            },
            Notification = {
                Timer = color,
            },
        })
    end,
})

local statusBox = sec2:TextBox({
    Name = "Custom Value",
    Default = "",
    Placeholder = "Enter value...",
    Flag = "StatusMessage",
    Callback = function(text, enterPressed)
        if enterPressed and text ~= "" then
            if statusCard then
                statusCard:SetValue(text)
            end
            window:Notify({
                Title = "Status Updated",
                Description = text,
                Duration = 2,
            })
        end
    end,
})

local infoParagraph = sec2:Paragraph({
    Title = "Library Info",
    Content = "Version: " .. tostring(libraryInfo.Version) .. "  •  " .. tostring(
        #libraryInfo.Components
    ) .. " Components ready.",
})

local sec3 = generalSub:CreateSection({
    Title = "Status",
    Icon = "rbxassetid://10709775704",
    Column = 1,
})
statusCard = sec3:StatusCard({
    Label = "Active Component:",
    Value = "Ready",
})

-- Visuals Sub-Tab (2-Column Section Card Grid + Checkbox + MultiSelect Dropdown + Executor Image)
local visSec = visualsSub:CreateSection({
    Title = "Player Overlays",
    Icon = "rbxassetid://112235310154264",
    Column = 1,
})
visSec:Toggle({
    Name = "Show Level",
    Default = true,
    Flag = "VisualShowLevel",
    Callback = function() end,
})
visSec:Toggle({
    Name = "Show Distance",
    Default = true,
    Flag = "VisualShowDistance",
    Callback = function() end,
})
visSec:Toggle({
    Name = "Player Outline",
    Default = false,
    Flag = "VisualPlayerOutline",
    Callback = function() end,
})
visSec:Checkbox({
    Name = "Team Check",
    Default = true,
    Flag = "VisualTeamCheck",
    Callback = function() end,
})
visSec:Checkbox({
    Name = "Show Healthbar",
    Default = true,
    Flag = "VisualHealthbar",
    Callback = function() end,
})

local visMediaSec = visualsSub:CreateSection({
    Title = "Weapons & Media",
    Icon = "rbxassetid://10734898355",
    Column = 2,
})

local weaponsDropdown = visMediaSec:Dropdown({
    Name = "Allowed Weapons",
    Description = "Multi-select dropdown with icons and search.",
    Options = { "Sword", "Bow", "Magic", "Melee" },
    DefaultOptionIcon = "rbxassetid://88132848916505",
    Default = { "Sword", "Bow" },
    MultiSelect = true,
    Search = true,
    Flag = "AllowedWeapons",
    Callback = function(selected)
        print("Allowed weapons:", joinValues(selected))
    end,
})

local fovSlider = visMediaSec:Slider({
    Name = "FOV Radius",
    Min = 30,
    Max = 360,
    Default = 140,
    Increment = 5,
    Flag = "VisualFov",
    Callback = function() end,
})
local _ = fovSlider

local previewImage = visMediaSec:Image({
    Image = "rbxassetid://10709775704",
    AspectRatio = "16:9",
    Radius = 8,
    ScaleType = Enum.ScaleType.Fit,
})

-- Runtime API Sub-Tab (2-Column Section Card Grid)
local runtimeSection = runtimeSub:CreateSection({
    Title = "Programmatic Methods",
    Description = "Set values and update controls at runtime.",
    Icon = "rbxassetid://10734898355",
    Column = 1,
})

runtimeSection:Button({
    Name = "Set Example Values",
    Variant = "Primary",
    Callback = function()
        espToggle:SetValue(true)
        autoFarmToggle:SetValue(true)
        walkSpeedSlider:SetValue(32)
        targetDropdown:SetValue("South America")
        weaponsDropdown:SetValue({ "Sword", "Magic" })
        flyKeybind:SetKey(Enum.KeyCode.G)
        accentPicker:SetColor(Color3.fromRGB(255, 255, 255))
        statusBox:SetText("Updated from code")
        actionButton:SetText("Updated Action")
        infoParagraph:SetTitle("Runtime API Updated")
        infoParagraph:SetContent("Updated programmatically at " .. os.date("%X"))
        previewImage:SetImage("rbxassetid://10734898355")
        previewImage:SetAspectRatio("4:3")
        previewImage:SetRadius(10)
    end,
})

runtimeSection:Button({
    Name = "Block Showcase Controls",
    Callback = function()
        autoFarmToggle:Block("Blocked by example")
        walkSpeedSlider:Block("Blocked by example")
        targetDropdown:Block("Blocked by example")
        weaponsDropdown:Block("Blocked by example")
        flyKeybind:Block("Blocked by example")
        accentPicker:Block("Blocked by example")
        statusBox:Block("Blocked by example")
        actionButton:Block("Blocked by example")

        window:Notify({
            Title = "Controls Blocked",
            Description = "Slider blocked: " .. tostring(walkSpeedSlider:IsBlocked()),
            Duration = 3,
        })
    end,
})

runtimeSection:Button({
    Name = "Unblock Showcase Controls",
    Callback = function()
        autoFarmToggle:Unblock()
        walkSpeedSlider:Unblock()
        targetDropdown:Unblock()
        weaponsDropdown:Unblock()
        flyKeybind:Unblock()
        accentPicker:Unblock()
        statusBox:Unblock()
        actionButton:Unblock()
    end,
})

local runtimeWindowSec = runtimeSub:CreateSection({
    Title = "Theme & Window API",
    Description = "Runtime theme, search, and visibility helpers.",
    Icon = "rbxassetid://10723356507",
    Column = 2,
})

runtimeWindowSec:Button({
    Name = "Reset Theme to Monochrome",
    Callback = function()
        Library.ResetTheme()
        local defaultTheme = Library.GetTheme()
        accentPicker:SetColor(defaultTheme.Accent)
    end,
})

runtimeWindowSec:Button({
    Name = "Open Spotlight Search",
    Callback = function()
        window:OpenSearch()
    end,
})

runtimeWindowSec:Button({
    Name = "Toggle Window For One Second",
    Callback = function()
        window:Toggle()
        task.delay(1, function()
            window:Toggle()
        end)
    end,
})

-- ============================================================================
-- 5. Controls Tab (Live DynamicIsland & External Tracker Controls)
-- ============================================================================
local interactiveSection = controlsTab:CreateSection({
    Title = "Telemetry & HUD Controls",
    Description = "Customize DynamicIsland title and TrackerCard rate.",
    Icon = "rbxassetid://10734898355",
    Column = 1,
})

interactiveSection:Slider({
    Name = "Tracker Farm Rate",
    Min = 1,
    Max = 40,
    Default = 14,
    Increment = 1,
    Flag = "ExampleFarmRate",
    Callback = function(value)
        if trackerCard then
            trackerCard:UpdateMetric(1, tostring(value) .. ".2k/h", "+2.4k vs avg")
        end
    end,
})

interactiveSection:TextBox({
    Name = "Custom Island Title",
    Default = "",
    Placeholder = "Update title on Enter...",
    Callback = function(text, enterPressed)
        if enterPressed and text ~= "" then
            dynamicIsland:Configure({ Title = text })
        end
    end,
})

local hudDockSection = controlsTab:CreateSection({
    Title = "Docking & Positioning",
    Description = "Dock or recenter the external DynamicIsland HUD.",
    Icon = "rbxassetid://10723356507",
    Column = 2,
})

hudDockSection:Button({
    Name = "Dock DynamicIsland Top",
    Callback = function()
        dynamicIsland:DockTo(window)
    end,
})

hudDockSection:Button({
    Name = "Reset DynamicIsland Center",
    Callback = function()
        dynamicIsland:ReturnToTopCenter(true)
    end,
})

-- ============================================================================
-- 5. Live Telemetry Loop (Dashboard & Settings UI are built into the Window)
-- ============================================================================
task.spawn(function()
    while not window._destroyed and trackerCard do
        local serverSec = workspace.DistributedGameTime
        local pingMs = 0
        pcall(function()
            local dp = Stats.Network.ServerStatsItem["Data Ping"]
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
