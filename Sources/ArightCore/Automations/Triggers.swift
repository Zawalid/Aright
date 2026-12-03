import Foundation

/// Something that happened on the Mac.
public enum MacEvent: Equatable, Sendable {
    /// The names of every connected screen, after a change.
    case displays([String])
    case appOpened(String)
    case appQuit(String)
    case woke
    /// The time of this automation has come.
    case time(UUID)
    /// The keys of this automation were pressed.
    case shortcut(UUID)
    /// The link of this automation was opened.
    case link(UUID)
}

/// The automations to start and those whose trigger is over, in list order.
public struct Firing: Equatable, Sendable {
    public let starts: [UUID]
    public let ends: [UUID]

    public init(starts: [UUID], ends: [UUID]) {
        self.starts = starts
        self.ends = ends
    }
}

/// Matches what happens against what the automations wait for.
public struct Triggers: Sendable {
    /// One automation does not start again sooner than this, so that two cannot set each other off.
    private static let rest: TimeInterval = 10

    private var displays: Set<String>
    private var started: [UUID: Date] = [:]

    public init(displays: [String]) {
        self.displays = Set(displays)
    }

    public mutating func firing(for event: MacEvent, in automations: [Automation], now: Date) -> Firing {
        let wanted: (Automation) -> Bool
        let over: (Automation) -> Bool
        switch event {
        case .displays(let names):
            let next = Set(names)
            let (came, went) = (next.subtracting(displays), displays.subtracting(next))
            displays = next
            wanted = {
                switch $0.trigger {
                case .display(let name): came.contains(name)
                case .displayGone(let name): went.contains(name)
                default: false
                }
            }
            over = { if case .display(let name) = $0.trigger { went.contains(name) } else { false } }
        case .appOpened(let app):
            wanted = { $0.trigger == .appOpens(app) }
            over = { _ in false }
        case .appQuit(let app):
            wanted = { $0.trigger == .appQuits(app) }
            over = { $0.trigger == .appOpens(app) }
        case .woke:
            wanted = { $0.trigger == .wake }
            over = { _ in false }
        case .time(let id):
            wanted = { if case .time = $0.trigger { $0.id == id } else { false } }
            over = { _ in false }
        case .shortcut(let id):
            wanted = { $0.trigger == .shortcut && $0.id == id }
            over = { _ in false }
        case .link(let id):
            wanted = { $0.trigger == .link && $0.id == id }
            over = { _ in false }
        }
        var starts: [UUID] = []
        for automation in automations where automation.isOn && wanted(automation) {
            // Keys are pressed on purpose; everything else could set itself off again.
            if automation.trigger != .shortcut, let last = started[automation.id],
                now.timeIntervalSince(last) < Self.rest
            {
                continue
            }
            started[automation.id] = now
            starts.append(automation.id)
        }
        // One switched off since it started still has things to put back.
        let ends = automations.filter(over).map(\.id)
        // Once over, it may start again at once: a cable pushed back in is a new start.
        for id in ends { started[id] = nil }
        return Firing(starts: starts, ends: ends)
    }
}
