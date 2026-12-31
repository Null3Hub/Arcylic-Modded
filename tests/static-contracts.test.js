const assert = require("node:assert");
const fs = require("node:fs");
const path = require("node:path");

const root = path.resolve(__dirname, "..");

function read(relativePath) {
  return fs.readFileSync(path.join(root, relativePath), "utf8");
}

function assertIncludes(file, text) {
  assert.ok(read(file).includes(text), `${file} should include ${text}`);
}

function assertNotIncludes(file, text) {
  assert.ok(!read(file).includes(text), `${file} should not include ${text}`);
}

function assertOrdered(file, source, before, after) {
  const beforeIndex = source.indexOf(before);
  const afterIndex = source.indexOf(after);
  assert.ok(beforeIndex >= 0, `${file} should include ${before}`);
  assert.ok(afterIndex >= 0, `${file} should include ${after}`);
  assert.ok(beforeIndex < afterIndex, `${file} should place ${before} before ${after}`);
}

for (const windowPath of [
  "src/Core/Window.luau",
  "studio/AcrylicUI/Core/Window.luau",
]) {
  const source = read(windowPath);
  assert.ok(
    source.includes("ConfigEncryption.IsEncrypted(rawData)"),
    `${windowPath} should detect encrypted configs before JSON fallback`,
  );
  assert.ok(
    !source.includes("function Window:Unload"),
    `${windowPath} should expose Destroy as the only window cleanup method`,
  );
  assertIncludes(windowPath, '"MinimizeControlFrame"');
  assertIncludes(windowPath, '"CloseControlFrame"');
  assertIncludes(windowPath, "self._headerSeparator = Create.Instance(\"Frame\"");
  assertIncludes(windowPath, "self._minimizedChangedEvent = Instance.new(\"BindableEvent\")");
  assertIncludes(windowPath, "self._minimizedChangedEvent:Fire(self._minimized)");
  assertIncludes(windowPath, "function Window:GetMinimizedSignal(): RBXScriptSignal");
  assertIncludes(windowPath, "return self._minimizedChangedEvent.Event");
}

for (const windowPath of [
  "src/Core/Window.luau",
  "studio/AcrylicUI/Core/Window.luau",
]) {
  assertIncludes(windowPath, 'Name = "HeaderLogoFrame"');
  assertIncludes(windowPath, 'Name = "HeaderLogo"');
  assertIncludes(windowPath, 'Name = "WelcomeLabel"');
  assertIncludes(windowPath, 'Name = "SubtitleLabel"');
  assertIncludes(windowPath, 'Name = "HeaderSearchFrame"');
  assertIncludes(windowPath, 'Name = "HeaderSearchInput"');
  assertIncludes(windowPath, '"SettingsControlFrame"');
  assertIncludes(windowPath, 'Name = "SettingsIcon"');
  assertIncludes(windowPath, 'Name = "ContentCanvas"');
  assertIncludes(windowPath, 'Name = "DropShadow"');
  assertIncludes(windowPath, "function Window:_ApplySearchFilter");
  assertIncludes(windowPath, "function Window:_CreateSabotageTab()");
  assertIncludes(windowPath, "Position = UDim2.new(0, sidebarWidth, 0, 2)");
  assertIncludes(windowPath, "ScrollBarImageTransparency = 1");
  assertIncludes(windowPath, "Create.ApplyIcon(self._logoIcon, self._logo)");
  assertIncludes(windowPath, "Text = self._title");
  assertIncludes(windowPath, "self._clampToViewport = clampToViewport");
  assertIncludes(windowPath, "ResolveWindowSizes(nil, self._clampToViewport)");
  assertIncludes(windowPath, "WindowLayers.Shadow or 0");
  assertIncludes(windowPath, "function Window:CreateDynamicIsland");
  assertIncludes(windowPath, "function Window:CreateTrackerCard");
  assertIncludes(windowPath, "function Window:SetMagneticGuide");
  assertIncludes(windowPath, "function Window:_SetOpenState");
  assertIncludes(windowPath, '"LeftMagneticGuide"');
  assertIncludes(windowPath, '"RightMagneticGuide"');
  assertNotIncludes(windowPath, "BottomMagneticGuide");
  assertNotIncludes(windowPath, "BottomDragArea");
  assertNotIncludes(windowPath, "_SetupBottomDragHandle");
}

