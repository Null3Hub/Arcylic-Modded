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
local settingsTab
window = AcrylicUI.CreateWindow({
    Title = "Acrylic UI",
    Subtitle = "acrylic.library",
    SearchPlaceholder = "Search for components...",
    OnSettings = function()
        if settingsTab then
            window:SelectTab(settingsTab)
        end
    end,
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

local dashboardTab = navSection:CreateTab("Dashboard", "rbxassetid://112235310154264")
local componentsTab = navSection:CreateTab("Components", "grid")
local controlsTab = navSection:CreateTab("Controls", "rbxassetid://10734898355")
settingsTab = navSection:CreateTab("Settings", "rbxassetid://11293977610")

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

-- Visuals Sub-Tab
local visSec = visualsSub:CreateSection("SECTION 1: Visual Overlays")
local visRow = visSec:CreateRow({ 0.5, 0.5 })
visRow:Toggle({
    Name = "Show Corner Boxes",
    Default = true,
    Flag = "VisualBoxes",
    Callback = function() end,
})
visRow:Toggle({
    Name = "Render Distance",
    Default = true,
    Flag = "VisualDistance",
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
-- Dashboard Tab (Hub Welcome Profile, Server/Experience Info & Tracker Card)
-- ============================================================================
local MarketplaceService = game:GetService("MarketplaceService")
local Create = AcrylicUI.Utils.Create
local Colors = AcrylicUI.Colors
local Fonts = AcrylicUI.Fonts
local Sizes = AcrylicUI.Sizes

local function detectDemoExecutor(): string
    local ok, res = pcall(function()
        local genvFn = rawget(_G, "getgenv")
        local env = if type(genvFn) == "function" then genvFn() else _G
        local identify = rawget(_G, "identifyexecutor")
            or (env and rawget(env, "identifyexecutor"))
            or rawget(_G, "getexecutorname")
            or (env and rawget(env, "getexecutorname"))
        if type(identify) == "function" then
            return identify()
        end
        return nil
    end)
    if ok and type(res) == "string" and res ~= "" then
        return res
    end
    return if RunService:IsStudio() then "Studio" else "Roblox"
end

local function formatClockHms(totalSeconds: number): string
    local clamped = math.max(0, math.floor(totalSeconds))
    local hrs = math.floor(clamped / 3600)
    local mins = math.floor((clamped % 3600) / 60)
    local secs = clamped % 60
    return string.format("%02dh %02dm %02ds", hrs, mins, secs)
end

local localPlayer = Players.LocalPlayer
local executorName = detectDemoExecutor()
local dashRoot = dashboardTab:GetContent()

-- 1. Welcome to Hub Hero Banner (Current Game, Greeting, Executor Pill, Metadata & Avatar Bust)
local heroWrapper = Create.Instance("Frame", {
    Name = "HubWelcomeWrapper",
    BackgroundTransparency = 1,
    BorderSizePixel = 0,
    Size = UDim2.new(1, 0, 0, 174),
    ClipsDescendants = false,
    Parent = dashRoot,
})

local heroCard = Create.Instance("Frame", {
    Name = "HubWelcomeCard",
    BackgroundColor3 = Colors.Background,
    BackgroundTransparency = 0.02,
    BorderSizePixel = 0,
    Position = UDim2.fromOffset(0, 26),
    Size = UDim2.new(1, 0, 0, 148),
    ClipsDescendants = false,
    Parent = heroWrapper,
})
Create.Corner(heroCard, Sizes.Corner.Window or 14)
local heroStroke = Create.Stroke(heroCard, Colors.Border, 0.15, 1, {
    BorderStrokePosition = Enum.BorderStrokePosition.Inner,
    LineJoinMode = Enum.LineJoinMode.Round,
})
Create.Gradient(heroStroke, {
    Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(185, 185, 185)),
    Rotation = 90,
})
Create.Shadow(heroCard, {
    Transparency = 0.42,
    BlurRadius = 12,
    Offset = UDim2.fromOffset(0, 4),
    ShowBehindParent = false,
})

local heroGlowClip = Create.Instance("Frame", {
    Name = "HeroGlowClip",
    BackgroundTransparency = 1,
    BorderSizePixel = 0,
    Size = UDim2.fromScale(1, 1),
    ClipsDescendants = true,
    ZIndex = 1,
    Parent = heroCard,
})
Create.Corner(heroGlowClip, Sizes.Corner.Window or 14)

local heroAmbientWash = Create.Instance("Frame", {
    Name = "AmbientWash",
    BackgroundColor3 = Color3.fromRGB(255, 255, 255),
    BackgroundTransparency = 0,
    BorderSizePixel = 0,
    Size = UDim2.fromScale(1, 1),
    ZIndex = 1,
    Parent = heroGlowClip,
})
Create.Corner(heroAmbientWash, Sizes.Corner.Window or 14)
Create.Instance("UIGradient", {
    Color = ColorSequence.new(Color3.fromRGB(220, 228, 240), Color3.fromRGB(255, 255, 255)),
    Transparency = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 1),
        NumberSequenceKeypoint.new(0.38, 0.99),
        NumberSequenceKeypoint.new(0.62, 0.95),
        NumberSequenceKeypoint.new(0.82, 0.89),
        NumberSequenceKeypoint.new(1, 0.94),
    }),
    Rotation = 0,
    Parent = heroAmbientWash,
})

