import Foundation

/// Everything the person made and chose, as one file.
public struct Backup: Equatable, Sendable {
    public var made: Date
    public var shapes: [UserShape]
    public var layouts: [Layout]
    public var automations: [Automation]
    public var choices: Choices
    /// How many entries of the file could not be read.
    public var leftOut = 0
}

public enum BackupRefusal: Error, Equatable, Sendable {
    case unreadable, newerVersion, tooLarge
    /// A command or path holds characters that would not show for what they are.
    case hidden
}

extension Backup: Codable {
    fileprivate static let version = 1
    /// Tells a backup from any other file of ours, so that none other can empty everything.
    fileprivate static let kind = "aright-backup"

    private enum Key: String, CodingKey {
        case kind, version, made, shapes, layouts, automations, choices
    }

    /// One entry that may fail to read without taking the others with it.
    private struct Entry<Item: Decodable>: Decodable {
        let item: Item?

        init(from decoder: any Decoder) throws {
            item = try? Item(from: decoder)
        }
    }

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: Key.self)
        var dropped = 0
        func list<Item: Decodable>(_ key: Key, _ isValid: (Item) -> Bool) throws -> [Item] {
            let entries = try values.decode([Entry<Item>].self, forKey: key)
            let items = entries.compactMap(\.item).filter(isValid)
            dropped += entries.count - items.count
            return items
        }
        made = try values.decode(Date.self, forKey: .made)
        shapes = try list(.shapes) { (shape: UserShape) in shape.isValid }
        layouts = try list(.layouts) { (layout: Layout) in layout.isValid }
        automations = try list(.automations) { (automation: Automation) in automation.isValid }
        choices = try values.decode(Choices.self, forKey: .choices)
        leftOut = dropped
    }

    public func encode(to encoder: any Encoder) throws {
        var values = encoder.container(keyedBy: Key.self)
        try values.encode(Self.kind, forKey: .kind)
        try values.encode(Self.version, forKey: .version)
        try values.encode(made, forKey: .made)
        try values.encode(shapes, forKey: .shapes)
        try values.encode(layouts, forKey: .layouts)
        try values.encode(automations, forKey: .automations)
        try values.encode(choices, forKey: .choices)
    }
}

/// Writes backups and puts them back. A file may come from anyone, so restoring one never lets it run a command or act
/// by itself: only what was already agreed to, or switched on, on this Mac stays that way.
public final class Backups: Sendable {
    /// A file larger than this is not a backup.
    private static let largest = 5_000_000

    private struct Header: Decodable {
        let kind: String
        let version: Int
    }

    private let store: any ChoiceStore
    private let shapes: ShapeLibrary
    private let layouts: LayoutLibrary
    private let automations: AutomationLibrary
    /// What was here before the last restore.
    private let safety: URL
    private let now: @Sendable () -> Date

    public init(
        store: any ChoiceStore, shapes: ShapeLibrary, layouts: LayoutLibrary, automations: AutomationLibrary,
        safety: URL, now: @escaping @Sendable () -> Date = { Date() }
    ) {
        self.store = store
        self.shapes = shapes
        self.layouts = layouts
        self.automations = automations
        self.safety = safety
        self.now = now
    }

    private func current() -> Backup {
        Backup(
            made: now(), shapes: shapes.shapes, layouts: layouts.layouts, automations: automations.automations,
            choices: store.choices)
    }

    /// Writes everything to a file. Agreements to commands stay here.
    public func export(to place: URL) -> Bool {
        var backup = current()
        backup.layouts = backup.layouts.map { layout in
            var copy = layout
            copy.approved = []
            return copy
        }
        return write(backup, to: place)
    }

    /// Reads a file without changing or running anything.
    public func read(_ place: URL) -> Result<Backup, BackupRefusal> {
        // Read with a limit, which holds for what a link leads to as well.
        guard let handle = try? FileHandle(forReadingFrom: place) else { return .failure(.unreadable) }
        defer { try? handle.close() }
        guard let data = try? handle.read(upToCount: Self.largest + 1) else { return .failure(.unreadable) }
        guard data.count <= Self.largest else { return .failure(.tooLarge) }
        let decoder = JSONDecoder()
        guard let header = try? decoder.decode(Header.self, from: data), header.kind == Backup.kind else {
            return .failure(.unreadable)
        }
        guard header.version <= Backup.version else { return .failure(.newerVersion) }
        guard let backup = try? decoder.decode(Backup.self, from: data) else { return .failure(.unreadable) }
        guard Self.showsAsItIs(backup) else { return .failure(.hidden) }
        return .success(Self.harmless(backup))
    }

