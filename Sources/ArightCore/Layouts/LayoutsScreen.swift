import Foundation

/// Everything the Layouts page shows that its model knows.
public struct LayoutsScreen: Equatable, Sendable {
    public var layouts: [Layout]
    /// The layout open for changing.
    public var open: UUID?
    /// What saving now would keep. Nil when the screen cannot be saved.
    public var current: Layout?
    /// A file read and waiting for the person's answer.
    public var importing: ImportPlan?
    public var shortcuts: [UUID: Shortcut]
    /// Apps that may be put in a seat.
    public var apps: [SeatApp]
    public var message: LayoutsMessage?
    /// The layout just deleted, which can be brought back.
    public var deleted: Layout?

    public init(
        layouts: [Layout] = [], open: UUID? = nil, current: Layout? = nil, importing: ImportPlan? = nil,
        shortcuts: [UUID: Shortcut] = [:], apps: [SeatApp] = []
    ) {
        self.layouts = layouts
        self.open = open
        self.current = current
        self.importing = importing
        self.shortcuts = shortcuts
        self.apps = apps
    }

    public var editing: Layout? { layouts.first { $0.id == open } }
}
