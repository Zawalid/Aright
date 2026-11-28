import Foundation

public enum LibraryProblem: Equatable, Sendable {
    /// Some or all of the file could not be read; the original is kept at this place.
    case unreadable(keptAs: URL)
    /// A newer Aright wrote the file. It is left as it is.
    case newerVersion
    case cannotSave
}

/// The person's shapes, kept in one file. A file that cannot be read is never overwritten before a copy of it exists.
public final class ShapeLibrary: ShapeProviding, @unchecked Sendable {
    private static let version = 1

    private struct Header: Decodable {
        let version: Int
    }

    /// One entry that may fail to read without taking the others with it.
    private struct Entry: Decodable {
        let shape: UserShape?

        init(from decoder: any Decoder) throws {
            shape = try? UserShape(from: decoder)
        }
    }

    private struct Reading: Decodable {
        let shapes: [Entry]
    }

    private struct Writing: Encodable {
        let version: Int
        let shapes: [UserShape]
    }

    private let file: URL
    private let lock = NSLock()
    private var kept: [UserShape] = []
    private var found: LibraryProblem?
    /// True when writing would lose something that could not be read or set aside.
    private var locked = false

    public init(file: URL, now: @Sendable () -> Date = { Date() }) {
        self.file = file
        load(at: now())
    }

    public var shapes: [UserShape] { lock.withLock { kept } }
    public var problem: LibraryProblem? { lock.withLock { found } }

    /// Adds the shape, or replaces the one with its identifier.
    public func save(_ shape: UserShape) -> Bool {
        guard shape.isValid else { return false }
        return change { shapes in
            if let index = shapes.firstIndex(where: { $0.id == shape.id }) {
                shapes[index] = shape
            } else {
                shapes.append(shape)
            }
        }
    }

    public func delete(_ id: UUID) -> Bool {
        change { shapes in shapes.removeAll { $0.id == id } }
    }

    private func change(_ edit: (inout [UserShape]) -> Void) -> Bool {
        lock.withLock {
            guard !locked else { return false }
            var next = kept
            edit(&next)
            do {
                try FileManager.default.createDirectory(
                    at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
                try JSONEncoder().encode(Writing(version: Self.version, shapes: next))
                    .write(to: file, options: .atomic)
            } catch {
                found = .cannotSave
                return false
            }
            kept = next
            if found == .cannotSave { found = nil }
            return true
        }
    }

    private func load(at date: Date) {
        guard FileManager.default.fileExists(atPath: file.path) else { return }
        guard let data = try? Data(contentsOf: file) else {
            found = .cannotSave
            locked = true
            return
        }
        let decoder = JSONDecoder()
        if let header = try? decoder.decode(Header.self, from: data), header.version > Self.version {
            found = .newerVersion
            locked = true
            return
        }
        let entries = (try? decoder.decode(Reading.self, from: data))?.shapes
        kept = (entries ?? []).compactMap(\.shape).filter(\.isValid)
        guard entries?.count != kept.count else { return }
        let aside = file.appendingPathExtension("unreadable-\(Int(date.timeIntervalSince1970))")
        do {
            // A file read in part stays where it is until the next save; its copy keeps what was dropped.
            if entries == nil {
                try FileManager.default.moveItem(at: file, to: aside)
            } else {
                try FileManager.default.copyItem(at: file, to: aside)
            }
            found = .unreadable(keptAs: aside)
        } catch {
            found = .cannotSave
            locked = true
        }
    }
}
