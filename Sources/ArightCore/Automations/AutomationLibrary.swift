import Foundation

/// The person's automations, in the order they run, kept in one file.
public final class AutomationLibrary: @unchecked Sendable {
    private let format = VersionedFile<Automation>(name: "automations", isValid: { $0.isValid })
    private let file: URL
    private let lock = NSLock()
    private var kept: [Automation] = []
    private var found: LibraryProblem?
    private var locked = false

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
        change { list in list.removeAll { $0.id == id } }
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
