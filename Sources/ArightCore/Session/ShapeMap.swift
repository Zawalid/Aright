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

/// The shapes around a press: those available to the windows now seated, and which one is current.
public struct ShapeMap: Equatable, Sendable {
    public let entries: [MapEntry]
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
        screen: ScreenID = ScreenID(raw: 0)
    ) {
        self.entries = entries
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