for (const sizesPath of [
  "src/Constants/Sizes.luau",
  "studio/AcrylicUI/Constants/Sizes.luau",
]) {
  assertIncludes(sizesPath, "SidebarWidth = 74");
  assertIncludes(sizesPath, "HeaderHeight = 56");
  assertIncludes(sizesPath, "TopBarControlsWidth = 120");
  assertIncludes(sizesPath, "ControlFrameRightInset = 14");
  assertIncludes(sizesPath, "ControlFrameTop = 14");
  assertIncludes(sizesPath, "ControlFrameButtonWidth = 28");
  assertIncludes(sizesPath, "ControlFrameGap = 4");
  assertIncludes(sizesPath, "ControlFrameHeight = 28");
}

for (const uiRoot of ["src", "studio/AcrylicUI"]) {
  const tabPath = `${uiRoot}/Components/Tab.luau`;
  const contentSectionPath = `${uiRoot}/Components/ContentSection.luau`;
  const bentoPath = `${uiRoot}/Components/Bento.luau`;

  assertIncludes(tabPath, "function Tab:CreateSubTab(name: string)");
  assertIncludes(tabPath, 'Name = "SubTabIndicator"');
  assertIncludes(tabPath, 'Name = "SubTabPills"');
  assertIncludes(tabPath, "function Tab:_SyncSubTabIndicator");
  assertIncludes(tabPath, "function Tab:_AttachPillScrubbing");
  assertIncludes(contentSectionPath, "tab._body or tab._content");
  assertIncludes(contentSectionPath, 'SetAttribute("SectionCardBody", true)');
  assertIncludes(tabPath, "function Tab:CreateRow(config)");
  assertIncludes(tabPath, "function Tab:StatusCard(config)");
  assertIncludes(tabPath, "function Tab:CreateCardRow(config)");
  assertIncludes(tabPath, "function Tab:ItemRow(config)");
  assertIncludes(tabPath, "function Tab:SectionHeader(config)");
  assertIncludes(tabPath, "function Tab:_EnsureSectionGrid");
  assertIncludes(contentSectionPath, "local function formatSectionTitle");
  assertIncludes(contentSectionPath, "function ContentSection:CreateRow(config)");
  assertIncludes(contentSectionPath, "function ContentSection:StatusCard(config)");
  assertIncludes(contentSectionPath, "function ContentSection:CreateCardRow(config)");
  assertIncludes(contentSectionPath, "function ContentSection:ItemRow(config)");
  assertIncludes(bentoPath, "function Bento.CardRow");
  assertIncludes(bentoPath, "function Bento.ItemRow");
  assertIncludes(bentoPath, "function Bento.StatusCard");
  assertIncludes(bentoPath, "function Bento.Row");
  assertIncludes(bentoPath, "function Bento.Columns");
  assertIncludes(bentoPath, "local maxButtonsPerRow = 2");
  assertIncludes(bentoPath, 'Name = "BentoButtonPair"');
  assertIncludes(bentoPath, "local function placeFullWidthElement");
  assertIncludes(`${uiRoot}/Components/Keybind.luau`, "TextTruncate = Enum.TextTruncate.AtEnd");
  assertIncludes(bentoPath, "function Bento.SectionGrid");
  assertIncludes(`${uiRoot}/Utils/Create.luau`, "function Create.IsSectionRowParent");
  assertIncludes(`${uiRoot}/Utils/Create.luau`, "function Create.GetRowTransparencies");
  assertIncludes(`${uiRoot}/Utils/Create.luau`, "function Create.ApplyHighestScreenPriority");
  assertIncludes(`${uiRoot}/Constants/Layers.luau`, "DisplayOrder = 2147483647");
  assertIncludes(`${uiRoot}/Utils/Services.luau`, "GetSafeParent = getSafeParent");
  assertIncludes(`${uiRoot}/Utils/Services.luau`, "SetHiddenProperty = SetHiddenProperty");
  assertIncludes(`${uiRoot}/Core/Window.luau`, "Create.ApplyHighestScreenPriority");
  assertIncludes(`${uiRoot}/Core/Window.luau`, "function Window:_SyncResponsivePadding");
  assertIncludes(`${uiRoot}/Core/Window.luau`, "function Window:_SyncTopBarLayout");
  assertIncludes(`${uiRoot}/Core/Window.luau`, 'Name = "HeaderSearchTrigger"');
  assertIncludes(`${uiRoot}/Core/Window.luau`, "function Window:_OpenSpotlightSearch");
  assertIncludes(`${uiRoot}/Core/Window.luau`, 'Name = "SpotlightSearchOverlay"');
  assertIncludes(`${uiRoot}/Core/Window.luau`, 'Name = "SpotlightInput"');
  assertIncludes(`${uiRoot}/Core/Window.luau`, "function Window:_ApplyMouseUnlockState");
  assertIncludes(`${uiRoot}/Core/Window.luau`, 'Name = "ModalMouseUnlocker"');
  assertIncludes(`${uiRoot}/Core/Window.luau`, 'self._logo = "rbxassetid://72589331068814"');
  assertNotIncludes(`${uiRoot}/Core/Window.luau`, "function Window:Logo(");
  assertIncludes(`${uiRoot}/Components/DynamicIsland.luau`, 'self._icon = "rbxassetid://72589331068814"');
  assertNotIncludes(`${uiRoot}/Components/DynamicIsland.luau`, "function DynamicIsland:SetIcon(");
  assertIncludes(`${uiRoot}/Core/Window.luau`, "rbxthumb://type=GameIcon&id=");
  assertIncludes(`${uiRoot}/Core/Window.luau`, "tostring(game.GameId)");
  assertIncludes(bentoPath, "function row:StatCard");
  assertIncludes(bentoPath, "function row:ActionCard");
  assertIncludes(`${uiRoot}/Components/Button.luau`, 'Variant == "Primary"');
  assertIncludes(`${uiRoot}/Components/Dropdown.luau`, "self._inline");
  assertIncludes(`${uiRoot}/Components/Dropdown.luau`, 'Name = "OptionIcon"');
  assertIncludes(`${uiRoot}/Components/Dropdown.luau`, "BackgroundTransparency = 0");
  assertIncludes(`${uiRoot}/Components/TextBox.luau`, "local inline =");
  assertIncludes(`${uiRoot}/Components/Paragraph.luau`, 'Name = "InfoBadge"');
  assertIncludes(`${uiRoot}/Components/ColorPicker.luau`, 'Name = "SVBox"');
  assertIncludes(`${uiRoot}/Components/ColorPicker.luau`, 'Name = "HueBar"');
  assertIncludes(`${uiRoot}/Components/ColorPicker.luau`, 'Name = "HexInput"');
}

