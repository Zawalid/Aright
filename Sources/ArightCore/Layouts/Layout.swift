import Foundation

/// Something a layout opens.
public enum OpenItem: Hashable, Sendable, Codable {
    case app(String)
    case folder(String)
    case file(String)
    case web(URL)
    /// A line for Terminal. It runs only once the person has agreed to it.
    case command(String)
}

/// A whole setup: a shape, the app in each of its seats, and what to open with it.
public struct Layout: Equatable, Sendable, Codable, Identifiable {
    public var id: UUID
    public var name: String
    public var partition: Partition
    /// The app of each seat, by bundle identifier. Nil is a seat left empty.
    public var seats: [String?]
    /// The screen it was saved on.
    public var screenName: String
    public var items: [OpenItem]
    public var hidesOthers: Bool
    /// Apps never hidden by it.
    public var kept: [String]
    /// What the person has agreed to, of the things that need it. An edited one is a new one.
    public var approved: Set<OpenItem>
    /// Absent from files written before boxes could show anything.
    private var showing: [Int: OpenItem]?

    /// The folder, file or page the app of a box is asked to show, by box.
    public var shows: [Int: OpenItem] {
        get { showing ?? [:] }
        set { showing = newValue.isEmpty ? nil : newValue }
    }

    public init(
        id: UUID, name: String, partition: Partition, seats: [String?], screenName: String, items: [OpenItem] = [],
        hidesOthers: Bool = false, kept: [String] = [], approved: Set<OpenItem> = [], shows: [Int: OpenItem] = [:]
    ) {
        self.id = id
        self.name = name
        self.partition = partition
        self.seats = seats
        self.screenName = screenName
        self.items = items
        self.hidesOthers = hidesOthers
        self.kept = kept
        self.approved = approved
        showing = shows.isEmpty ? nil : shows
    }

    public var isValid: Bool {
        seats.count == partition.seats.count
            && shows.allSatisfy { box, item in
                guard seats.indices.contains(box), seats[box] != nil else { return false }
                return switch item {
                case .folder, .file, .web: true
                case .app, .command: false
                }
            }
    }

    /// Its boxes as a shape, so that they are changed the way a shape's are. A box asks for its app or stays empty.
    var asShape: UserShape {
        UserShape(
            id: id, name: name, partition: partition,
            rules: seats.enumerated().map { box, app in
                guard let app else { return .empty }
                return shows[box].map { .opening(app, $0) } ?? .app(app, orNext: false)
            }, inCycle: false, orientation: .landscape)
    }

    static func seats(of rules: [SeatRule]) -> [String?] {
        rules.map { rule in
            switch rule {
            case .app(let bundleID, _), .opening(let bundleID, _): bundleID
            case .inUse, .next, .empty, .kind: nil
            }
        }
    }

    /// Its boxes as a new shape: the largest for the window in use, the others for their apps, with another window
    /// when the app is closed. What a shape cannot hold, such as things to open, is left behind.
    public func keptShape(name: String, orientation: Orientation) -> UserShape {
        let sizes = partition.seats.map { $0.width * $0.height }
        let largest = sizes.indices.max { sizes[$0] < sizes[$1] - 0.001 } ?? 0
        let rules = seats.enumerated().map { box, app -> SeatRule in
            if box == largest { return .inUse }
            return app.map { .app($0, orNext: true) } ?? .next
        }
        return UserShape(
            id: UUID(), name: name, partition: partition, rules: rules, inCycle: false, orientation: orientation)
    }

    static func shows(of rules: [SeatRule]) -> [Int: OpenItem] {
        var found: [Int: OpenItem] = [:]
        for (box, rule) in rules.enumerated() {
            if case .opening(_, let item) = rule { found[box] = item }
        }
        return found
    }

    /// A command runs, and a file is opened by whatever claims it, so each waits for the person to agree.
    public static func needsApproval(_ item: OpenItem) -> Bool {
        switch item {
        case .command, .file: true
        case .app, .folder, .web: false
        }
    }

    /// Everything it opens besides its apps: the items, then what the boxes show.
    public var everything: [OpenItem] { items + shows.sorted { $0.key < $1.key }.map(\.value) }

    /// Everything in it that needs the person's agreement, each once.
    public var asking: [OpenItem] {
        var seen: Set<OpenItem> = []
        return everything.filter { Self.needsApproval($0) && seen.insert($0).inserted }
    }

    /// What will not be opened until the person agrees to it.
    public var waiting: [OpenItem] { asking.filter { !approved.contains($0) } }
}
