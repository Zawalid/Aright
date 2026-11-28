import Foundation

/// Who sits in a seat of a person's shape.
public enum SeatRule: Equatable, Sendable, Codable {
    /// The window in use. A shape has exactly one.
    case inUse
    /// The next window by recency.
    case next
    /// Always left free.
    case empty
    /// That app's most recent window. `orNext` says whether another window may take the seat when there is none.
    case app(String, orNext: Bool)
    case kind(AppKind, orNext: Bool)

    /// Whether a window must be there for the seat to be filled at all.
    var needsAWindow: Bool {
        switch self {
        case .inUse, .next: true
        case .empty: false
        case .app(_, let orNext), .kind(_, let orNext): orNext
        }
    }
}

/// A shape the person made.
public struct UserShape: Equatable, Sendable, Codable, Identifiable {
    public let id: UUID
    public var name: String
    public var partition: Partition
    /// One per seat of the partition.
    public var rules: [SeatRule]
    /// Whether "press again" offers it.
    public var inCycle: Bool
    /// The kind of screen it was drawn for.
    public var orientation: Orientation

    public init(
        id: UUID, name: String, partition: Partition, rules: [SeatRule], inCycle: Bool, orientation: Orientation
    ) {
        self.id = id
        self.name = name
        self.partition = partition
        self.rules = rules
        self.inCycle = inCycle
        self.orientation = orientation
    }

    public var isValid: Bool {
        rules.count == partition.seats.count && rules.filter { $0 == .inUse }.count == 1
    }

    /// Whether there are enough windows to show it on such a screen.
    public func isOffered(windows: Int, orientation: Orientation) -> Bool {
        isValid && orientation == self.orientation && windows >= rules.filter(\.needsAWindow).count
    }
}

/// Where the person's shapes come from.
public protocol ShapeProviding: Sendable {
    /// In the order they were made.
    var shapes: [UserShape] { get }
}

public struct NoShapes: ShapeProviding {
    public init() {}
    public var shapes: [UserShape] { [] }
}