local playerAvatarImg = Create.Instance("ImageLabel", {
    Name = "PlayerAvatar",
    BackgroundTransparency = 1,
    AnchorPoint = Vector2.new(1, 1),
    Position = UDim2.new(1, -14, 1, -1),
    Size = UDim2.fromOffset(180, 180),
    ScaleType = Enum.ScaleType.Fit,
    ZIndex = 4,
    Parent = heroCard,
})

if localPlayer then
    task.spawn(function()
        local ok, thumb = pcall(function()
            return Players:GetUserThumbnailAsync(
                localPlayer.UserId,
                Enum.ThumbnailType.AvatarBust,
                Enum.ThumbnailSize.Size420x420
            )
        end)
        if ok and thumb and thumb ~= "" and playerAvatarImg.Parent then
            playerAvatarImg.Image = thumb
        end
    end)
end

local displayName = if localPlayer and localPlayer.DisplayName ~= ""
    then localPlayer.DisplayName
    elseif localPlayer then localPlayer.Name
    else "Player"
local userIdText = if localPlayer then tostring(localPlayer.UserId) else "0"
local accountAgeText = if localPlayer then (tostring(localPlayer.AccountAge) .. "d") else "0d"
local initialGameName = if game.PlaceId > 0
    then ("Place #" .. tostring(game.PlaceId))
    else "Place1 (Studio)"

local heroLeft = Create.Instance("Frame", {
    Name = "HeroContent",
    BackgroundTransparency = 1,
    BorderSizePixel = 0,
    Position = UDim2.fromOffset(22, 16),
    Size = UDim2.new(1, -214, 1, -32),
    ZIndex = 3,
    Parent = heroCard,
})

local heroGameNameLbl = Create.Instance("TextLabel", {
    Name = "HeroGameName",
    FontFace = Fonts.Medium,
    Text = initialGameName,
    TextColor3 = Colors.TextDark,
    TextSize = 13,
    TextXAlignment = Enum.TextXAlignment.Left,
    TextTruncate = Enum.TextTruncate.AtEnd,
    BackgroundTransparency = 1,
    Position = UDim2.fromOffset(0, 0),
    Size = UDim2.new(1, 0, 0, 18),
    Parent = heroLeft,
})

