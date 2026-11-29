import CoreGraphics

/// Where one window would go.
public struct AimGhost: Equatable, Sendable {
    public let window: ManagedWindow
    /// In screen points.
    public let frame: CGRect
    /// The number that gives it the big seat, from 1.
    public let number: Int
    public let isLead: Bool
}

/// What the aim overlay draws.
public struct AimView: Equatable, Sendable {
    public let screen: ScreenInfo
    public let ghosts: [AimGhost]
    public let map: ShapeMap
}

public enum AimRefusal: Error, Equatable, Sendable {
    case needsPermission, nothingToArrange
}
