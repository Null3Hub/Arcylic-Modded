--[[
    AcrylicUI - Type Definitions
    Version: 2.0.0
    Author: AcrylicUI Team

    Type definitions for strict type checking across the library.
]]

export type Color3 = Color3
export type UDim2 = UDim2
export type Instance = Instance
export type IconValue = string | number
export type IconDescriptor = {
    Image: IconValue,
    ImageRectOffset: Vector2?,
    ImageRectPosition: Vector2?,
    ImageRectSize: Vector2?,
    Parts: { IconValue }?,
}

export type ThemeColors = {
    Background: Color3,
    Secondary: Color3,
    Border: Color3,
    Text: Color3,
    TextDark: Color3,
    TextFade: Color3,
    Accent: Color3,
    Toggle: {
        Enabled: Color3,
        Disabled: Color3,
        Circle: Color3,
    },
    Notification: {
        Background: Color3,
        Border: Color3,
        Timer: Color3,
    },
    CloseHover: Color3,
    ResizeHandle: Color3,
    Scrollbar: Color3,
}

export type WindowConfig = {
    Title: string?,
    Size: { Width: number, Height: number }?,
    Position: UDim2?,
    Theme: ThemeColors?,
    ToggleKey: Enum.KeyCode?,
    ConfigFolder: string?,
    Parent: Instance?,
    ClampToViewport: boolean?,
    UnlockMouse: boolean?,
}

export type ButtonConfig = {
    Name: string?,
    Description: string?,
    Desc: string?,
    Tooltip: string?,
    Icon: IconValue?,
    Callback: (() -> ())?,
}

export type ToggleConfig = {
    Name: string?,
    Description: string?,
    Desc: string?,
    Tooltip: string?,
    Default: boolean?,
    Flag: string?,
    Callback: ((enabled: boolean) -> ())?,
}

export type CheckboxConfig = {
    Name: string?,
    Description: string?,
    Desc: string?,
    Tooltip: string?,
    Default: boolean?,
    Flag: string?,
    Callback: ((checked: boolean) -> ())?,
}

export type SliderConfig = {
    Name: string?,
    Description: string?,
    Desc: string?,
    Tooltip: string?,
    Min: number?,
    Max: number?,
    Default: number?,
    Increment: number?,
    Flag: string?,
    Callback: ((value: number) -> ())?,
}

export type DropdownConfig = {
    Name: string?,
    Description: string?,
    Desc: string?,
    Tooltip: string?,
    Options: { any }?,
    OptionIcons: { [string]: IconValue }?,
    DefaultOptionIcon: IconValue?,
    Default: string | { string }?,
    MultiSelect: boolean?,
    Search: boolean | string | { Enabled: boolean?, Placeholder: string? }?,
    Flag: string?,
    Callback: ((selected: string | { string }) -> ())?,
}

export type KeybindConfig = {
    Name: string?,
    Description: string?,
    Desc: string?,
    Tooltip: string?,
    Default: Enum.KeyCode?,
    Flag: string?,
    Callback: (() -> ())?,
}

export type ColorPickerConfig = {
    Name: string?,
    Description: string?,
    Desc: string?,
    Tooltip: string?,
    Default: Color3?,
    Flag: string?,
    Callback: ((color: Color3) -> ())?,
}

export type TextBoxConfig = {
    Name: string?,
    Description: string?,
    Desc: string?,
    Tooltip: string?,
    Default: string?,
    Placeholder: string?,
    ClearOnFocus: boolean?,
    NumbersOnly: boolean?,
    Flag: string?,
    Callback: ((text: string, enterPressed: boolean) -> ())?,
}

export type ParagraphConfig = {
    Title: string?,
    Content: string?,
}

export type ImageConfig = {
    Image: string?,
    AspectRatio: (number | string)?,
    Radius: number?,
    ScaleType: Enum.ScaleType?,
}

export type Blockable = {
    Block: (self: Blockable, text: string?) -> (),
    Unblock: (self: Blockable) -> (),
    IsBlocked: (self: Blockable) -> boolean,
}

export type NotificationConfig = {
    Title: string?,
    Description: string?,
    Duration: number?,
    Icon: IconValue?,
}