for (const dropdownPath of [
  "src/Components/Dropdown.luau",
  "studio/AcrylicUI/Components/Dropdown.luau",
]) {
  assertIncludes(dropdownPath, "local function IsPointInsideGui");
  assertIncludes(dropdownPath, "Services.UserInputService.InputChanged");
  assertIncludes(dropdownPath, "Enum.UserInputType.MouseWheel");
  assertIncludes(dropdownPath, "self:_ShouldCloseForScrollInput(input)");
  assertIncludes(dropdownPath, "self._window:GetMinimizedSignal()");
  assertIncludes(dropdownPath, "if minimized and self._expanded then");
}

for (const encryptionPath of [
  "src/Utils/ConfigEncryption.luau",
  "studio/AcrylicUI/Utils/ConfigEncryption.luau",
]) {
  assertIncludes(encryptionPath, "function ConfigEncryption.IsEncrypted");
}

for (const typesPath of [
  "src/Types.luau",
  "studio/AcrylicUI/Types.luau",
]) {
  assertIncludes(typesPath, "Parent: Instance?");
  assertIncludes(typesPath, "Search: boolean | string | { Enabled: boolean?, Placeholder: string? }?");
}

assertNotIncludes("README.md", "scripts/build-bundle.ps1");
assertNotIncludes("README.md", "scripts/validate-bundle.ps1");
assertIncludes("README.md", "## UI Elements");
assertIncludes("README.md", "## Exemple");
assertIncludes("README.md", "Exemple.lua");
assertNotIncludes("README.md", "window:Unload");

