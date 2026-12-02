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
    /// The open layout's boxes, with what was done to them since it was opened.
    public var editor: ShapeEditor?
    /// Why the last change to the boxes did nothing.
    public var refusal: EditRefusal?
    /// The apps with a window open now.
    public var present: Set<String> = []
    /// The screens connected now, by name.
    public var screens: [String] = []
    /// What opening the open layout would do now. Nil while the screen cannot be read.
    public var forecast: LayoutForecast?
    /// What came of each layout the last time it was opened. Kept only while Aright runs.
    public var opened: [UUID: LayoutReport] = [:]
    /// The layout whose opening can still be undone.
    public var undoable: UUID?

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
