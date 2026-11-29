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

    public init(
        id: UUID, name: String, partition: Partition, seats: [String?], screenName: String, items: [OpenItem] = [],
        hidesOthers: Bool = false, kept: [String] = [], approved: Set<OpenItem> = []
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
    }

    public var isValid: Bool { seats.count == partition.seats.count }

    /// A command runs, and a file is opened by whatever claims it, so each waits for the person to agree.
    public static func needsApproval(_ item: OpenItem) -> Bool {
        switch item {
        case .command, .file: true
        case .app, .folder, .web: false
        }
    }

    /// What will not be opened until the person agrees to it.
    public var waiting: [OpenItem] { items.filter { Self.needsApproval($0) && !approved.contains($0) } }
}