assertIncludes(".github/workflows/ci.yml", "node tests/static-contracts.test.js");
assertIncludes(".github/workflows/ci.yml", "rojo build default.project.json");
assertIncludes(".github/workflows/ci.yml", "rojo build studio.project.json");
assertIncludes(".github/workflows/ci.yml", "rojo build test.project.json");

assert.ok(fs.existsSync(path.join(root, "tests/smoke.client.luau")));

for (const notificationPath of [
  "src/Core/Notification.luau",
  "studio/AcrylicUI/Core/Notification.luau",
]) {
  const notificationSource = read(notificationPath);

  assertIncludes(notificationPath, 'Name = "Backdrop"');
  assertIncludes(notificationPath, 'Name = "SurfaceBacklight"');
  assertIncludes(notificationPath, 'Name = "IconColumn"');
  assertIncludes(notificationPath, 'Name = "BellIcon"');
  assertIncludes(notificationPath, 'Name = "VerticalSeparator"');
  assertIncludes(notificationPath, 'Name = "TextColumn"');
  assertIncludes(notificationPath, 'Name = "CountdownBadge"');
  assertIncludes(notificationPath, 'Name = "CountdownLabel"');
  assertIncludes(notificationPath, 'Name = "ContentTitle"');
  assertIncludes(notificationPath, 'Name = "ContentText"');
  assertIncludes(notificationPath, "local CARD_MIN_HEIGHT = 76");
  assertIncludes(notificationPath, "local CARD_PADDING_X = 14");
  assertIncludes(notificationPath, "local CARD_PADDING_Y = 14");
  assertIncludes(notificationPath, "local ICON_BOX_SIZE = 36");
  assertIncludes(notificationPath, "local BELL_ICON_SIZE = 18");
  assertIncludes(notificationPath, "local SEPARATOR_WIDTH = 1");
  assertIncludes(notificationPath, "local SEPARATOR_SPACING = 12");
  assertIncludes(notificationPath, "local COUNTDOWN_MIN_WIDTH = 30");
  assertIncludes(notificationPath, "local COUNTDOWN_HEIGHT = 20");
  assertIncludes(notificationPath, "local COUNTDOWN_TOP = 12");
  assertIncludes(notificationPath, "local COUNTDOWN_RIGHT = 14");
  assertIncludes(notificationPath, "local TEXT_SPACING = 3");
  assertIncludes(notificationPath, "local TEXT_COUNTDOWN_GUTTER = 46");
  assertIncludes(notificationPath, "local function BuildHorizontalLayout");
  assertIncludes(notificationPath, "local function ResizeNotification");
  assertIncludes(notificationPath, "math.max(CARD_MIN_HEIGHT");
  assertIncludes(notificationPath, "+ textLayout.AbsoluteContentSize.Y");
  assertIncludes(notificationPath, "AnchorPoint = Vector2.new(1, 0)");
  assertIncludes(notificationPath, "Position = UDim2.new(1, -COUNTDOWN_RIGHT, 0, COUNTDOWN_TOP)");
  assertIncludes(notificationPath, "Size = UDim2.fromOffset(BELL_ICON_SIZE, BELL_ICON_SIZE)");
  assertIncludes(notificationPath, "Size = UDim2.new(0, SEPARATOR_WIDTH, 1, -26)");
  assertIncludes(notificationPath, "BorderStrokePosition = Enum.BorderStrokePosition.Inner");
  assertIncludes(notificationPath, "Create.Gradient(stroke");
  assertIncludes(notificationPath, "Create.Shadow(notification");
  assertIncludes(notificationPath, "TextSize = 10");
  assertIncludes(notificationPath, "Fonts.Medium");
  assertIncludes(notificationPath, "Colors.TextDark");
  assertIncludes(notificationPath, "Text = tostring(math.ceil(duration)) .. \"s\"");
  assertIncludes(notificationPath, "local function StartCountdown");
  assertIncludes(notificationPath, "countdownLabel.Text = remaining .. \"s\"");
  assertIncludes(notificationPath, "countdownLabel.Text = \"0s\"");
  assertIncludes(notificationPath, "StartCountdown(notification, countdownLabel, duration)");
  assertIncludes(notificationPath, "local FAN_MAX = 4");
  assertIncludes(notificationPath, "local FAN_STACK_OFFSET_Y = -12");
  assertIncludes(notificationPath, "local FAN_SCALE_DECREMENT = 0.05");
  assertIncludes(notificationPath, "local function GetViewportWidth");
  assertIncludes(notificationPath, "local function ResolveNotificationWidth");
  assertIncludes(notificationPath, "local function UpdateContainerLayout");
  assertIncludes(notificationPath, "NotificationSizes.SafeMargin or 16");
  assertIncludes(notificationPath, "NotificationSizes.MinWidth or 260");
  assertIncludes(notificationPath, "local NotificationData");
  assertIncludes(notificationPath, "CountdownLabel: TextLabel");
  assertIncludes(notificationPath, "local ClosingNotifications");
  assertIncludes(notificationPath, "AnchorPoint = Vector2.new(0, 1)");
  assertIncludes(notificationPath, "AnchorPoint = Vector2.new(1, 1)");
  assertIncludes(notificationPath, ":GetPropertyChangedSignal(\"ViewportSize\")");
  assertIncludes(notificationPath, "UpdateContainerLayout(container)");
  assertIncludes(notificationPath, "Position = UDim2.new(1, FAN_ENTRY_OFFSET_X, 1, 0)");
  assertIncludes(notificationPath, "Position = UDim2.new(0, 0, 1, targetY)");
  assertIncludes(notificationPath, "Scale = targetScale");
  assertIncludes(notificationPath, "Position = currentPos + UDim2.fromOffset(FAN_EXIT_OFFSET_X, 0)");
  assertIncludes(notificationPath, "UpdateGrouping(container)");
  assertIncludes(notificationPath, "local function TweenFade");
  assertIncludes(notificationPath, "TweenFade(inst, props)");
  assertIncludes(notificationPath, "Services.TweenService:Create(inst, tweenInfo, props)");
  assertIncludes(notificationPath, "local function ApplyNotificationZIndex");
  assertIncludes(notificationPath, "descendant:IsA(\"GuiObject\")");
  assertIncludes(notificationPath, "descendant.ZIndex = baseZIndex + offset");
  assertIncludes(notificationPath, "if ClosingNotifications[notifFrame] then");
  assertOrdered(
    notificationPath,
    notificationSource,
    "if ClosingNotifications[notifFrame] then",
    "local age = count - i",
  );
  assertNotIncludes(notificationPath, 'Name = "WindowTitle"');
  assertNotIncludes(notificationPath, 'Name = "Header"');
  assertNotIncludes(notificationPath, 'Name = "RightSlot"');
  assertNotIncludes(notificationPath, 'Name = "TimerSlot"');
  assertNotIncludes(notificationPath, 'Name = "Timer"');
  assertNotIncludes(notificationPath, 'Name = "Fill"');
  assertNotIncludes(notificationPath, "Text = windowTitle");
  assertNotIncludes(notificationPath, "local HEADER_HEIGHT");
  assertNotIncludes(notificationPath, "local HEADER_PADDING_LEFT");
  assertNotIncludes(notificationPath, "local CONTENT_POSITION_Y");
  assertNotIncludes(notificationPath, "local TIMER_TOP_MARGIN");
  assertNotIncludes(notificationPath, "local TIMER_HEIGHT");
  assertNotIncludes(notificationPath, "BuildHeader");
  assertNotIncludes(notificationPath, "BuildTimer");
  assertNotIncludes(notificationPath, "Tween.Create(timerFill");
  assertNotIncludes(notificationPath, "TimerBar: Frame");
  assertNotIncludes(notificationPath, 'Name = "AppIcon"');
  assertNotIncludes(notificationPath, "windowTitle .. \"  ·  \" .. os.date");
  assertNotIncludes(notificationPath, "GetStackY");
  assertNotIncludes(notificationPath, "Create.ListLayout(notification, 6)");
  assertNotIncludes(notificationPath, "Create.Padding(notification, 10, 10, 10, 10)");
}