    /// What the backup's automations would run that no automation here does: Terminal commands, and links that do more
    /// than show a page. Each is shown to the person, who says whether they come.
    public func asking(_ backup: Backup) -> [String] {
        let here = Set(automations.automations.flatMap(\.steps).compactMap(Self.acting))
        var seen = here
        return backup.automations.flatMap(\.steps).compactMap(Self.acting).filter { seen.insert($0).inserted }
    }

    /// The words of a step that runs something.
    private static func acting(_ step: AutomationStep) -> String? {
        switch step {
        case .open(.command(let line)): line
        case .link(let address) where !["http", "https"].contains(address.scheme?.lowercased()): address.absoluteString
        case .open, .link, .layout, .shape, .hideOthers, .sound, .wait: nil
        }
    }

    /// Replaces everything here with what the backup holds. What `asking` lists comes only when `allowing`. False when
    /// it could not, with nothing changed.
    public func restore(_ backup: Backup, allowing: Bool = false) -> Bool {
        let before = current()
        var next = Self.harmless(backup)
        next.layouts = next.layouts.map { layout in
            var copy = layout
            let agreed = before.layouts.first { $0.id == layout.id }?.approved ?? []
            copy.approved = agreed.intersection(layout.asking)
            return copy
        }
        let refused = allowing ? [] : Set(asking(next))
        next.automations = next.automations.map { automation in
            var copy = automation
            copy.steps.removeAll { Self.acting($0).map(refused.contains) ?? false }
            copy.isOn =
                automation.isOn && !copy.steps.isEmpty
                && before.automations.contains {
                    $0.id == automation.id && $0.isOn && $0.trigger == automation.trigger
                        && $0.steps == automation.steps
                }
            return copy
        }
        // Without a way back, nothing is replaced.
        guard write(before, to: safety) else { return false }
        guard apply(next) else {
            _ = apply(before)
            return false
        }
        return true
    }

    public var canUndo: Bool { FileManager.default.fileExists(atPath: safety.path) }

    /// Brings back what was here before the last restore, as it was.
    public func undo() -> Bool {
        guard let data = try? Data(contentsOf: safety),
            let before = try? JSONDecoder().decode(Backup.self, from: data), apply(before)
        else { return false }
        try? FileManager.default.removeItem(at: safety)
        return true
    }

    private func apply(_ backup: Backup) -> Bool {
        guard shapes.replace(backup.shapes), layouts.replace(backup.layouts),
            automations.replace(backup.automations)
        else { return false }
        store.replace(backup.choices)
        return true
    }

    private func write(_ backup: Backup, to place: URL) -> Bool {
        do {
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            try FileManager.default.createDirectory(
                at: place.deletingLastPathComponent(), withIntermediateDirectories: true)
            try encoder.encode(backup).write(to: place, options: .atomic)
            return true
        } catch {
            return false
        }
    }

    private static func showsAsItIs(_ backup: Backup) -> Bool {
        let boxes = backup.shapes.flatMap(\.rules).compactMap { rule in
            if case .opening(_, let item) = rule { item } else { nil }
        }
        let steps = backup.automations.flatMap(\.steps).compactMap { step -> OpenItem? in
            switch step {
            case .open(let item): item
            case .link(let address): .web(address)
            case .layout, .shape, .hideOthers, .sound, .wait: nil
            }
        }
        return (backup.layouts.flatMap(\.everything) + boxes + steps).allSatisfy(ItemCheck.showsAsItIs)
    }

    /// Without what no file may bring: agreements, and keys that break the rules.
    private static func harmless(_ backup: Backup) -> Backup {
        var result = backup
        result.layouts = backup.layouts.map { layout in
            var copy = layout
            copy.approved = []
            return copy
        }
        result.choices.shortcuts = backup.choices.shortcuts?.checked()
        return result
    }
}