local welcomeTitleLbl = Create.Instance("TextLabel", {
    Name = "WelcomeHubTitle",
    FontFace = Fonts.Bold,
    Text = "Welcome to Acrylic Hub,\n" .. displayName,
    TextColor3 = Colors.Text,
    TextSize = 21,
    LineHeight = 1.12,
    TextWrapped = true,
    TextXAlignment = Enum.TextXAlignment.Left,
    TextYAlignment = Enum.TextYAlignment.Top,
    BackgroundTransparency = 1,
    Position = UDim2.fromOffset(0, 26),
    Size = UDim2.new(1, 0, 0, 52),
    Parent = heroLeft,
})

local heroBottomRow = Create.Instance("Frame", {
    Name = "HeroBottomRow",
    BackgroundTransparency = 1,
    BorderSizePixel = 0,
    AnchorPoint = Vector2.new(0, 1),
    Position = UDim2.new(0, 0, 1, 0),
    Size = UDim2.new(1, 0, 0, 28),
    Parent = heroLeft,
})
local heroBottomLayout =
    Create.ListLayout(heroBottomRow, 10, Enum.SortOrder.LayoutOrder, Enum.FillDirection.Horizontal)
heroBottomLayout.VerticalAlignment = Enum.VerticalAlignment.Center

local execBadge = Create.Instance("Frame", {
    Name = "ExecutorBadge",
    BackgroundColor3 = Colors.Secondary,
    BackgroundTransparency = 0.04,
    BorderSizePixel = 0,
    AutomaticSize = Enum.AutomaticSize.X,
    Size = UDim2.fromOffset(0, 28),
    LayoutOrder = 1,
    Parent = heroBottomRow,
})
Create.Corner(execBadge, Sizes.Corner.Full or 100)
local execBadgeStroke = Create.Stroke(execBadge, Colors.Border, 0.15, 1, {
    BorderStrokePosition = Enum.BorderStrokePosition.Inner,
    LineJoinMode = Enum.LineJoinMode.Round,
})
Create.Padding(execBadge, 0, 0, 12, 12)
local execBadgeLayout =
    Create.ListLayout(execBadge, 6, Enum.SortOrder.LayoutOrder, Enum.FillDirection.Horizontal)
execBadgeLayout.VerticalAlignment = Enum.VerticalAlignment.Center

local execDot = Create.Instance("Frame", {
    Name = "Dot",
    BackgroundColor3 = Colors.Accent,
    BorderSizePixel = 0,
    Size = UDim2.fromOffset(6, 6),
    LayoutOrder = 1,
    Parent = execBadge,
})
Create.Corner(execDot, Sizes.Corner.Full or 100)

local execBadgeLbl = Create.Instance("TextLabel", {
    Name = "Text",
    FontFace = Fonts.Medium,
    Text = "Executor: " .. executorName,
    TextColor3 = Colors.Text,
    TextSize = 11,
    BackgroundTransparency = 1,
    AutomaticSize = Enum.AutomaticSize.X,
    Size = UDim2.fromOffset(0, 28),
    LayoutOrder = 2,
    Parent = execBadge,
})

local welcomeMetaLbl = Create.Instance("TextLabel", {
    Name = "PlayerMeta",
    FontFace = Fonts.Regular,
    Text = "•  ID: " .. userIdText .. "  •  Account: " .. accountAgeText,
    TextColor3 = Colors.TextDark,
    TextSize = 11,
    TextXAlignment = Enum.TextXAlignment.Left,
    TextYAlignment = Enum.TextYAlignment.Center,
    TextTruncate = Enum.TextTruncate.AtEnd,
    BackgroundTransparency = 1,
    AutomaticSize = Enum.AutomaticSize.X,
    Size = UDim2.fromOffset(0, 28),
    LayoutOrder = 2,
    Parent = heroBottomRow,
})

-- 2. Experience Info & Live Server Stats Row
local envRow = Create.Instance("Frame", {
    Name = "EnvironmentRow",
    BackgroundTransparency = 1,
    Size = UDim2.new(1, 0, 0, 84),
    Parent = dashRoot,
})