for (const fontsPath of [
  "src/Constants/Fonts.luau",
  "studio/AcrylicUI/Constants/Fonts.luau",
]) {
  assertIncludes(fontsPath, "Medium");
}

for (const draggablePath of [
  "src/Utils/Draggable.luau",
  "studio/AcrylicUI/Utils/Draggable.luau",
]) {
  assertIncludes(draggablePath, "Services.UserInputService:GetMouseLocation()");
  assertIncludes(draggablePath, "Services.RunService.RenderStepped:Connect");
  assertIncludes(draggablePath, "IsMouseButtonPressed");
  assertIncludes(draggablePath, "SmartAlign.Resolve");
}

for (const devicePath of [
  "src/Utils/Device.luau",
  "studio/AcrylicUI/Utils/Device.luau",
]) {
  assertIncludes(devicePath, "camera.ViewportSize.X <= 1 or camera.ViewportSize.Y <= 1");
}

{
  assertIncludes("src/Components/Tab.luau", "function Tab:Image");
  assertIncludes("src/Components/ContentSection.luau", "function ContentSection:Image");
  assertIncludes("src/init.luau", "MediaManager");

  const imagePath = "src/Components/Image.luau";
  assertIncludes(imagePath, "function Image:_UpdateHeight()");
  assertIncludes(imagePath, "Enum.AspectType.FitWithinMaxSize");
  assertIncludes(imagePath, "function Image:_ApplySource(source: string)");
  assertIncludes(imagePath, "task.spawn(function()");
  assertIncludes(imagePath, "if self._source ~= \"\" then");
}

