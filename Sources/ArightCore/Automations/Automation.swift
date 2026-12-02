import Foundation

/// A time of day on chosen days.
public struct DayTime: Equatable, Sendable, Codable {
    public var hour: Int
    public var minute: Int
    /// As a calendar numbers them: 1 is Sunday.
    public var weekdays: Set<Int>

    public init(hour: Int, minute: Int, weekdays: Set<Int>) {
        self.hour = hour
        self.minute = minute
        self.weekdays = weekdays
    }

    public var isValid: Bool {
        (0..<24).contains(hour) && (0..<60).contains(minute) && !weekdays.isEmpty
            && weekdays.isSubset(of: Set(1...7))
    }
}

/// What starts an automation.
public enum Trigger: Equatable, Sendable, Codable {
    /// A screen with this name is connected.
    case display(String)
    case appOpens(String)
    case appQuits(String)
    case time(DayTime)
    case wake
    /// A screen with this name is disconnected.
    case displayGone(String)
    /// The person presses the keys they gave it.
    case shortcut

    /// Whether there is a moment when it is over: the screen goes, or the app quits.
    public var canEnd: Bool {
        switch self {
        case .display, .appOpens: true
        case .appQuits, .time, .wake, .displayGone, .shortcut: false
        }
    }
}

/// One thing an automation does.
public enum AutomationStep: Equatable, Sendable, Codable {
    case layout(UUID)
    case shape(UUID)
    case open(OpenItem)
    case hideOthers(kept: [String])
    case link(URL)
    /// The output by its lasting identifier, with the name to show while it is not connected.
    case sound(uid: String, name: String)
    /// Nothing for a while, so that what was opened before has time to be there.
    case wait(seconds: Int)

    public static let longestWait = 600
}

public struct Automation: Equatable, Sendable, Codable, Identifiable {
    public var id: UUID
    public var name: String
    public var isOn: Bool
    public var trigger: Trigger
    public var steps: [AutomationStep]
    /// Whether to undo what it did when its trigger is over.
    public var putsBack: Bool

    public init(id: UUID, name: String, isOn: Bool, trigger: Trigger, steps: [AutomationStep], putsBack: Bool) {
        self.id = id
        self.name = name
        self.isOn = isOn
        self.trigger = trigger
        self.steps = steps
        self.putsBack = putsBack
    }

    public var isValid: Bool {
        let waits = steps.allSatisfy { step in
            if case .wait(let seconds) = step { (1...AutomationStep.longestWait).contains(seconds) } else { true }
        }
        if case .time(let time) = trigger { return waits && time.isValid }
        return waits
    }
}
