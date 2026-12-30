--[[
    AcrylicUI - Size Constants

    Dimension constants for UI components.
    All values are in pixels unless otherwise specified.
]]

local Sizes = {
    -- Window dimensions
    Window = {
        Width = 760,
        Height = 520,
    },

    WindowChrome = {
        MinMobileWidth = 320,
        MinMobileHeight = 240,
        MobileViewportMargin = 24,
        DesktopViewportMargin = 40,
        HeaderHeight = 56,
        ContentTop = 56,
        SidebarWidth = 74,
        ContentLeft = 74,
        CanvasMarginRight = 14,
        CanvasMarginBottom = 14,
        CanvasCorner = 14,
        ContentScrollbarThickness = 3,
        TitleX = 60,
        TitleY = 12,
        TitleWidth = 110,
        TitleHeight = 18,
        ControlTop = 14,
        ControlSize = 15,
        ControlFrameRightInset = 14,
        ControlFrameTop = 14,
        ControlFrameButtonWidth = 28,
        ControlFrameGap = 4,
        ControlFrameHeight = 28,
        ControlFrameAvatarGap = 10,
        ControlFrameSeparatorWidth = 1,
        ControlFrameSeparatorHeight = 20,
        MinimizeRightOffset = 35,
        MinimizeClickWidth = 21,
        CloseRightOffset = 10,
        TopBarControlsWidth = 120,
        ResizeOffset = 5,
        ResizeWidth = 62,
        ResizeHeight = 60,
        DockGuideWidth = 124,
        DockGuideCapturedWidth = 172,
        DockGuideHeight = 3,
        DockGuideOffset = 5,
        SideDockGuideWidth = 3,
        SideDockGuideHeight = 124,
        SideDockGuideCapturedHeight = 172,
        MagneticGap = 6,
        ShadowSpread = 47,
        ShadowOffsetY = 2,
        MobileToggleSize = 50,
        MobileToggleCorner = 25,
        MobileToggleX = 15,
        MobileToggleYOffset = -25,
        MobileTapThreshold = 10,
    },

    -- Minimum window size (for resizing)
    MinWindow = {
        Width = 420,
        Height = 340,
    },

    -- Responsive 2-column section card grid thresholds
    SectionGrid = {
        CollapseWidth = 460,
        WideThreshold = 600,
        ColumnGap = 12,
        CompactColumnGap = 8,
        RowGap = 12,
        CompactRowGap = 8,
    },

    -- Maximum window size (for resizing)
    MaxWindow = {
        Width = 1280,
        Height = 820,
    },

    -- Toggle switch dimensions
    Toggle = {
        Width = 36,
        Height = 20,
        Circle = 14,
        Padding = 3,
        RightOffset = 46,
        VerticalOffset = 10,
        LabelRightPadding = 64,
        CompactWidth = 32,
        CompactHeight = 18,
        CompactCircle = 12,
        CompactRightOffset = 40,
        CompactLabelRightPadding = 50,
    },

    -- Checkbox dimensions
    Checkbox = {
        Size = 18,
        RightOffset = 28,
        LabelRightPadding = 40,
    },

    -- Button dimensions
    Button = {
        Height = 40,
        IconSize = 16,
        IconRightOffset = 28,
        LabelRightPadding = 50,
    },

    -- Slider dimensions
    Slider = {
        Height = 46,
        HeightWithDescription = 60,
        LabelCenterOffset = 18,
        TrackHeight = 5,
        ThumbSize = 12,
        LabelWidth = 104,
        ValueWidth = 44,
        ValueRightOffset = 56,
        DescriptionRightPadding = 72,
        TrackHorizontalPadding = 12,
        TrackTop = 31,
        TrackTopWithDescription = 45,
        HeaderTop = 7,
        HeaderTopWithDescription = 6,
        DescriptionTop = 24,
    },

    -- Dropdown dimensions
    Dropdown = {
        Height = 40,
        HeightWithDescription = 50,
        OptionHeight = 30,
        MaxVisibleOptions = 5,
        DisplayWidth = 135,
        DisplayHeight = 26,
        DisplayRightOffset = 145,
        PopupOverlap = 1,
        ScrollbarThickness = 3,
        LabelWidth = 200,
        LabelRightPadding = 162,
        DescriptionRightPadding = 162,
        SelectedLabelRightPadding = 32,
        SelectedLabelPadding = 10,
        ArrowRightOffset = 20,
        ArrowSize = 12,
        ArrowVerticalOffset = 6,
        SearchHeight = 34,
        SearchIconSize = 16,
        SearchIconLeft = 10,
        SearchTextLeft = 34,
        SearchSeparatorHeight = 1,
        EmptyHeight = 42,
        OptionIconSize = 14,
        OptionIconLeft = 12,
        OptionTextLeft = 36,
        OptionTextRightPadding = 10,
    },

    -- Tab dimensions
    Tab = {
        Width = 64,
        Height = 54,
        IconSize = 20,
        IconLeft = 19,
        TextLeft = 4,
        TextRightPadding = 8,
        TextPaddingRight = 0,
        ContentPadding = 12,
        SectionHeight = 24,
    },

    Section = {
        FrameRightPadding = 0,
        HeaderHeight = 0,
        LayoutPadding = 6,
        LabelLeft = 4,
        LabelRightPadding = 8,
        ArrowRightOffset = 14,
        ArrowSize = 12,
        ArrowVerticalOffset = 6,
        TabsIndent = 0,
    },

    -- Color picker dimensions
    ColorPicker = {
        Width = 160,
        Height = 115,
        HeightWithDescription = 50,
        PreviewWidth = 35,
        PreviewHeight = 16,
        PreviewRightOffset = 45,
        PreviewVerticalOffset = 8,
        LabelRightPadding = 50,
        PaletteWidth = 160,
        PaletteHeight = 70,
        PalettePadding = 8,
        PaletteCellPadding = 8,
        PaletteSwatchSize = 24,
        PaletteYOffset = 22,
    },

    -- Notification dimensions
    Notification = {
        Width = 336,
        MinWidth = 260,
        Height = 76,
        SafeMargin = 16,
        RightOffset = 352,
        TopOffset = 24,
        BottomOffset = 24,
        VerticalPadding = 48,
        Spacing = 14,
        SlideOffset = 24,
        StrokeThickness = 1,
        TextLeft = 14,
        TextRightPadding = 64,
        TitleTop = 14,
        DescriptionTop = 36,
        TextHeight = 20,
        IconRightOffset = 40,
        IconTop = 20,
        IconSize = 18,
    },

    -- Text input dimensions
    TextBox = {
        Height = 40,
        HeightWithDescription = 50,
        InputWidth = 150,
        InputHeight = 26,
        LabelRightPadding = 190,
        IconSize = 18,
        IconRightOffset = 165,
        InputRightOffset = 10,
        InputTextPadding = 8,
        InputTextRightPadding = 16,
    },

    Keybind = {
        HeightWithDescription = 50,
        LabelWidth = 200,
        BoxWidth = 30,
        BoxHeight = 26,
        BoxRightOffset = 10,
        ListeningWidth = 43,
    },

    Paragraph = {
        TitleHeight = 20,
        ContentTop = 22,
    },

    Image = {
        MaxHeight = 200,
        DefaultHeight = 150,
    },

    Component = {
        HeightWithDescription = 50,
        LabelLeft = 10,
        LabelWidth = 200,
        LabelHeight = 20,
        LabelTop = 7,
        LabelCenterOffset = 10,
        DescriptionTop = 27,
        DescriptionHeight = 14,
        SectionIndent = 10,
        SectionHeaderHeight = 25,
    },

    -- Corner radius values
    Corner = {
        Small = 6,
        Medium = 8,
        Large = 10,
        Card = 10,
        Window = 14,
        Full = 100,
    },

    -- Padding values
    Padding = {
        Small = 5,
        Medium = 10,
        Large = 15,
    },

    DynamicIsland = {
        Width = 516,
        MinWidth = 340,
        CompactHeight = 46,
        TopOffset = 12,
        CornerRadius = 14,
        PaddingX = 12,
        PaddingY = 8,
        IconSize = 28,
        IconCorner = 8,
        ChipHeight = 18,
        ChipCorner = 5,
        ChipGap = 5,
        DrawerTopPadding = 10,
        DrawerBottomPadding = 12,
        CountdownHeight = 20,
        MagneticSnapDistance = 44,
        MagneticApproachDistance = 82,
        MagneticGap = 6,
    },

    TrackerCard = {
        Width = 356,
        MinWidth = 300,
        CornerRadius = 14,
        SideGap = 8,
        MagneticSnapDistance = 64,
        MagneticApproachDistance = 110,
    },
}

return Sizes