{
  const mediaPath = "src/Utils/MediaManager.luau";
  assertIncludes(mediaPath, "local function isValidImageBody(body: any): boolean");
  assertIncludes(mediaPath, "local function hashString(input: string): string");
  assertIncludes(mediaPath, "bit32.bxor");
  assertIncludes(mediaPath, "local map = loadMap()");
  assertIncludes(mediaPath, "pcall(delfile, filePath)");
}

for (const uiRoot of ["src", "studio/AcrylicUI"]) {
  assertIncludes(`${uiRoot}/Utils/Create.luau`, "function Create.Shadow");
  assertIncludes(`${uiRoot}/Utils/Create.luau`, 'pcall(Instance.new, "UIShadow")');
  assertIncludes(`${uiRoot}/Utils/Create.luau`, "function Create.Gradient");
  assertIncludes(`${uiRoot}/Core/BaseComponent.luau`, "Create.Shadow");
  assertIncludes(`${uiRoot}/Core/BaseComponent.luau`, "function BaseComponent:OnThemeChanged");
  assertIncludes(`${uiRoot}/Constants/Colors.luau`, "function Colors:OnThemeChanged");
  assertIncludes(`${uiRoot}/Constants/Colors.luau`, "self.Toggle.Enabled = accent");
  assertIncludes(`${uiRoot}/Constants/Colors.luau`, "self.Success = accent");
  assertIncludes(`${uiRoot}/Components/Toggle.luau`, "self:OnThemeChanged(");
  assertIncludes(`${uiRoot}/Components/Slider.luau`, "self:OnThemeChanged(");
  assertIncludes(`${uiRoot}/Components/Button.luau`, "self:OnThemeChanged(");
  assertIncludes(`${uiRoot}/Components/Tab.luau`, "self:OnThemeChanged(");
  assertIncludes(`${uiRoot}/Components/Dropdown.luau`, "self:OnThemeChanged(");
  assertIncludes(`${uiRoot}/Utils/Create.luau`, "TextTruncate = Enum.TextTruncate.AtEnd");
  assertIncludes(`${uiRoot}/Utils/Tooltip.luau`, "function Tooltip.Attach");
  assertIncludes(`${uiRoot}/Utils/Tooltip.luau`, "function Tooltip.Cleanup");
  assertIncludes(`${uiRoot}/Core/BaseComponent.luau`, "function BaseComponent:BindTooltip");
  assertIncludes(`${uiRoot}/Core/Window.luau`, "Tooltip.Cleanup(self._screenGui)");
  assertIncludes(`${uiRoot}/Core/Window.luau`, "if not Device.IsMobile() then");
  assertIncludes(`${uiRoot}/Core/Window.luau`, "function Window:_RestoreMinimizeHiddenChildren");
  assertIncludes(`${uiRoot}/Core/Window.luau`, "self._minimizeVeil = Create.Instance");
  assertIncludes(`${uiRoot}/Core/Window.luau`, "function Window:GetScale");
  assertIncludes(`${uiRoot}/Core/Window.luau`, "function Window:_UpdateViewportLayout");
  assertIncludes(`${uiRoot}/Utils/Create.luau`, "function Create.FitLabelText");
  assertIncludes(`${uiRoot}/Core/Window.luau`, "function Window:_CreateDashboardTab");
  assertIncludes(`${uiRoot}/Core/Window.luau`, "function Window:_CreateSettingsPage");
  assertIncludes(`${uiRoot}/Core/Window.luau`, "function Window:ToggleSettings");
  assertIncludes(`${uiRoot}/Core/Window.luau`, 'Name = "HeaderLogoFrame"');
  assertIncludes(`${uiRoot}/Components/Section.luau`, "function Section:CreateTab");
  assertIncludes(`${uiRoot}/Components/Checkbox.luau`, "function Checkbox.new");
  assertIncludes(`${uiRoot}/Utils/Device.luau`, "function Device.IsCompactViewport");
  assertIncludes(`${uiRoot}/Components/DynamicIsland.luau`, "function DynamicIsland:_ComputeViewportScale");
  assertIncludes(`${uiRoot}/Components/TrackerCard.luau`, "function TrackerCard:SyncDockedLayout");
  assertIncludes(`${uiRoot}/Constants/Sizes.luau`, "Width = 760");
  assertIncludes(`${uiRoot}/Constants/Sizes.luau`, "Height = 520");
  for (const compName of ["Toggle", "Checkbox", "Button", "Slider", "Keybind", "TextBox", "Dropdown", "ColorPicker"]) {
    assertIncludes(`${uiRoot}/Components/${compName}.luau`, "self:BindTooltip(");
  }

  const islandPath = `${uiRoot}/Components/DynamicIsland.luau`;
  assertIncludes(islandPath, "function DynamicIsland:ShowStatus");
  assertIncludes(islandPath, "function DynamicIsland:ShowControls");
  assertIncludes(islandPath, "function DynamicIsland:ToggleControls");
  assertIncludes(islandPath, "function DynamicIsland:Collapse");
  assertIncludes(islandPath, "function DynamicIsland:ApplyTheme");
  assertIncludes(islandPath, "function DynamicIsland:DockTo");
  assertIncludes(islandPath, "function DynamicIsland:Undock");
  assertIncludes(islandPath, "function DynamicIsland:ReturnToTopCenter");
  assertIncludes(islandPath, "function DynamicIsland:Configure");
  assertIncludes(islandPath, "function DynamicIsland:SetRemainingTime");
  assertIncludes(islandPath, "function DynamicIsland:GetPlaytime");
  assertIncludes(islandPath, "formatPlaytimeChip");
  assertIncludes(islandPath, "BorderStrokePosition.Inner");
  assertIncludes(islandPath, "OnThemeChanged");
  assertIncludes(islandPath, "SmartAlign.Resolve");
  assertNotIncludes(islandPath, 'chosenEdge = "Bottom"');

  const alignPath = `${uiRoot}/Utils/SmartAlign.luau`;
  assertIncludes(alignPath, "function SmartAlign.Resolve");
  assertIncludes(alignPath, "function SmartAlign.Hide");

  const trackerPath = `${uiRoot}/Components/TrackerCard.luau`;
  assertIncludes(trackerPath, "function TrackerCard:SetHeader");
  assertIncludes(trackerPath, "function TrackerCard:SetStatus");
  assertIncludes(trackerPath, "function TrackerCard:UpdateMetric");
  assertIncludes(trackerPath, "function TrackerCard:SetFooter");
  assertIncludes(trackerPath, "function TrackerCard:DockTo");
  assertIncludes(trackerPath, "function TrackerCard:Undock");
  assertIncludes(trackerPath, "SmartAlign.Resolve");
  assertIncludes(trackerPath, "normalizeSideDockEdge");
  assertIncludes(trackerPath, "function TrackerCard:ApplyTheme");
  assertIncludes(trackerPath, "AmbientGlow");

  assertIncludes(`${uiRoot}/init.luau`, "CreateDynamicIsland");
  assertIncludes(`${uiRoot}/init.luau`, "CreateTrackerCard");
}

