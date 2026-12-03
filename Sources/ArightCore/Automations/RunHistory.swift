import Foundation

/// What came of one run of an automation.
public enum RunResult: Equatable, Sendable, Codable {
    case ran
    /// It ran, but this many steps could not be done.
    case skipped(Int)
    case putBack
    case stopped
    case needsPermission
    /// A condition was not met.
    case heldBack
}

/// When an automation ran and what came of it. No window or app is named.
public struct RunRecord: Equatable, Sendable, Codable {
    public let date: Date
    public let result: RunResult

    public init(date: Date, result: RunResult) {
        self.date = date
        self.result = result
    }
}

/// The last few runs of each automation, newest first, kept in one file.
public final class RunHistory: @unchecked Sendable {
    private struct Entry: Codable, Sendable {
        let automation: UUID
        let run: RunRecord
    }

    static let kept = 5

    private let format = VersionedFile<Entry>(name: "runs", isValid: { _ in true })
    private let file: URL?
    private let lock = NSLock()
    /// Newest first.
    private var entries: [Entry] = []
    private var locked = false

    /// Without a file the history lasts as long as the app does.
    public init(file: URL?, now: @Sendable () -> Date = { Date() }) {
        self.file = file
        if let file { (entries, _, locked) = format.load(file, at: now()) }
    }

    public func records(for id: UUID) -> [RunRecord] {
        lock.withLock { entries.filter { $0.automation == id }.map(\.run) }
    }

    public func add(_ record: RunRecord, for id: UUID) {
        change { entries in
            // One after another say no more than the latest, and would push out the real runs.
            if record.result == .heldBack, let latest = entries.firstIndex(where: { $0.automation == id }),
                entries[latest].run.result == .heldBack
            {
                entries.remove(at: latest)
            }
            entries.insert(Entry(automation: id, run: record), at: 0)
            var count = 0
            entries.removeAll { entry in
                guard entry.automation == id else { return false }
                count += 1
                return count > Self.kept
            }
        }
    }

    /// Forgets the runs of automations that no longer exist.
    public func keepOnly(_ ids: Set<UUID>) {
        guard lock.withLock({ entries.contains { !ids.contains($0.automation) } }) else { return }
        change { entries in entries.removeAll { !ids.contains($0.automation) } }
    }

    private func change(_ edit: (inout [Entry]) -> Void) {
        lock.withLock {
            edit(&entries)
            // A file that must not be overwritten, or cannot be written, never gets in the way of a run.
            if let file, !locked { try? format.write(entries, to: file) }
        }
    }
}
