import Foundation

public enum LibraryProblem: Equatable, Sendable {
    /// Some or all of the file could not be read; the original is kept at this place.
    case unreadable(keptAs: URL)
    /// A newer Aright wrote the file. It is left as it is.
    case newerVersion
    case cannotSave
}

/// Tells the decoder which key holds the list. Absent only if the system refuses the name.
private let listKey = CodingUserInfoKey(rawValue: "aright.list")

/// A list kept as `{"version": 1, "<name>": [...]}`. A file that cannot be read is never overwritten before a copy of
/// it exists. Callers keep one at a time behind their own lock.
struct VersionedFile<Item: Codable & Sendable>: Sendable {
    static var version: Int { 1 }

    private struct Header: Decodable {
        let version: Int
    }

    /// One entry that may fail to read without taking the others with it.
    private struct Entry: Decodable {
        let item: Item?

        init(from decoder: any Decoder) throws {
            item = try? Item(from: decoder)
        }
    }

    private struct Name: CodingKey {
        var stringValue: String
        var intValue: Int? { nil }
        init(stringValue: String) { self.stringValue = stringValue }
        init?(intValue: Int) { nil }
    }

    private struct Reading: Decodable {
        let entries: [Entry]

        init(from decoder: any Decoder) throws {
            let key = listKey.flatMap { decoder.userInfo[$0] as? String } ?? ""
            let container = try decoder.container(keyedBy: Name.self)
            entries = try container.decode([Entry].self, forKey: Name(stringValue: key))
        }
    }

    private struct Writing: Encodable {
        let name: String
        let items: [Item]

        func encode(to encoder: any Encoder) throws {
            var container = encoder.container(keyedBy: Name.self)
            try container.encode(VersionedFile.version, forKey: Name(stringValue: "version"))
            try container.encode(items, forKey: Name(stringValue: name))
        }
    }

    enum Content {
        case newer
        case unreadable
        /// The items that read, and whether any did not.
        case items([Item], partial: Bool)
    }

    let name: String
    let isValid: @Sendable (Item) -> Bool

    func content(of data: Data) -> Content {
        let decoder = JSONDecoder()
        if let listKey { decoder.userInfo[listKey] = name }
        if let header = try? decoder.decode(Header.self, from: data), header.version > Self.version { return .newer }
        guard let entries = (try? decoder.decode(Reading.self, from: data))?.entries else { return .unreadable }
        let items = entries.compactMap(\.item).filter(isValid)
        return .items(items, partial: items.count != entries.count)
    }

    func data(for items: [Item]) throws -> Data {
        try JSONEncoder().encode(Writing(name: name, items: items))
    }

    func write(_ items: [Item], to file: URL) throws {
        try FileManager.default.createDirectory(
            at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data(for: items).write(to: file, options: .atomic)
    }

    /// The kept list of a file at launch. `locked` is true when writing would lose something.
    func load(_ file: URL, at date: Date) -> (items: [Item], problem: LibraryProblem?, locked: Bool) {
        guard FileManager.default.fileExists(atPath: file.path) else { return ([], nil, false) }
        guard let data = try? Data(contentsOf: file) else { return ([], .cannotSave, true) }
        let items: [Item]
        let whole: Bool
        switch content(of: data) {
        case .newer: return ([], .newerVersion, true)
        case .unreadable: (items, whole) = ([], false)
        case .items(let read, partial: false): return (read, nil, false)
        case .items(let read, partial: true): (items, whole) = (read, true)
        }
        let aside = file.appendingPathExtension("unreadable-\(Int(date.timeIntervalSince1970))")
        do {
            // A file read in part stays where it is until the next save; its copy keeps what was dropped.
            if whole {
                try FileManager.default.copyItem(at: file, to: aside)
            } else {
                try FileManager.default.moveItem(at: file, to: aside)
            }
            return (items, .unreadable(keptAs: aside), false)
        } catch {
            return (items, .cannotSave, true)
        }
    }
}