assertIncludes("studio/AcrylicStudioDemo.client.luau", "window:CreateTrackerCard");
assertNotIncludes("studio/AcrylicStudioDemo.client.luau", "dashboardTab:TrackerCard");

assertIncludes("src.lua.txt", '__modules["Components.Checkbox"]');
assertIncludes("src.lua.txt", '__modules["Components.DynamicIsland"]');
assertIncludes("src.lua.txt", '__modules["Components.TrackerCard"]');
assertIncludes("src.lua.txt", '__modules["Components.Bento"]');
assertIncludes("src.lua.txt", '__modules["Components.Image"]');
assertIncludes("src.lua.txt", '__modules["Utils.SmartAlign"]');
assertIncludes("src.lua.txt", '__modules["Utils.MediaManager"]');
assertNotIncludes("src.lua.txt", "require(script");

for (const sizesPath of [
  "src/Constants/Sizes.luau",
  "studio/AcrylicUI/Constants/Sizes.luau",
]) {
  assertIncludes(sizesPath, "LabelCenterOffset = 10");
  assertIncludes(sizesPath, "Slider = {");
  assertIncludes(sizesPath, "TrackTop = 31");
  assertIncludes(sizesPath, "LabelCenterOffset = 18");
  assertIncludes(sizesPath, "Width = 336");
  assertIncludes(sizesPath, "MinWidth = 260");
  assertIncludes(sizesPath, "Height = 76");
  assertIncludes(sizesPath, "SafeMargin = 16");
  assertIncludes(sizesPath, "RightOffset = 352");
  assertIncludes(sizesPath, "BottomOffset = 24");
}

for (const createPath of [
  "src/Utils/Create.luau",
  "studio/AcrylicUI/Utils/Create.luau",
]) {
  assertIncludes(createPath, "labelCenterOffset: number?");
  assertIncludes(createPath, "-(labelCenterOffset or Constants.Sizes.Component.LabelCenterOffset or 10)");
}

for (const sliderPath of [
  "src/Components/Slider.luau",
  "studio/AcrylicUI/Components/Slider.luau",
]) {
  assertIncludes(sliderPath, "Sizes.Slider.LabelCenterOffset or 18");
  assertIncludes(sliderPath, "Sizes.Slider.TrackTop or 31");
  assertIncludes(sliderPath, "label.TextTruncate = Enum.TextTruncate.AtEnd");
}

for (const tweenPath of [
  "src/Utils/Tween.luau",
  "studio/AcrylicUI/Utils/Tween.luau",
]) {
  assertIncludes(tweenPath, "pcall(function()");
  assertIncludes(tweenPath, "Services.TweenService:Create(instance, tweenInfo, properties)");
  assertIncludes(tweenPath, "if not tween then");
}

assertIncludes("src.lua.txt", '__modules["Utils.Tooltip"]');
