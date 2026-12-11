import CoreGraphics
import Foundation

/// One shape as the small map draws it.
public struct MapEntry: Equatable, Sendable {
    public let shape: ShapeRef
    /// The name of a person's shape, and its place in the order they were made. Nil for built in ones.
    public let name: String?
    public let made: Int?
    /// Each seat as fractions of the screen's usable area: the filled ones, the window in use first, then empty ones.
    public let seats: [CGRect]

    /// The shape and window count the cycle asked for, which fitting may have reduced. Picking the entry prefers these.
    public let choice: ShapeRef
    public let choiceCount: Int
    /// The window in each seat, in the same order as `seats`. Shapes may seat the same windows differently.
    public let windows: [WindowID]

    public init(
        shape: ShapeRef, seats: [CGRect], choice: ShapeRef? = nil, choiceCount: Int? = nil, windows: [WindowID] = [],
        name: String? = nil, made: Int? = nil
    ) {
        self.name = name
        self.made = made
        self.windows = windows
        self.shape = shape
        self.seats = seats
        self.choice = choice ?? shape
        self.choiceCount = choiceCount ?? seats.count
    }

    init(_ arrangement: Arrangement, area: CGRect, step: CycleStep, count: Int, name: String?, made: Int?) {
        self.name = name
        self.made = made
        choice = step.shape
        choiceCount = count
        let frames = arrangement.tree.frames(in: area, gap: 0)
        shape = arrangement.shape
        let filled = arrangement.placements.map(\.seat).filter { frames[$0] != nil }
        windows = arrangement.placements.filter { frames[$0.seat] != nil }.map(\.window)
        let order = filled + frames.keys.sorted().filter { !filled.contains($0) }
        seats = order.compactMap { frames[$0] }.map { frame in
            // Rounded so that equal shapes compare equal whatever the screen.
            let part = { (value: CGFloat, whole: CGFloat) in (value / max(whole, 1) * 1000).rounded() / 1000 }
            return CGRect(
                x: part(frame.minX - area.minX, area.width), y: part(frame.minY - area.minY, area.height),
                width: part(frame.width, area.width), height: part(frame.height, area.height))
        }
    }
}

/// Why a shape of the person's cannot be used by the next press.
public enum ShapeReason: Equatable, Sendable {
    /// More boxes want a window than there are windows on the screen.
    case needsWindows(needed: Int, open: Int)
    /// One window insists on more room than its box gives. Sizes in points.
    case windowTooBig(app: String, needs: CGSize, has: CGSize)
    /// No single window is too big, but together they do not fit the boxes.
    case notTogether
    /// Drawn for the other kind of screen.
    case otherOrientation(Orientation)
    /// Meant for one screen, by name, and this is another.
    case onlyOnScreen(String)
    /// It would fit, but it is left out of the presses.
    case leftOut
    /// It would fit, but it comes out exactly as a shape shown before it.
    case sameAsAnother
}

/// A shape of the person's that is not among the entries, and why.
public struct MapUnavailable: Equatable, Sendable, Identifiable {
    public let id: UUID
    public let name: String
    /// Its place in the order the shapes were made.
    public let made: Int
    /// The boxes as fractions of the screen, for drawing it.
    public let seats: [CGRect]
    public let reason: ShapeReason

    public init(id: UUID, name: String, made: Int, seats: [CGRect], reason: ShapeReason) {
        self.id = id
        self.name = name
        self.made = made
        self.seats = seats
        self.reason = reason
    }
}

/// The shapes around a press: those available to the windows now seated, and which one is current.
public struct ShapeMap: Equatable, Sendable {
    public let entries: [MapEntry]
    /// The person's other shapes, in the order they were made, each with the reason it is not an entry.
    public let unavailable: [MapUnavailable]
    public let current: Int
    /// Which group of windows is seated, starting at 1, and how many groups the waiting windows make.
    public let group: Int
    public let groups: Int
    /// The seated windows, in seat order.
    public let windows: [WindowID]
    /// Their apps, in the same order, and the screen they are on.
    public let apps: [String]
    public let screen: ScreenID

    public init(
        entries: [MapEntry], current: Int, group: Int, groups: Int, windows: [WindowID], apps: [String] = [],
        screen: ScreenID = ScreenID(raw: 0), unavailable: [MapUnavailable] = []
    ) {
        self.entries = entries
        self.unavailable = unavailable
        self.current = current
        self.group = group
        self.groups = groups
        self.windows = windows
        self.apps = apps
        self.screen = screen
    }
}

public struct Position: Equatable, Sendable {
    public let step: Int
    public let count: Int

    public init(step: Int, count: Int) {
        self.step = step
        self.count = count
    }
}

extension Outcome {
    /// "Shape step of count", for an arrange that happened.
    public var position: Position? {
        guard case .arranged(let map) = self else { return nil }
        return Position(step: map.current + 1, count: map.entries.count)
    }
}

/// What the next press would do.
public struct Preview: Sendable {
    public let candidates: Candidates
    public let arrangement: Arrangement
    public let map: ShapeMap
}

/// Which entries a map with room for `limit` shows, keeping the current one in the middle where it can.
public enum MapWindow {
    public static func visible(count: Int, current: Int, limit: Int) -> Range<Int> {
        guard count > limit, limit > 0 else { return 0..<max(count, 0) }
        let start = min(max(current - limit / 2, 0), count - limit)
        return start..<(start + limit)
    }
}
