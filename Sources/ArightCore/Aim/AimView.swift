import CoreGraphics

/// Where one window would go.
public struct AimGhost: Equatable, Sendable {
    public let window: ManagedWindow
    /// In screen points.
    public let frame: CGRect
    /// The number that gives it the big seat, from 1.
    public let number: Int
    public let isLead: Bool

    public init(window: ManagedWindow, frame: CGRect, number: Int, isLead: Bool) {
        self.window = window
        self.frame = frame
        self.number = number
        self.isLead = isLead
    }
}

/// What the aim overlay draws.
public struct AimView: Equatable, Sendable {
    public let screen: ScreenInfo
    public let ghosts: [AimGhost]
    public let map: ShapeMap

    public init(screen: ScreenInfo, ghosts: [AimGhost], map: ShapeMap) {
        self.screen = screen
        self.ghosts = ghosts
        self.map = map
    }
}

extension AimView {
    /// Half the height of a name's card, and the gap kept from the screen's edge.
    private static let card: CGFloat = 100
    private static let edge: CGFloat = 24

    /// Where the middle of the key bar goes, measured down the usable area: at the bottom, else in the middle, else at
    /// the top, whichever first covers no window's name.
    public func barCentre(height: CGFloat, width: CGFloat) -> CGFloat {
        let area = screen.usable
        let places = [area.height - Self.edge - height / 2, area.height / 2, Self.edge + height / 2]
        let free = places.first { place in
            !ghosts.contains { ghost in
                let across = abs(ghost.frame.midX - area.midX) < (width + Self.card * 2) / 2
                let down = abs(ghost.frame.midY - area.minY - place) < height / 2 + Self.card
                return across && down
            }
        }
        return free ?? places[0]
    }
}

public enum AimRefusal: Error, Equatable, Sendable {
    case needsPermission, nothingToArrange
}
