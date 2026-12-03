import Foundation

/// What every file that may have come from someone else goes through.
enum SharedFile {
    /// A file larger than this is none of ours.
    private static let largest = 5_000_000

    private struct Header: Decodable {
        let kind: String
        let version: Int
    }

    /// Reads one of this kind, made by this version or an earlier one.
    static func read<Content: Decodable>(
        _ type: Content.Type, at place: URL, kind: String, version: Int
    ) -> Result<Content, BackupRefusal> {
        // Read with a limit, which holds for what a link leads to as well.
        guard let handle = try? FileHandle(forReadingFrom: place) else { return .failure(.unreadable) }
        defer { try? handle.close() }
        guard let data = try? handle.read(upToCount: largest + 1) else { return .failure(.unreadable) }
        guard data.count <= largest else { return .failure(.tooLarge) }
        let decoder = JSONDecoder()
        guard let header = try? decoder.decode(Header.self, from: data), header.kind == kind else {
            return .failure(.unreadable)
        }
        guard header.version <= version else { return .failure(.newerVersion) }
        guard let content = try? decoder.decode(type, from: data) else { return .failure(.unreadable) }
        return .success(content)
    }

    static func write(_ content: some Encodable, to place: URL) -> Bool {
        do {
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            try FileManager.default.createDirectory(
                at: place.deletingLastPathComponent(), withIntermediateDirectories: true)
            try encoder.encode(content).write(to: place, options: .atomic)
            return true
        } catch {
            return false
        }
    }

    /// Whether a person reading it sees every command, path and address as it will be used.
    static func showsAsItIs(shapes: [UserShape], layouts: [Layout], automations: [Automation]) -> Bool {
        let boxes = shapes.flatMap(\.rules).compactMap { rule in
            if case .opening(_, let item) = rule { item } else { nil }
        }
        let steps = automations.flatMap(\.steps).compactMap { step -> OpenItem? in
            switch step {
            case .open(let item): item
            case .link(let address): .web(address)
            case .layout, .shape, .hideOthers, .sound, .wait: nil
            }
        }
        return (layouts.flatMap(\.everything) + boxes + steps).allSatisfy(ItemCheck.showsAsItIs)
    }
}

extension AutomationStep {
    /// The words of a step that runs something, which a file from elsewhere may bring only with a yes.
    var acting: String? {
        switch self {
        case .open(.command(let line)): line
        case .link(let address) where !["http", "https"].contains(address.scheme?.lowercased()): address.absoluteString
        case .open, .link, .layout, .shape, .hideOthers, .sound, .wait: nil
        }
    }
}
