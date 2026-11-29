import ArightCore
import Foundation

/// Screens come and go in bursts; they are read once they have been quiet.
struct Settling {
    static let quiet: TimeInterval = 2
    private var changed: Date?

    mutating func change(at date: Date) {
        changed = date
    }

    /// True once for each burst.
    mutating func isDue(at date: Date) -> Bool {
        guard let changed, date.timeIntervalSince(changed) >= Self.quiet else { return false }
        self.changed = nil
        return true
    }
}

/// A Mac that wakes to a locked screen has woken for the person once they unlock it.
struct WakeGate {
    private static let patience: TimeInterval = 600
    /// Screens, above all those behind a dock, can take some seconds to come back after a wake.
    private static let returning: TimeInterval = 10
    private(set) var isLocked = false
    private var isAsleep = false
    private var woken: Date?
    private var stirred: Date?

    mutating func sleep() {
        isAsleep = true
    }

    mutating func lock() {
        isLocked = true
    }

    /// When the connected screens may be believed, no earlier than `date`. Nil while asleep or locked.
    func screensReady(after date: Date) -> Date? {
        guard !isAsleep, !isLocked else { return nil }
        return max(date, stirred?.addingTimeInterval(Self.returning) ?? date)
    }

    /// Whether the wake counts now.
    mutating func woke(at date: Date) -> Bool {
        isAsleep = false
        stirred = date
        woken = isLocked ? date : nil
        return !isLocked
    }

    mutating func unlock(at date: Date) -> Bool {
        isLocked = false
        // An unlock means the Mac is awake, whether or not the wake was heard.
        isAsleep = false
        stirred = date
        defer { woken = nil }
        return woken.map { date.timeIntervalSince($0) <= Self.patience } ?? false
    }
}

/// Which automation times are coming.
struct Alarm {
    private struct Entry {
        var time: DayTime
        /// Nothing at or before this moment is still to come.
        var after: Date
    }

    private var entries: [UUID: Entry] = [:]
    private var order: [UUID] = []

    /// A time already listed keeps its place, so that listing again does not lose one about to come. A new or changed
    /// one counts from now.
    mutating func set(_ times: [(UUID, DayTime)], now: Date) {
        var next: [UUID: Entry] = [:]
        for (id, time) in times {
            if let known = entries[id], known.time == time {
                next[id] = known
            } else {
                next[id] = Entry(time: time, after: now)
            }
        }
        entries = next
        order = times.map(\.0)
    }

    /// When to look again.
    func next(calendar: Calendar, now: Date) -> Date? {
        entries.values.compactMap { entry in
            Schedule.next(
                entry.time, after: max(entry.after, now.addingTimeInterval(-Schedule.grace)), calendar: calendar)
        }.min()
    }

    /// Those whose time has just come, in list order. One noticed late, or while locked, is passed over.
    mutating func due(calendar: Calendar, now: Date, locked: Bool) -> [UUID] {
        var result: [UUID] = []
        for id in order {
            guard var entry = entries[id] else { continue }
            let from = max(entry.after, now.addingTimeInterval(-Schedule.grace - 1))
            guard let time = Schedule.next(entry.time, after: from, calendar: calendar), time <= now else { continue }
            entry.after = time
            entries[id] = entry
            if !locked, now.timeIntervalSince(time) <= Schedule.grace { result.append(id) }
        }
        return result
    }
}
