import Foundation

/// What an automation is doing now: why it cannot run, or what it is waiting for.
public enum AutomationStatus: Equatable, Sendable {
    case needsStep, off
    /// When its time next comes.
    case at(Date)
    case screen(String, connected: Bool)
    case appOpens(String)
    case appQuits(String)
    case wake
    case screenGone(String, connected: Bool)
    case shortcut
    case link
    /// It would not start now, because this is not so.
    case held(AutomationCondition)
}

extension Automation {
    /// How many of its times are looked through for one that its conditions allow.
    private static var looked: Int { 60 }

    /// - Parameters:
    ///   - screens: the names of the screens connected now.
    ///   - running: the apps its conditions ask about that are open now.
    public func status(
        screens: [String], running: Set<String> = [], now: Date, calendar: Calendar = .current
    ) -> AutomationStatus {
        if steps.isEmpty { return .needsStep }
        guard isOn else { return .off }
        // A time to come is judged by the clock then, everything else as it is now.
        var timed = false
        if case .time = trigger { timed = true }
        let unmet = conditions.first { condition in
            !(timed && condition.isAboutTime)
                && !condition.holds(now: now, calendar: calendar, screens: Set(screens), running: running)
        }
        if let unmet { return .held(unmet) }
        switch trigger {
        case .time(let time):
            var from = now
            var refusal: AutomationCondition?
            for _ in 0..<Self.looked {
                guard let next = Schedule.next(time, after: from, calendar: calendar) else { break }
                let against = conditions.first {
                    $0.isAboutTime && !$0.holds(now: next, calendar: calendar, screens: [], running: [])
                }
                guard let against else { return .at(next) }
                refusal = refusal ?? against
                from = next
            }
            return refusal.map { .held($0) } ?? .off
        case .display(let name): return .screen(name, connected: screens.contains(name))
        case .appOpens(let app): return .appOpens(app)
        case .appQuits(let app): return .appQuits(app)
        case .wake: return .wake
        case .displayGone(let name): return .screenGone(name, connected: screens.contains(name))
        case .shortcut: return .shortcut
        case .link: return .link
        }
    }
}
