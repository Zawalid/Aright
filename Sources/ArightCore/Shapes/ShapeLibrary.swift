import Foundation

/// Why a file of shapes added nothing.
public enum ShapeImportRefusal: Error, Equatable, Sendable {
    case unreadable, newerVersion, tooLarge, empty, cannotSave
}

/// What a file of shapes added.
public struct ShapeImport: Equatable, Sendable {
    public let shapes: [UserShape]
    /// Entries in the file that were not shapes.
    public let leftOut: Int
}

/// The person's shapes, kept in one file, with import and export.
public final class ShapeLibrary: ShapeProviding, @unchecked Sendable {
    /// A file of shapes larger than this is not one.
    private static let largest = 1_000_000
    private static let longestName = 60

    private let format = VersionedFile<UserShape>(name: "shapes", isValid: { $0.isValid })
    private let file: URL
    private let lock = NSLock()
    private var kept: [UserShape] = []
    private var found: LibraryProblem?
    private var locked = false

    public init(file: URL, now: @Sendable () -> Date = { Date() }) {
        self.file = file
        (kept, found, locked) = format.load(file, at: now())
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

    /// Puts a shape at a place in the list.
    public func insert(_ shape: UserShape, at index: Int) -> Bool {
        guard shape.isValid else { return false }
        return change { shapes in
            shapes.removeAll { $0.id == shape.id }
            shapes.insert(shape, at: min(max(index, 0), shapes.count))
        }
    }

    /// Moves a shape to a place in the list.
    public func move(_ id: UUID, to index: Int) -> Bool {
        guard let shape = shapes.first(where: { $0.id == id }) else { return false }
        return insert(shape, at: index)
    }

    public func delete(_ id: UUID) -> Bool {
        change { shapes in shapes.removeAll { $0.id == id } }
    }

    /// Writes these shapes, or all of them, to a file to be shared. Shortcuts stay here.
    public func export(_ ids: [UUID]? = nil, to place: URL) -> Bool {
        // A screen's name means nothing elsewhere, and may name its owner.
        let wanted = shapes.filter { ids?.contains($0.id) ?? true }.map { shape in
            var copy = shape
            copy.screenName = nil
            return copy
        }
        guard !wanted.isEmpty else { return false }
        do {
            try format.write(wanted, to: place)
            return true
        } catch {
            return false
        }
    }

    /// Adds what a file holds beside what is already here, each under an identifier and a name of its own.
    public func importing(_ place: URL) -> Result<ShapeImport, ShapeImportRefusal> {
        // Read with a limit, which holds for what a link leads to as well.
        guard let handle = try? FileHandle(forReadingFrom: place) else { return .failure(.unreadable) }
        defer { try? handle.close() }
        let data: Data
        do {
            data = try handle.read(upToCount: Self.largest + 1) ?? Data()
        } catch {
            return .failure(.unreadable)
        }
        guard data.count <= Self.largest else { return .failure(.tooLarge) }
        switch format.content(of: data) {
        case .newer: return .failure(.newerVersion)
        case .unreadable: return .failure(.unreadable)
        case .items(let read, dropped: let leftOut):
            guard !read.isEmpty else { return .failure(.empty) }
            var added: [UserShape] = []
            let saved = change { shapes in
                for shape in read {
                    let taken = shapes.contains { $0.id == shape.id }
                    let copy = UserShape(
                        id: taken ? UUID() : shape.id, name: Self.unused(Self.shown(shape.name), in: shapes),
                        partition: shape.partition, rules: shape.rules, inCycle: shape.inCycle,
                        orientation: shape.orientation)
                    shapes.append(copy)
                    added.append(copy)
                }
            }
            return saved ? .success(ShapeImport(shapes: added, leftOut: leftOut)) : .failure(.cannotSave)
        }
    }

    /// A name from someone else's file, without characters that cannot be seen and not too long.
    private static func shown(_ name: String) -> String {
        let visible = name.unicodeScalars.filter {
            $0.properties.generalCategory != .control && $0.properties.generalCategory != .format
        }
        let trimmed = String(String.UnicodeScalarView(visible)).trimmingCharacters(in: .whitespaces)
        return trimmed.isEmpty ? "Shape" : String(trimmed.prefix(longestName))
    }

    private static func unused(_ name: String, in shapes: [UserShape]) -> String {
        let used = Set(shapes.map(\.name))
        guard used.contains(name) else { return name }
        var number = 2
        while used.contains("\(name) \(number)") { number += 1 }
        return "\(name) \(number)"
    }

    /// Puts these in place of every one kept, as a restored backup does.
    public func replace(_ items: [UserShape]) -> Bool {
        change { list in list = items.filter(\.isValid) }
    }

    private func change(_ edit: (inout [UserShape]) -> Void) -> Bool {
        lock.withLock {
            guard !locked else { return false }
            var next = kept
            edit(&next)
            do {
                try format.write(next, to: file)
            } catch {
                found = .cannotSave
                return false
            }
            kept = next
            if found == .cannotSave { found = nil }
            return true
        }
    }
}
