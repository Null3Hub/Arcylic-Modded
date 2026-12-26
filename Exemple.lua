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
local Colors = Library.Colors
local Sizes = Library.Sizes
local Fonts = Library.Fonts
local Create = Library.Utils.Create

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
local MarketplaceService = game:GetService("MarketplaceService")
local RunService = game:GetService("RunService")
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

local function detectExecutorName()
    local env = getExecutorEnv()
    for _, fnName in ipairs({ "identifyexecutor", "getexecutorname" }) do
        local fn = if type(env) == "table" then env[fnName] else nil
        if type(fn) ~= "function" and type(_G) == "table" then
            fn = rawget(_G, fnName)
        end
        if type(fn) == "function" then
            local ok, result = pcall(fn)
            if ok and type(result) == "string" and result ~= "" then
                return result
            end
        end
    end
    if RunService:IsStudio() then
        return "Studio"
    end
    return "Executor"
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
-- ============================================================================
local settingsTab
local trackerCard

local window = Library.CreateWindow({
    Title = "Acrylic UI",
    Subtitle = "acrylic.library",
    ConfigFolder = "ArcylicExecutorExample",
    Logo = "rbxassetid://94586681223401",
    Size = { Width = 760, Height = 520 },
    SettingsCallback = function()
        if settingsTab then
            window:SelectTab(settingsTab)
        end
    end,
    ToggleKey = Enum.KeyCode.RightControl,
    ClampToViewport = true,
})

local dynamicIsland = window:CreateDynamicIsland({
    Title = "Acrylic UI",
    Icon = "rbxassetid://94586681223401",
    Duration = 4,
})

local shortJob = if game.JobId ~= "" then string.sub(game.JobId, 1, 8) else "184"
local executorName = detectExecutorName()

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
    Description = "Press RightControl to toggle. Drag HUD cards to align or dock.",
    Duration = 4,
    Icon = "rbxassetid://10709775704",
})

-- ============================================================================
-- 2. Sidebar Navigation
-- ============================================================================
local navSection = window:CreateSection("")

local dashboardTab = navSection:CreateTab("Dashboard", "rbxassetid://112235310154264")
local componentsTab = navSection:CreateTab("Components", "grid")
local controlsTab = navSection:CreateTab("Controls", "rbxassetid://10734898355")
settingsTab = navSection:CreateTab("Settings", "rbxassetid://11293977610")

-- ============================================================================
-- 3. Dashboard Tab (Welcome Card, Experience / Server Cards, HUD Controls)
-- ============================================================================
local localPlayer = Players.LocalPlayer
local dashRoot = dashboardTab:GetContent()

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
local userIdStr = if localPlayer then tostring(localPlayer.UserId) else "0"
local acctAge = if localPlayer then (tostring(localPlayer.AccountAge) .. "d") else "0d"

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
    Text = if game.PlaceId > 0 then ("Place #" .. tostring(game.PlaceId)) else "Place1 (Studio)",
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
    Name = "WelcomeTitle",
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
local execBadgeStroke = Create.Stroke(execBadge, Colors.Border, 0.12, 1, {
    BorderStrokePosition = Enum.BorderStrokePosition.Inner,
    LineJoinMode = Enum.LineJoinMode.Round,
})
Create.Padding(execBadge, 0, 0, 12, 12)
local execLayout =
    Create.ListLayout(execBadge, 6, Enum.SortOrder.LayoutOrder, Enum.FillDirection.Horizontal)
execLayout.VerticalAlignment = Enum.VerticalAlignment.Center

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
    Name = "Label",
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
    Name = "WelcomeMeta",
    FontFace = Fonts.Regular,
    Text = string.format("•  ID: %s  •  Account: %s", userIdStr, acctAge),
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

-- Game Experience + Live Server Row
local envRow = Create.Instance("Frame", {
    Name = "EnvironmentRow",
    BackgroundTransparency = 1,
    Size = UDim2.new(1, 0, 0, 88),
    Parent = dashRoot,
})

