import CoreGraphics

/// Everything the engine needs from the Mac.
public protocol WindowSystem: Sendable {
    var isTrusted: Bool { get }
    func snapshot() async -> SystemSnapshot
    /// Moves windows together and returns where each really ended up. Windows that are gone, or whose app does not
    /// answer, are absent from the result.
    func apply(_ frames: [WindowID: CGRect], animated: Bool) async -> [WindowID: CGRect]
    /// Where these windows are now. Used to check a size an app may still have been applying.
    func frames(of windows: [WindowID]) async -> [WindowID: CGRect]
    /// Puts these windows above the others, in this order. With a focus, that window ends up focused; without one,
    /// focus is left where it is.
    func raise(_ frontToBack: [WindowID], focus: WindowID?) async
}

public enum Outcome: Equatable, Sendable {
    case arranged(ShapeMap)
    case nothingToArrange
    case needsPermission
    case restored
    case nothingToPutBack
    /// A shape that was asked for cannot seat these windows, with the reason when it is known.
    case doesNotFit(ShapeReason?)
    case laidOut(LayoutReport)
    /// A newer request took over before anything was moved.
    case superseded
}

/// An arrangement the person changed on the canvas, waiting to be applied.
public struct PendingEdit: Equatable, Sendable {
    public var arrangement: Arrangement
    /// The windows the person dragged.
    public var dragged: Set<WindowID>
    public var screen: ScreenID
    public var candidates: Set<WindowID>
    /// The window that led when the edit was made.
    public var focused: WindowID

    public init(
        arrangement: Arrangement, dragged: Set<WindowID>, screen: ScreenID, candidates: Set<WindowID>,
        focused: WindowID
    ) {
        self.arrangement = arrangement
        self.dragged = dragged
        self.screen = screen
        self.candidates = candidates
        self.focused = focused
    }
}