export type DynamicIslandConfig = {
    Title: string?,
    Icon: IconValue?,
    Executor: string?,
    CustomChip: string?,
    Fps: (number | string)?,
    Ping: (number | string)?,
    Playtime: (number | string)?,
    PlaytimeOffset: number?,
    Duration: number?,
    AnimationDuration: number?,
    Width: number?,
    CompactHeight: number?,
    CornerRadius: number?,
    Position: UDim2?,
    ShowTime: boolean?,
    TimeFormat: string?,
    TimeText: string?,
    ShowFps: boolean?,
    ShowPing: boolean?,
    ShowPlaytime: boolean?,
    ShowExecutor: boolean?,
    AutoTelemetry: boolean?,
    Draggable: boolean?,
    MagneticDocking: boolean?,
    MagneticGap: number?,
    DockEdge: "Top"?,
    IndicatorState: (string | Color3)?,
    Sticky: boolean?,
    Visible: boolean?,
    Parent: Instance?,
    Window: any?,
}

export type DynamicIslandStatusConfig = {
    Title: string?,
    Details: string?,
    Description: string?,
    Desc: string?,
    Message: string?,
    Counters: { string }?,
    Metrics: { string }?,
    Zone: string?,
    Multiplier: string?,
    Rate: string?,
    Items: (string | number)?,
    Npc: string?,
    Duration: number?,
    Sticky: boolean?,
    State: (string | Color3)?,
    IndicatorColor: Color3?,
}

export type DynamicIslandObject = {
    ShowStatus: (self: DynamicIslandObject, statusConfig: DynamicIslandStatusConfig) -> (),
    SetStatus: (self: DynamicIslandObject, statusConfig: DynamicIslandStatusConfig) -> (),
    Collapse: (self: DynamicIslandObject) -> (),
    Configure: (self: DynamicIslandObject, updates: DynamicIslandConfig) -> (),
    SetTitle: (self: DynamicIslandObject, title: string) -> (),
    SetIcon: (self: DynamicIslandObject, icon: IconValue?) -> (),
    SetExecutor: (self: DynamicIslandObject, name: string) -> (),
    SetCustomChip: (self: DynamicIslandObject, text: string?) -> (),
    SetFps: (self: DynamicIslandObject, valueOrText: (number | string)?) -> (),
    SetPing: (self: DynamicIslandObject, valueOrText: (number | string)?) -> (),
    SetPlaytime: (self: DynamicIslandObject, secondsOrText: (number | string)?) -> (),
    ResetPlaytime: (self: DynamicIslandObject) -> (),
    GetPlaytime: (self: DynamicIslandObject) -> number,
    GetFormattedPlaytime: (self: DynamicIslandObject) -> string,
    SetShowFps: (self: DynamicIslandObject, visible: boolean) -> (),
    SetShowPing: (self: DynamicIslandObject, visible: boolean) -> (),
    SetShowPlaytime: (self: DynamicIslandObject, visible: boolean) -> (),
    SetShowExecutor: (self: DynamicIslandObject, visible: boolean) -> (),
    SetAutoTelemetry: (self: DynamicIslandObject, enabled: boolean) -> (),
    SetShowTime: (self: DynamicIslandObject, visible: boolean) -> (),
    SetTimeFormat: (self: DynamicIslandObject, formatPattern: string?) -> (),
    SetTimeText: (self: DynamicIslandObject, overrideText: string?) -> (),
    SetDuration: (self: DynamicIslandObject, seconds: number) -> (),
    SetRemainingTime: (self: DynamicIslandObject, seconds: number) -> (),
    SetSticky: (self: DynamicIslandObject, sticky: boolean) -> (),
    SetAnimationDuration: (self: DynamicIslandObject, seconds: number) -> (),
    SetStatusTitle: (self: DynamicIslandObject, title: string) -> (),
    SetStatusDetails: (
        self: DynamicIslandObject,
        detailsOrStatus: string | DynamicIslandStatusConfig
    ) -> (),
    SetIndicatorState: (self: DynamicIslandObject, stateOrColor: string | Color3) -> (),
    SetWidth: (self: DynamicIslandObject, width: number) -> (),
    SetCompactHeight: (self: DynamicIslandObject, height: number) -> (),
    SetCornerRadius: (self: DynamicIslandObject, radius: number) -> (),
    SetPosition: (self: DynamicIslandObject, position: UDim2) -> (),
    SetDraggable: (self: DynamicIslandObject, enabled: boolean) -> (),
    SetMagneticDocking: (self: DynamicIslandObject, enabled: boolean) -> (),
    SetMagneticGap: (self: DynamicIslandObject, gap: number) -> (),
    SetWindow: (self: DynamicIslandObject, window: any) -> (),
    SetVisible: (self: DynamicIslandObject, visible: boolean) -> (),
    DockTo: (
        self: DynamicIslandObject,
        targetWindow: any?,
        edge: "Top"?,
        instant: boolean?
    ) -> boolean,
    Undock: (self: DynamicIslandObject) -> (),
    ReturnToTopCenter: (self: DynamicIslandObject, animated: boolean?) -> (),
    GetDockedEdge: (self: DynamicIslandObject) -> "Top"?,
    ApplyTheme: (self: DynamicIslandObject) -> (),
    IsExpanded: (self: DynamicIslandObject) -> boolean,
    Destroy: (self: DynamicIslandObject) -> (),
}

