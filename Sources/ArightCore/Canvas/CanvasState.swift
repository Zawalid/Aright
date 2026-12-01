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

/// A window where it is now.
public struct OpenWindow: Equatable, Sendable {
    public let window: ManagedWindow
    /// Fractions of the screen's usable area; may reach outside it.
    public let frame: CGRect
    public let isInUse: Bool

    public init(window: ManagedWindow, frame: CGRect, isInUse: Bool) {
        self.window = window
        self.frame = frame
        self.isInUse = isInUse
    }
}

/// How wide the big seat can get before a window beside it refuses to shrink further.
public struct MainLimit: Equatable, Sendable {
    public let share: CGFloat
    public let appName: String

    public init(share: CGFloat, appName: String) {
        self.share = share
        self.appName = appName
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
    /// The windows a press would consider, front to back.
    public let open: [OpenWindow]
    /// Nil when no window limits the main width.
    public let mainLimit: MainLimit?
    /// How many windows a press seats, 3 to 6.
    public let windowsPerScreen: Int
    /// The shape on show as lines between parts, for a built in shape or a person's.
    public let tree: LayoutNode?
    public let shape: ShapeRef?
    /// What each seated window insists on, in points.
    public let minimums: [WindowID: CGSize]
    /// Whether the person has changed any size of the shape on show.
    public let isResized: Bool
    /// Windows of apps set to be ignored, which a press leaves alone.
    public let ignored: [ManagedWindow]

    public init(
        trusted: Bool, screens: [ScreenInfo], screen: ScreenInfo?, seats: [CanvasSeat], waiting: [ManagedWindow],
        map: ShapeMap?, mainShare: CGFloat?, gap: CGFloat, canPutBack: Bool, open: [OpenWindow] = [],
        mainLimit: MainLimit? = nil, windowsPerScreen: Int = 4, tree: LayoutNode? = nil, shape: ShapeRef? = nil,
        minimums: [WindowID: CGSize] = [:], isResized: Bool = false, ignored: [ManagedWindow] = []
    ) {
        self.ignored = ignored
        self.tree = tree
        self.shape = shape
        self.minimums = minimums
        self.isResized = isResized
        self.trusted = trusted
        self.screens = screens
        self.screen = screen
        self.seats = seats
        self.waiting = waiting
        self.map = map
        self.mainShare = mainShare
        self.gap = gap
        self.canPutBack = canPutBack
        self.open = open
        self.mainLimit = mainLimit
        self.windowsPerScreen = windowsPerScreen
    }
}