local gameCard = Create.Instance("Frame", {
    Name = "ExperienceCard",
    BackgroundColor3 = Colors.Background,
    BackgroundTransparency = 0.02,
    BorderSizePixel = 0,
    Size = UDim2.new(0.52, -5, 1, 0),
    Parent = envRow,
})
Create.Corner(gameCard, Sizes.Corner.Window or 14)
local gameCardStroke = Create.Stroke(gameCard, Colors.Border, 0.15, 1, {
    BorderStrokePosition = Enum.BorderStrokePosition.Inner,
    LineJoinMode = Enum.LineJoinMode.Round,
})
Create.Shadow(gameCard, {
    Transparency = 0.42,
    BlurRadius = 10,
    Offset = UDim2.fromOffset(0, 3),
    ShowBehindParent = false,
})
Create.Padding(gameCard, 12, 12, 14, 14)

local gameThumbFrame = Create.Instance("Frame", {
    Name = "GameThumbBox",
    BackgroundColor3 = Colors.Secondary,
    BackgroundTransparency = 0.04,
    BorderSizePixel = 0,
    AnchorPoint = Vector2.new(0, 0.5),
    Position = UDim2.new(0, 0, 0.5, 0),
    Size = UDim2.fromOffset(58, 58),
    ClipsDescendants = true,
    Parent = gameCard,
})
Create.Corner(gameThumbFrame, Sizes.Corner.Large or 10)
local gameThumbStroke = Create.Stroke(gameThumbFrame, Colors.Border, 0.15, 1)

local gameThumbImg = Create.Instance("ImageLabel", {
    Name = "GameIcon",
    BackgroundTransparency = 1,
    Size = UDim2.fromScale(1, 1),
    ScaleType = Enum.ScaleType.Crop,
    Image = "rbxassetid://94586681223401",
    Parent = gameThumbFrame,
})

Create.Instance("TextLabel", {
    Name = "Caption",
    FontFace = Fonts.Medium,
    Text = "CURRENT EXPERIENCE",
    TextColor3 = Colors.TextFade,
    TextSize = 9,
    TextXAlignment = Enum.TextXAlignment.Left,
    BackgroundTransparency = 1,
    Position = UDim2.fromOffset(70, 5),
    Size = UDim2.new(1, -70, 0, 13),
    Parent = gameCard,
})

local expTitle = Create.Instance("TextLabel", {
    Name = "GameName",
    FontFace = Fonts.Bold,
    Text = if game.PlaceId > 0 then ("Place #" .. tostring(game.PlaceId)) else "Place1 (Studio)",
    TextColor3 = Colors.Text,
    TextSize = 14,
    TextXAlignment = Enum.TextXAlignment.Left,
    TextTruncate = Enum.TextTruncate.AtEnd,
    BackgroundTransparency = 1,
    Position = UDim2.fromOffset(70, 20),
    Size = UDim2.new(1, -70, 0, 19),
    Parent = gameCard,
})

local expMeta = Create.Instance("TextLabel", {
    Name = "GameMeta",
    FontFace = Fonts.Light,
    Text = "Place ID: " .. tostring(game.PlaceId) .. "  •  Roblox Studio",
    TextColor3 = Colors.TextDark,
    TextSize = 11,
    TextXAlignment = Enum.TextXAlignment.Left,
    TextTruncate = Enum.TextTruncate.AtEnd,
    BackgroundTransparency = 1,
    Position = UDim2.fromOffset(70, 41),
    Size = UDim2.new(1, -70, 0, 15),
    Parent = gameCard,
})