export type TrackerMetricConfig = {
    Label: string?,
    Value: (string | number)?,
    Trend: string?,
    TrendPrefix: string?,
}

export type TrackerFooterConfig = {
    Left: string?,
    Center: string?,
    Right: string?,
    Uptime: string?,
    Inventory: string?,
    Status: string?,
}

export type TrackerDockEdge = "Left" | "Right"

export type TrackerCardConfig = {
    Title: string?,
    Subtitle: string?,
    Icon: IconValue?,
    StatusText: string?,
    StatusState: (string | Color3)?,
    Metrics: { TrackerMetricConfig }?,
    Footer: TrackerFooterConfig?,
    UptimeText: string?,
    InventoryText: string?,
    RightFooterText: string?,
    Width: number?,
    CornerRadius: number?,
    Position: UDim2?,
    Draggable: boolean?,
    MagneticDocking: boolean?,
    MagneticGap: number?,
    DockEdge: TrackerDockEdge?,
    Visible: boolean?,
    Parent: Instance?,
    Window: any?,
}

export type TrackerCardObject = {
    SetHeader: (
        self: TrackerCardObject,
        title: string?,
        subtitle: string?,
        icon: IconValue?
    ) -> (),
    SetStatus: (self: TrackerCardObject, text: string, stateOrColor: (string | Color3)?) -> (),
    UpdateMetric: (
        self: TrackerCardObject,
        index: number,
        value: (string | number)?,
        trendText: string?,
        labelText: string?
    ) -> (),
    SetMetrics: (self: TrackerCardObject, metrics: { TrackerMetricConfig }) -> (),
    SetFooter: (
        self: TrackerCardObject,
        leftOrConfig: (string | TrackerFooterConfig)?,
        centerText: string?,
        rightText: string?
    ) -> (),
    SetPosition: (self: TrackerCardObject, position: UDim2) -> (),
    SetWidth: (self: TrackerCardObject, width: number) -> (),
    SetDraggable: (self: TrackerCardObject, enabled: boolean) -> (),
    SetMagneticDocking: (self: TrackerCardObject, enabled: boolean) -> (),
    SetMagneticGap: (self: TrackerCardObject, gap: number) -> (),
    SetVisible: (self: TrackerCardObject, visible: boolean) -> (),
    DockTo: (
        self: TrackerCardObject,
        targetWindow: any?,
        edge: TrackerDockEdge?,
        instant: boolean?
    ) -> (),
    Undock: (self: TrackerCardObject) -> (),
    GetDockedEdge: (self: TrackerCardObject) -> TrackerDockEdge?,
    ApplyTheme: (self: TrackerCardObject) -> (),
    Destroy: (self: TrackerCardObject) -> (),
}

export type Connection = RBXScriptConnection

return nil