local gameCard = Create.Instance("Frame", {
    Name = "ExperienceCard",
    BackgroundColor3 = Colors.Background,
    BackgroundTransparency = 0.02,
    BorderSizePixel = 0,
    Position = UDim2.fromScale(0, 0),
    Size = UDim2.new(0.5, -5, 1, 0),
    ClipsDescendants = true,
    Parent = envRow,
})
Create.Corner(gameCard, Sizes.Corner.Window or 14)
local gameCardStroke = Create.Stroke(gameCard, Colors.Border, 0.15, 1, {
    BorderStrokePosition = Enum.BorderStrokePosition.Inner,
    LineJoinMode = Enum.LineJoinMode.Round,
})
Create.Gradient(gameCardStroke, {
    Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(185, 185, 185)),
    Rotation = 90,
})
Create.Shadow(gameCard, {
    Transparency = 0.42,
    BlurRadius = 10,
    Offset = UDim2.fromOffset(0, 3),
    ShowBehindParent = false,
})
Create.Padding(gameCard, 12, 12, 14, 14)

local gameThumbFrame = Create.Instance("Frame", {
    Name = "GameThumbFrame",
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
local gameThumbStroke = Create.Stroke(gameThumbFrame, Colors.Border, 0.14, 1)

local gameIconImg = Create.Instance("ImageLabel", {
    Name = "GameThumbnail",
    BackgroundTransparency = 1,
    AnchorPoint = Vector2.new(0.5, 0.5),
    Position = UDim2.fromScale(0.5, 0.5),
    Size = UDim2.fromScale(1, 1),
    ScaleType = Enum.ScaleType.Crop,
    Image = "rbxassetid://94586681223401",
    Parent = gameThumbFrame,
})

local gameNameStr = "Experience"
pcall(function()
    if game.PlaceId > 0 then
        local info = MarketplaceService:GetProductInfo(game.PlaceId)
        if info and type(info.Name) == "string" and info.Name ~= "" then
            gameNameStr = info.Name
            if heroGameNameLbl.Parent then
                heroGameNameLbl.Text = gameNameStr
            end
        end
        gameIconImg.Image = "rbxthumb://type=GameIcon&id="
            .. tostring(game.GameId > 0 and game.GameId or game.PlaceId)
            .. "&w=150&h=150"
    end
end)

local expTag = Create.Instance("TextLabel", {
    Name = "ExperienceTag",
    FontFace = Fonts.Medium,
    Text = "CURRENT EXPERIENCE",
    TextColor3 = Colors.TextDark,
    TextSize = 10,
    TextXAlignment = Enum.TextXAlignment.Left,
    BackgroundTransparency = 1,
    Position = UDim2.fromOffset(70, 4),
    Size = UDim2.new(1, -70, 0, 13),
    Parent = gameCard,
})
local _ = expTag

local expTitle = Create.Instance("TextLabel", {
    Name = "ExperienceName",
    FontFace = Fonts.Bold,
    Text = gameNameStr,
    TextColor3 = Colors.Text,
    TextSize = 14,
    TextXAlignment = Enum.TextXAlignment.Left,
    TextTruncate = Enum.TextTruncate.AtEnd,
    BackgroundTransparency = 1,
    Position = UDim2.fromOffset(70, 21),
    Size = UDim2.new(1, -70, 0, 18),
    Parent = gameCard,
})

local expMeta = Create.Instance("TextLabel", {
    Name = "ExperienceMeta",
    FontFace = Fonts.Light,
    Text = string.format(
        "Place ID: %s  •  Game ID: %s",
        tostring(game.PlaceId),
        tostring(game.GameId)
    ),
    TextColor3 = Colors.TextDark,
    TextSize = 10,
    TextXAlignment = Enum.TextXAlignment.Left,
    TextTruncate = Enum.TextTruncate.AtEnd,
    BackgroundTransparency = 1,
    Position = UDim2.fromOffset(70, 42),
    Size = UDim2.new(1, -70, 0, 14),
    Parent = gameCard,
})

local serverCard = Create.Instance("Frame", {
    Name = "ServerCard",
    BackgroundColor3 = Colors.Background,
    BackgroundTransparency = 0.02,
    BorderSizePixel = 0,
    AnchorPoint = Vector2.new(1, 0),
    Position = UDim2.fromScale(1, 0),
    Size = UDim2.new(0.5, -5, 1, 0),
    ClipsDescendants = true,
    Parent = envRow,
})
Create.Corner(serverCard, Sizes.Corner.Window or 14)
local serverCardStroke = Create.Stroke(serverCard, Colors.Border, 0.15, 1, {
    BorderStrokePosition = Enum.BorderStrokePosition.Inner,
    LineJoinMode = Enum.LineJoinMode.Round,
})
Create.Gradient(serverCardStroke, {
    Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(185, 185, 185)),
    Rotation = 90,
})
Create.Shadow(serverCard, {
    Transparency = 0.42,
    BlurRadius = 10,
    Offset = UDim2.fromOffset(0, 3),
    ShowBehindParent = false,
})
Create.Padding(serverCard, 8, 8, 14, 14)

local function buildServerStatRow(orderIndex, keyText, valueText, hasDivider)
    local rowHeight = 23
    local yPos = (orderIndex - 1) * rowHeight

    local row = Create.Instance("Frame", {
        Name = "StatRow_" .. tostring(orderIndex),
        BackgroundTransparency = 1,
        Position = UDim2.fromOffset(0, yPos),
        Size = UDim2.new(1, 0, 0, rowHeight),
        Parent = serverCard,
    })

    local keyLbl = Create.Instance("TextLabel", {
        Name = "Key",
        FontFace = Fonts.Light,
        Text = keyText,
        TextColor3 = Colors.TextDark,
        TextSize = 11,
        TextXAlignment = Enum.TextXAlignment.Left,
        BackgroundTransparency = 1,
        Size = UDim2.new(0.45, 0, 1, 0),
        Parent = row,
    })
    local _ = keyLbl

    local valLbl = Create.Instance("TextLabel", {
        Name = "Value",
        FontFace = Fonts.Medium,
        Text = valueText,
        TextColor3 = Colors.Text,
        TextSize = 11,
        TextXAlignment = Enum.TextXAlignment.Right,
        TextTruncate = Enum.TextTruncate.AtEnd,
        BackgroundTransparency = 1,
        AnchorPoint = Vector2.new(1, 0),
        Position = UDim2.fromScale(1, 0),
        Size = UDim2.new(0.55, 0, 1, 0),
        Parent = row,
    })

    if hasDivider then
        Create.Instance("Frame", {
            Name = "Divider",
            BackgroundColor3 = Colors.Border,
            BackgroundTransparency = 0.55,
            BorderSizePixel = 0,
            AnchorPoint = Vector2.new(0, 1),
            Position = UDim2.fromScale(0, 1),
            Size = UDim2.new(1, 0, 0, 1),
            Parent = row,
        })
    end

    return valLbl
end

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

local function refreshPlayerCount()
    if playersValLbl and playersValLbl.Parent then
        playersValLbl.Text = tostring(#Players:GetPlayers())
            .. " / "
            .. tostring(Players.MaxPlayers)
    end
end
Players.PlayerAdded:Connect(refreshPlayerCount)
Players.PlayerRemoving:Connect(refreshPlayerCount)

-- Quick External HUD Controls on Dashboard (TrackerCard stays external)
local extHudSection = dashboardTab:CreateSection("EXTERNAL HUD COMPONENTS")
local extHudRow = extHudSection:CreateRow({ 0.34, 0.38, 0.28 })

extHudRow:Toggle({
    Name = "External Tracker",
    Default = true,
    Flag = "ExampleExternalTracker",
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
    Flag = "ExampleTrackerDock",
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

Library.OnThemeChanged(function()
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

-- ============================================================================
-- 4. Components Tab (Sub-Tabs, Bento Rows, Icons, ColorPicker, Image, Runtime API)
-- ============================================================================
local generalSub = componentsTab:CreateSubTab("General")
local visualsSub = componentsTab:CreateSubTab("Visuals")
local runtimeSub = componentsTab:CreateSubTab("Runtime API")

local statusCard
local sec1 = generalSub:CreateSection("SECTION 1: Basic Elements")
local row1 = sec1:CreateRow({ 0.44, 0.28, 0.28 })

local actionButton = row1:Button({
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

local espToggle = row1:Toggle({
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

local autoFarmToggle = row1:Toggle({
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

local row2 = sec1:CreateRow({ 0.54, 0.46 })
local walkSpeedSlider = row2:Slider({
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

local flyKeybind = row2:Keybind({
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

local sec2 = generalSub:CreateSection("SECTION 2: Selection & Inputs")
local row3 = sec2:CreateRow({ 0.5, 0.5 })

local targetDropdown = row3:Dropdown({
    Name = "Select Region",
    Inline = true,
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

local accentPicker = row3:ColorPicker({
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

local row4 = sec2:CreateRow({ 0.5, 0.5 })
local statusBox = row4:TextBox({
    Name = "Custom Value",
    Inline = true,
    Default = "",
    Placeholder = "Enter custom value...",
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

local infoParagraph = row4:Paragraph({
    Title = "Library Info",
    Content = "Version: " .. tostring(libraryInfo.Version) .. "  •  " .. tostring(
        #libraryInfo.Components
    ) .. " Components ready.",
})

local sec3 = generalSub:CreateSection("SECTION 3: Status")
local row5 = sec3:CreateRow({ 0.45, 0.55 })
statusCard = row5:StatusCard({
    Label = "Active Component:",
    Value = "Ready",
})

-- Visuals Sub-Tab (MultiSelect Dropdown + Executor Image Component)
local visSec = visualsSub:CreateSection("SECTION 1: Visuals & Media")
local weaponsDropdown = visSec:Dropdown({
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

local fovSlider = visSec:Slider({
    Name = "FOV Radius",
    Min = 30,
    Max = 360,
    Default = 140,
    Increment = 5,
    Flag = "VisualFov",
    Callback = function() end,
})
local _ = fovSlider

local previewImage = visSec:Image({
    Image = "rbxassetid://10709775704",
    AspectRatio = "16:9",
    Radius = 8,
    ScaleType = Enum.ScaleType.Fit,
})

-- Runtime API Sub-Tab
local runtimeSection = runtimeSub:CreateSection({
    Title = "Programmatic Methods",
    Description = "Set values, block/unblock controls, update HUDs, and manage window state at runtime.",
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

runtimeSection:Button({
    Name = "Reset Theme to Monochrome",
    Callback = function()
        Library.ResetTheme()
        local defaultTheme = Library.GetTheme()
        accentPicker:SetColor(defaultTheme.Accent)
    end,
})

runtimeSection:Button({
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
    Title = "External HUD & Telemetry Controls",
    Description = "Customize DynamicIsland telemetry, docking, and TrackerCard readouts.",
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
    Placeholder = "Update DynamicIsland title on Enter...",
    Callback = function(text, enterPressed)
        if enterPressed and text ~= "" then
            dynamicIsland:Configure({ Title = text })
        end
    end,
})

interactiveSection:Button({
    Name = "Dock DynamicIsland Top",
    Callback = function()
        dynamicIsland:DockTo(window)
    end,
})

interactiveSection:Button({
    Name = "Reset DynamicIsland Center",
    Callback = function()
        dynamicIsland:ReturnToTopCenter(true)
    end,
})

-- ============================================================================
-- 6. Settings Tab (Built-in Config Manager + Manual Config API)
-- ============================================================================
local configSection = settingsTab:CreateConfigSection()

local manualConfigSection = settingsTab:CreateSection({
    Title = "Manual Config API",
    Description = "Direct config save/load/delete and autoload controls.",
})

manualConfigSection:Button({
    Name = "Save ExampleManual",
    Callback = function()
        window:SaveConfig("ExampleManual")
        configSection.RefreshConfigs()
    end,
})

manualConfigSection:Button({
    Name = "Load ExampleManual",
    Callback = function()
        window:LoadConfig("ExampleManual")
    end,
})

manualConfigSection:Button({
    Name = "Print Available Configs",
    Callback = function()
        local configs = window:GetConfigs()
        local message = if #configs > 0 then joinValues(configs) else "No configs found"
        window:Notify({
            Title = "Configs",
            Description = message,
            Duration = 3,
        })
    end,
})

manualConfigSection:Toggle({
    Name = "Manual Auto Save",
    Default = false,
    Callback = function(enabled)
        window:SetAutoSave(enabled)
    end,
})

manualConfigSection:Toggle({
    Name = "Manual Auto Load",
    Default = window:GetAutoLoad(),
    Callback = function(enabled)
        window:SetAutoLoad(enabled)
    end,
})

-- ============================================================================
-- 7. Live Telemetry Loop & Initial Tab Selection
-- ============================================================================
task.spawn(function()
    while uptimeValLbl and uptimeValLbl.Parent do
        local serverSec = workspace.DistributedGameTime
        uptimeValLbl.Text = formatClockHms(serverSec)

        if trackerCard then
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
        end

        task.wait(1)
    end
end)

window:SelectTab(dashboardTab)
