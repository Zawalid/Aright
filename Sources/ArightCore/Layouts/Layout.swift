import Foundation

/// Something a layout opens.
public enum OpenItem: Equatable, Sendable, Codable {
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
    /// The command lines the person has agreed to. An edited command is a new one.
    public var approvedCommands: Set<String>

    public init(
        id: UUID, name: String, partition: Partition, seats: [String?], screenName: String, items: [OpenItem] = [],
        hidesOthers: Bool = false, kept: [String] = [], approvedCommands: Set<String> = []
    ) {
        self.id = id
        self.name = name
        self.partition = partition
        self.seats = seats
        self.screenName = screenName
        self.items = items
        self.hidesOthers = hidesOthers
        self.kept = kept
        self.approvedCommands = approvedCommands
    }

    public var isValid: Bool { seats.count == partition.seats.count }

    public var commands: [String] {
        items.compactMap { if case .command(let line) = $0 { line } else { nil } }
    }

    /// The command lines that will not run until the person agrees to them.
    public var waitingCommands: [String] { commands.filter { !approvedCommands.contains($0) } }
}