if game.PlaceId > 0 then
    gameThumbImg.Image = "rbxthumb://type=GameIcon&id=" .. tostring(game.PlaceId) .. "&w=150&h=150"
    task.spawn(function()
        local ok, info = pcall(function()
            return MarketplaceService:GetProductInfoAsync(game.PlaceId)
        end)
        if ok and type(info) == "table" then
            if info.Name then
                local resolvedName = tostring(info.Name)
                if expTitle.Parent then
                    expTitle.Text = resolvedName
                end
                if heroGameNameLbl.Parent then
                    heroGameNameLbl.Text = resolvedName
                end
            end
            if expMeta.Parent then
                local creator = if info.Creator and info.Creator.Name
                    then tostring(info.Creator.Name)
                    else "Unknown"
                expMeta.Text = "Place ID: " .. tostring(game.PlaceId) .. "  •  " .. creator
            end
        end
    end)
end

-- Right Card: Live Server Metrics (Players Online, Server Uptime, Session Instance)
local serverCard = Create.Instance("Frame", {
    Name = "ServerCard",
    BackgroundColor3 = Colors.Background,
    BackgroundTransparency = 0.02,
    BorderSizePixel = 0,
    AnchorPoint = Vector2.new(1, 0),
    Position = UDim2.fromScale(1, 0),
    Size = UDim2.new(0.48, -5, 1, 0),
    Parent = envRow,
})
Create.Corner(serverCard, Sizes.Corner.Window or 14)
local serverCardStroke = Create.Stroke(serverCard, Colors.Border, 0.15, 1, {
    BorderStrokePosition = Enum.BorderStrokePosition.Inner,
    LineJoinMode = Enum.LineJoinMode.Round,
})
Create.Shadow(serverCard, {
    Transparency = 0.42,
    BlurRadius = 10,
    Offset = UDim2.fromOffset(0, 3),
    ShowBehindParent = false,
})
Create.Padding(serverCard, 8, 8, 14, 14)

local function buildServerStatRow(
    order: number,
    labelTxt: string,
    initialVal: string,
    showDivider: boolean
): TextLabel
    local row = Create.Instance("Frame", {
        Name = "Row_" .. tostring(order),
        BackgroundTransparency = 1,
        Position = UDim2.new(0, 0, 0, (order - 1) * 23),
        Size = UDim2.new(1, 0, 0, 22),
        Parent = serverCard,
    })

    local keyLbl = Create.Instance("TextLabel", {
        Name = "Key",
        FontFace = Fonts.Medium,
        Text = labelTxt,
        TextColor3 = Colors.TextDark,
        TextSize = 11,
        TextXAlignment = Enum.TextXAlignment.Left,
        BackgroundTransparency = 1,
        Size = UDim2.new(0.48, 0, 1, 0),
        Parent = row,
    })
    local _ = keyLbl

    local valLbl = Create.Instance("TextLabel", {
        Name = "Value",
        FontFace = Fonts.Bold,
        Text = initialVal,
        TextColor3 = Colors.Text,
        TextSize = 12,
        TextXAlignment = Enum.TextXAlignment.Right,
        TextTruncate = Enum.TextTruncate.AtEnd,
        BackgroundTransparency = 1,
        AnchorPoint = Vector2.new(1, 0),
        Position = UDim2.fromScale(1, 0),
        Size = UDim2.new(0.52, 0, 1, 0),
        Parent = row,
    })

    if showDivider then
        Create.Instance("Frame", {
            Name = "Divider",
            BackgroundColor3 = Colors.Border,
            BackgroundTransparency = 0.3,
            BorderSizePixel = 0,
            Position = UDim2.new(0, 0, 1, -1),
            Size = UDim2.new(1, 0, 0, 1),
            Parent = row,
        })
    end

    return valLbl
end

