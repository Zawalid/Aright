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
}

extension Automation {
    /// - Parameter screens: the names of the screens connected now.
    public func status(screens: [String], now: Date, calendar: Calendar = .current) -> AutomationStatus {
        if steps.isEmpty { return .needsStep }
        guard isOn else { return .off }
        switch trigger {
        case .time(let time):
            return Schedule.next(time, after: now, calendar: calendar).map { .at($0) } ?? .off
        case .display(let name): return .screen(name, connected: screens.contains(name))
        case .appOpens(let app): return .appOpens(app)
        case .appQuits(let app): return .appQuits(app)
        case .wake: return .wake
        case .displayGone(let name): return .screenGone(name, connected: screens.contains(name))
        case .shortcut: return .shortcut
        }
    }
}
