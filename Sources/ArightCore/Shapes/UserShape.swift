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
    /// That app, showing this folder, file or page. Only a layout's boxes ask for it.
    case opening(String, OpenItem)

    /// Whether a window must be there for the seat to be filled at all.
    var needsAWindow: Bool {
        switch self {
        case .inUse, .next: true
        case .empty, .opening: false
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
    /// The one screen it comes up on, by name. Nil is any screen of its kind.
    public var screenName: String?

    public init(
        id: UUID, name: String, partition: Partition, rules: [SeatRule], inCycle: Bool, orientation: Orientation,
        screenName: String? = nil
    ) {
        self.id = id
        self.name = name
        self.partition = partition
        self.rules = rules
        self.inCycle = inCycle
        self.orientation = orientation
        self.screenName = screenName
    }

    public var isValid: Bool {
        rules.count == partition.seats.count && rules.filter { $0 == .inUse }.count == 1
    }

    /// The same shape turned on its side, for the other kind of screen.
    public func turned(id: UUID, name: String) -> UserShape {
        UserShape(
            id: id, name: name, partition: partition.transposed, rules: rules, inCycle: inCycle,
            orientation: orientation == .landscape ? .portrait : .landscape)
    }

    /// Whether there are enough windows to show it on such a screen.
    public func isOffered(windows: Int, orientation: Orientation, screen: String? = nil) -> Bool {
        isValid && orientation == self.orientation && (screenName == nil || screenName == screen)
            && windows >= rules.filter(\.needsAWindow).count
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
