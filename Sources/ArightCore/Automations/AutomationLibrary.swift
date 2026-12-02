import Foundation

/// The saved automations, for those that only look.
public protocol AutomationProviding: Sendable {
    var automations: [Automation] { get }
    /// False when some saved ones could not be read, so that one not listed may still exist.
    var isComplete: Bool { get }
    /// Those deleted since the app started.
    var removed: Set<UUID> { get }
}

public struct NoAutomations: AutomationProviding {
    public init() {}
    public var automations: [Automation] { [] }
    public var isComplete: Bool { true }
    public var removed: Set<UUID> { [] }
}

/// The person's automations, in the order they run, kept in one file.
public final class AutomationLibrary: AutomationProviding, @unchecked Sendable {
    private let format = VersionedFile<Automation>(name: "automations", isValid: { $0.isValid })
    private let file: URL
    private let lock = NSLock()
    private var kept: [Automation] = []
    private var found: LibraryProblem?
    private var locked = false
    private var deleted: Set<UUID> = []

    public var removed: Set<UUID> { lock.withLock { deleted.subtracting(kept.map(\.id)) } }

    public var isComplete: Bool {
        lock.withLock {
            if case .unreadable = found { return false }
            return !locked
        }
    }

    public init(file: URL, now: @Sendable () -> Date = { Date() }) {
        self.file = file
        (kept, found, locked) = format.load(file, at: now())
    }

    public var automations: [Automation] { lock.withLock { kept } }
    public var problem: LibraryProblem? { lock.withLock { found } }

    /// Adds the automation, or replaces the one with its identifier.
    public func save(_ automation: Automation) -> Bool {
        guard automation.isValid else { return false }
        return change { list in
            if let index = list.firstIndex(where: { $0.id == automation.id }) {
                list[index] = automation
            } else {
                list.append(automation)
            }
        }
    }

    public func delete(_ id: UUID) -> Bool {
        guard change({ list in list.removeAll { $0.id == id } }) else { return false }
        lock.withLock { _ = deleted.insert(id) }
        return true
    }

    /// Puts an automation at a place in the list.
    public func insert(_ automation: Automation, at index: Int) -> Bool {
        guard automation.isValid else { return false }
        return change { list in
            list.removeAll { $0.id == automation.id }
            list.insert(automation, at: min(max(index, 0), list.count))
        }
    }

    public func move(_ id: UUID, to index: Int) -> Bool {
        guard let automation = automations.first(where: { $0.id == id }) else { return false }
        return insert(automation, at: index)
    }

    /// Puts these in place of every one kept, as a restored backup does.
    public func replace(_ items: [Automation]) -> Bool {
        let before = Set(automations.map(\.id))
        guard change({ list in list = items.filter(\.isValid) }) else { return false }
        lock.withLock { deleted.formUnion(before) }
        return true
    }

    private func change(_ edit: (inout [Automation]) -> Void) -> Bool {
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
