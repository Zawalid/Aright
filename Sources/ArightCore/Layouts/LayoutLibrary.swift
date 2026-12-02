import Foundation

public enum ImportRefusal: Error, Equatable, Sendable {
    case unreadable, newerVersion, tooLarge, empty
    /// A command or path holds characters that would not show for what they are.
    case hidden
}

/// What a file would add, before anything is added.
public struct ImportPlan: Equatable, Sendable {
    public let layouts: [Layout]

    /// How many entries of the file could not be read.
    public let leftOut: Int

    public init(layouts: [Layout], leftOut: Int = 0) {
        self.leftOut = leftOut
        self.layouts = layouts
    }

    /// Everything in them that needs the person's agreement.
    public var asking: [OpenItem] { layouts.flatMap(\.asking) }
}

/// The saved layouts, for those that only look.
public protocol LayoutProviding: Sendable {
    var layouts: [Layout] { get }
    var isComplete: Bool { get }
    /// Those deleted since the app started.
    var removed: Set<UUID> { get }
}

public struct NoLayouts: LayoutProviding {
    public init() {}
    public var layouts: [Layout] { [] }
    public var isComplete: Bool { true }
    public var removed: Set<UUID> { [] }
}

/// The person's layouts, kept in one file, with import and export.
public final class LayoutLibrary: LayoutProviding, @unchecked Sendable {
    /// A file of layouts larger than this is not one.
    private static let largest = 1_000_000

    private let format = VersionedFile<Layout>(name: "layouts", isValid: { $0.isValid })
    private let file: URL
    private let lock = NSLock()
    private var kept: [Layout] = []
    private var found: LibraryProblem?
    private var locked = false
    private var deleted: Set<UUID> = []

    public var removed: Set<UUID> { lock.withLock { deleted.subtracting(kept.map(\.id)) } }

    public init(file: URL, now: @Sendable () -> Date = { Date() }) {
        self.file = file
        (kept, found, locked) = format.load(file, at: now())
    }

    public var layouts: [Layout] { lock.withLock { kept } }
    public var problem: LibraryProblem? { lock.withLock { found } }

    /// Adds the layout, or replaces the one with its identifier.
    public func save(_ layout: Layout) -> Bool {
        guard layout.isValid else { return false }
        return change { layouts in
            if let index = layouts.firstIndex(where: { $0.id == layout.id }) {
                layouts[index] = layout
            } else {
                layouts.append(layout)
            }
        }
    }

    /// False when some saved layouts could not be read, so that one not listed may still exist.
    public var isComplete: Bool {
        lock.withLock {
            if case .unreadable = found { return false }
            return !locked
        }
    }

    /// Puts a layout back at its place in the list.
    public func insert(_ layout: Layout, at index: Int) -> Bool {
        guard layout.isValid else { return false }
        return change { layouts in
            layouts.removeAll { $0.id == layout.id }
            layouts.insert(layout, at: min(max(index, 0), layouts.count))
        }
    }

    /// Moves a layout to a place in the list.
    public func move(_ id: UUID, to index: Int) -> Bool {
        guard let layout = layouts.first(where: { $0.id == id }) else { return false }
        return insert(layout, at: index)
    }

    public func delete(_ id: UUID) -> Bool {
        guard change({ layouts in layouts.removeAll { $0.id == id } }) else { return false }
        lock.withLock { _ = deleted.insert(id) }
        return true
    }

    /// Agrees to one item of one layout. False when the layout does not hold it.
    public func approve(_ item: OpenItem, in id: UUID) -> Bool {
        var found = false
        let saved = change { layouts in
            guard let index = layouts.firstIndex(where: { $0.id == id }), layouts[index].everything.contains(item)
            else { return }
            layouts[index].approved.insert(item)
            found = true
        }
        return saved && found
    }

    /// Writes these layouts, or all of them, to a file to be shared. Agreements to commands stay here.
    public func export(_ ids: [UUID]? = nil, to place: URL) -> Bool {
        let shared = layouts.filter { ids?.contains($0.id) ?? true }.map { layout in
            var copy = layout
            copy.approved = []
            return copy
        }
        do {
            try format.write(shared, to: place)
            return true
        } catch {
            return false
        }
    }

    /// Reads a file without adding anything or running anything.
    public func reading(_ place: URL) -> Result<ImportPlan, ImportRefusal> {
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
        case .items(let layouts, dropped: let leftOut):
            guard !layouts.isEmpty else { return .failure(.empty) }
            guard layouts.allSatisfy({ $0.everything.allSatisfy(ItemCheck.showsAsItIs) }) else {
                return .failure(.hidden)
            }
            return .success(
                ImportPlan(
                    layouts: layouts.map { layout in
                        var copy = layout
                        copy.approved = []
                        return copy
                    }, leftOut: leftOut))
        }
    }

    /// Adds what a file holds beside what is already here.
    public func accept(_ plan: ImportPlan, allowing: Bool) -> Bool {
        change { layouts in
            for var layout in plan.layouts {
                if layouts.contains(where: { $0.id == layout.id }) { layout.id = UUID() }
                let used = Set(layouts.map(\.name))
                if used.contains(layout.name) {
                    var number = 2
                    while used.contains("\(layout.name) \(number)") { number += 1 }
                    layout.name = "\(layout.name) \(number)"
                }
                layout.approved = allowing ? Set(layout.asking) : []
                layouts.append(layout)
            }
        }
    }

    /// Puts these in place of every one kept, as a restored backup does.
    public func replace(_ items: [Layout]) -> Bool {
        let before = Set(layouts.map(\.id))
        guard change({ list in list = items.filter(\.isValid) }) else { return false }
        lock.withLock { deleted.formUnion(before) }
        return true
    }

    private func change(_ edit: (inout [Layout]) -> Void) -> Bool {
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
