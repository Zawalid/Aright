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
    /// Its `aright://run` link is opened.
    case link

    /// Whether there is a moment when it is over: the screen goes, or the app quits.
    public var canEnd: Bool {
        switch self {
        case .display, .appOpens: true
        case .appQuits, .time, .wake, .displayGone, .shortcut, .link: false
        }
    }
}

/// Something that must be so for an automation to start by itself.
public enum AutomationCondition: Hashable, Sendable, Codable {
    /// Only on these days, numbered as a calendar numbers them.
    case days(Set<Int>)
    /// Only from one time of day until another, in minutes after midnight. Past midnight when the second is earlier.
    case hours(from: Int, to: Int)
    case screen(String, connected: Bool)
    case app(String, open: Bool)

    public var isValid: Bool {
        switch self {
        case .days(let days): !days.isEmpty && days.isSubset(of: Set(1...7))
        case .hours(let from, let to): (0..<1440).contains(from) && (0..<1440).contains(to) && from != to
        case .screen, .app: true
        }
    }

    /// Whether the clock and the calendar alone decide it.
    var isAboutTime: Bool {
        switch self {
        case .days, .hours: true
        case .screen, .app: false
        }
    }

    public func holds(now: Date, calendar: Calendar, screens: Set<String>, running: Set<String>) -> Bool {
        switch self {
        case .days(let days):
            return days.contains(calendar.component(.weekday, from: now))
        case .hours(let from, let to):
            let time = calendar.dateComponents([.hour, .minute], from: now)
            let minute = (time.hour ?? 0) * 60 + (time.minute ?? 0)
            return from < to ? (from..<to).contains(minute) : minute >= from || minute < to
        case .screen(let name, let connected):
            return screens.contains(name) == connected
        case .app(let app, let open):
            return running.contains(app) == open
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
    /// All of these must hold when it starts by itself.
    public var conditions: [AutomationCondition]

    public init(
        id: UUID, name: String, isOn: Bool, trigger: Trigger, steps: [AutomationStep], putsBack: Bool,
        conditions: [AutomationCondition] = []
    ) {
        self.conditions = conditions
        self.id = id
        self.name = name
        self.isOn = isOn
        self.trigger = trigger
        self.steps = steps
        self.putsBack = putsBack
    }

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        id = try values.decode(UUID.self, forKey: .id)
        name = try values.decode(String.self, forKey: .name)
        isOn = try values.decode(Bool.self, forKey: .isOn)
        trigger = try values.decode(Trigger.self, forKey: .trigger)
        steps = try values.decode([AutomationStep].self, forKey: .steps)
        putsBack = try values.decode(Bool.self, forKey: .putsBack)
        // Saved before there were any.
        conditions = try values.decodeIfPresent([AutomationCondition].self, forKey: .conditions) ?? []
    }

    public var isValid: Bool {
        let waits = steps.allSatisfy { step in
            if case .wait(let seconds) = step { (1...AutomationStep.longestWait).contains(seconds) } else { true }
        }
        let sound = waits && conditions.allSatisfy(\.isValid)
        if case .time(let time) = trigger { return sound && time.isValid }
        return sound
    }
}
