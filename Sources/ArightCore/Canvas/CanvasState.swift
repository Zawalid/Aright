import CoreGraphics

public struct CanvasSeat: Equatable, Sendable, Identifiable {
    public var id: WindowID { window.id }
    public let window: ManagedWindow
    /// 0 is the big seat.
    public let index: Int
    /// Fractions of the screen's usable area.
    public let frame: CGRect
    public let preference: AppPreference

    public init(window: ManagedWindow, index: Int, frame: CGRect, preference: AppPreference) {
        self.window = window
        self.index = index
        self.frame = frame
        self.preference = preference
    }
}

/// Everything a picture of the desktop needs.
public struct CanvasState: Equatable, Sendable {
    public let trusted: Bool
    public let screens: [ScreenInfo]
    public let screen: ScreenInfo?
    public let seats: [CanvasSeat]
    public let waiting: [ManagedWindow]
    public let map: ShapeMap?
    /// Nil when the shown shape has no main width to set.
    public let mainShare: CGFloat?
    public let gap: CGFloat
    public let canPutBack: Bool

    public init(
        trusted: Bool, screens: [ScreenInfo], screen: ScreenInfo?, seats: [CanvasSeat], waiting: [ManagedWindow],
        map: ShapeMap?, mainShare: CGFloat?, gap: CGFloat, canPutBack: Bool
    ) {
        self.trusted = trusted
        self.screens = screens
        self.screen = screen
        self.seats = seats
        self.waiting = waiting
        self.map = map
        self.mainShare = mainShare
        self.gap = gap
        self.canPutBack = canPutBack
    }
}
