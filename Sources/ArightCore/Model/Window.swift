import CoreGraphics

public struct WindowID: Hashable, Sendable, Codable {
    public let raw: UInt32

    public init(raw: UInt32) {
        self.raw = raw
    }
}

public struct ScreenID: Hashable, Sendable {
    public let raw: UInt32

    public init(raw: UInt32) {
        self.raw = raw
    }
}

public struct ScreenInfo: Equatable, Sendable {
    public let id: ScreenID
    public let name: String
    public let frame: CGRect
    /// The frame without the menu bar and the Dock.
    public let usable: CGRect

    public init(id: ScreenID, name: String, frame: CGRect, usable: CGRect) {
        self.id = id
        self.name = name
        self.frame = frame
        self.usable = usable
    }
}

public struct ManagedWindow: Equatable, Sendable {
    public let id: WindowID
    public let bundleID: String
    public let appName: String
    public let title: String
    public var frame: CGRect

    public init(id: WindowID, bundleID: String, appName: String, title: String, frame: CGRect) {
        self.id = id
        self.bundleID = bundleID
        self.appName = appName
        self.title = title
        self.frame = frame
    }
}

/// A window as the system reports it, before deciding whether it counts.
public struct RawWindow: Equatable, Sendable {
    public var window: ManagedWindow
    public var screen: ScreenID
    public var isStandard: Bool
    public var isMinimized: Bool
    public var isHidden: Bool
    public var isFullScreen: Bool
    public var isResizable: Bool
    public var isOwn: Bool

    public init(
        window: ManagedWindow, screen: ScreenID, isStandard: Bool, isMinimized: Bool, isHidden: Bool,
        isFullScreen: Bool, isResizable: Bool, isOwn: Bool
    ) {
        self.window = window
        self.screen = screen
        self.isStandard = isStandard
        self.isMinimized = isMinimized
        self.isHidden = isHidden
        self.isFullScreen = isFullScreen
        self.isResizable = isResizable
        self.isOwn = isOwn
    }
}

public struct SystemSnapshot: Sendable {
    /// Windows on the current desktop, front to back.
    public var windows: [RawWindow]
    public var screens: [ScreenInfo]
    public var focused: WindowID?
    /// The last focused window that was not Aright's own.
    public var previousFocused: WindowID?
    public var pointerScreen: ScreenID

    public init(
        windows: [RawWindow], screens: [ScreenInfo], focused: WindowID?, previousFocused: WindowID?,
        pointerScreen: ScreenID
    ) {
        self.windows = windows
        self.screens = screens
        self.focused = focused
        self.previousFocused = previousFocused
        self.pointerScreen = pointerScreen
    }
}