local shortJob = if game.JobId ~= "" then string.sub(game.JobId, 1, 8) else "Local"
local playersValLbl = buildServerStatRow(
    1,
    "Players Online",
    tostring(#Players:GetPlayers()) .. " / " .. tostring(Players.MaxPlayers),
    true
)
local uptimeValLbl =
    buildServerStatRow(2, "Server Uptime", formatClockHms(workspace.DistributedGameTime), true)
local serverInfoValLbl =
    buildServerStatRow(3, "Server / Client", "#" .. shortJob .. "  •  " .. executorName, false)
local _ = serverInfoValLbl

local function refreshPlayerCount()
    if playersValLbl and playersValLbl.Parent then
        playersValLbl.Text = tostring(#Players:GetPlayers())
            .. " / "
            .. tostring(Players.MaxPlayers)
    end
end
Players.PlayerAdded:Connect(refreshPlayerCount)
Players.PlayerRemoving:Connect(refreshPlayerCount)

-- 3. Dashboard Quick Controls for External HUD Components (TrackerCard stays external)
local extHudSection = dashboardTab:CreateSection("EXTERNAL HUD COMPONENTS")
local extHudRow = extHudSection:CreateRow({ 0.34, 0.38, 0.28 })

extHudRow:Toggle({
    Name = "External Tracker",
    Default = true,
    Flag = "DemoExternalTracker",
    Callback = function(enabled)
        if trackerCard then
            trackerCard:SetVisible(enabled)
        end
    end,
})

extHudRow:Dropdown({
    Name = "Tracker Dock",
    Inline = true,
    Options = { "Right", "Left", "Float" },
    Default = "Right",
    Flag = "DemoTrackerDock",
    Callback = function(mode)
        if not trackerCard then
            return
        end
        if mode == "Left" then
            trackerCard:DockTo(window, "Left")
        elseif mode == "Right" then
            trackerCard:DockTo(window, "Right")
        else
            trackerCard:Undock()
        end
    end,
})

extHudRow:Button({
    Name = "Peek Island",
    Variant = "Secondary",
    Callback = function()
        dynamicIsland:ShowStatus({
            Title = "External HUD Ready",
            Zone = "Zone 4",
            Rate = "14.2k/h",
            Items = 4528,
            State = "Active",
            Duration = 4,
        })
    end,
})

-- External Standalone Monochrome Tracker Card (Right / Left Magnetic Dockable HUD)
trackerCard = window:CreateTrackerCard({
    Title = "AutoFarm Tracker v2.4",
    Subtitle = "Zone 4: Highlands  •  Server #"
        .. (if shortJob == "Local" then "184" else shortJob),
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

AcrylicUI.OnThemeChanged(function()
    if heroCard and heroCard.Parent then
        heroCard.BackgroundColor3 = Colors.Background
        heroStroke.Color = Colors.Border
        heroGameNameLbl.TextColor3 = Colors.TextDark
        welcomeTitleLbl.TextColor3 = Colors.Text
        welcomeMetaLbl.TextColor3 = Colors.TextDark
        execBadge.BackgroundColor3 = Colors.Secondary
        execBadgeStroke.Color = Colors.Border
        execDot.BackgroundColor3 = Colors.Accent
        execBadgeLbl.TextColor3 = Colors.Text
    end
    if gameCard and gameCard.Parent then
        gameCard.BackgroundColor3 = Colors.Background
        gameCardStroke.Color = Colors.Border
        gameThumbFrame.BackgroundColor3 = Colors.Secondary
        gameThumbStroke.Color = Colors.Border
        expTitle.TextColor3 = Colors.Text
        expMeta.TextColor3 = Colors.TextDark
    end
    if serverCard and serverCard.Parent then
        serverCard.BackgroundColor3 = Colors.Background
        serverCardStroke.Color = Colors.Border
        playersValLbl.TextColor3 = Colors.Text
        uptimeValLbl.TextColor3 = Colors.Text
        serverInfoValLbl.TextColor3 = Colors.Text
    end
end)

task.spawn(function()
    while uptimeValLbl and uptimeValLbl.Parent do
        local serverSec = workspace.DistributedGameTime
        uptimeValLbl.Text = formatClockHms(serverSec)

        if trackerCard then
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
        end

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

-- ============================================================================
-- Settings Tab (Reuses built-in ConfigSection)
-- ============================================================================
settingsTab:CreateConfigSection()

window:SelectTab(dashboardTab)
print("[AcrylicStudioDemo] Acrylic Studio UI started successfully")
