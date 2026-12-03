import Foundation

/// What the Automations page has to tell the person.
public enum AutomationsMessage: Equatable, Sendable {
    case library(LibraryProblem)
    /// Opening it would run something.
    case refusedItem
    case refusedLink
    /// One was written to a file.
    case saved
    case cannotExport
    case refusedFile(BackupRefusal)
}

/// Everything the Automations page shows that its model knows.
public struct AutomationsScreen: Equatable, Sendable {
    public var automations: [Automation]
    public var layouts: [Layout]
    public var shapes: [UserShape]
    public var apps: [SeatApp]
    /// The names of the screens connected now.
    public var displays: [String]
    public var outputs: [SoundOutput]
    /// The steps each automation could not do when it was last tried.
    public var skipped: [Automation.ID: [AutomationStep]]
    public var deleted: Automation?
    public var message: AutomationsMessage?
    /// The automation picked in the list.
    public var selected: UUID?
    /// The last runs of each, newest first.
    public var history: [Automation.ID: [RunRecord]]
    /// The one just tried, while what that did can be put back.
    public var tried: UUID?
    /// One read from a file and waiting for a yes.
    public var incoming: SharedAutomation?
    /// The apps that conditions ask about and that are open.
    public var running: Set<String> = []
    /// The keys of those started by keys. The page fills this in.
    public var shortcuts: [Automation.ID: Shortcut] = [:]

    public init(
        automations: [Automation] = [], layouts: [Layout] = [], shapes: [UserShape] = [], apps: [SeatApp] = [],
        displays: [String] = [], outputs: [SoundOutput] = [], skipped: [Automation.ID: [AutomationStep]] = [:],
        deleted: Automation? = nil, message: AutomationsMessage? = nil, selected: UUID? = nil,
        history: [Automation.ID: [RunRecord]] = [:]
    ) {
        self.selected = selected
        self.history = history
        self.automations = automations
        self.layouts = layouts
        self.shapes = shapes
        self.apps = apps
        self.displays = displays
        self.outputs = outputs
        self.skipped = skipped
        self.deleted = deleted
        self.message = message
    }

    /// The one on show: the picked one, or the first.
    public var editing: Automation? { automations.first { $0.id == selected } ?? automations.first }

    /// Whether the thing a step is about no longer exists, or is not connected.
    public func isGone(_ step: AutomationStep) -> Bool {
        switch step {
        case .layout(let id): !layouts.contains { $0.id == id }
        case .shape(let id): !shapes.contains { $0.id == id }
        case .sound(let uid, _): !outputs.contains { $0.uid == uid }
        case .open, .hideOthers, .link, .wait: false
        }
    }
}
