import Foundation

/// The person's shapes, kept in one file.
public final class ShapeLibrary: ShapeProviding, @unchecked Sendable {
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
