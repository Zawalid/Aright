import CoreGraphics
import Foundation
import Observation

/// An app a seat can ask for.
public struct SeatApp: Equatable, Sendable, Identifiable {
    public var id: String { bundleID }
    public let bundleID: String
    public let name: String

    public init(bundleID: String, name: String) {
        self.bundleID = bundleID
        self.name = name
    }
}

/// What the Shapes page has to tell the person.
public enum ShapesMessage: Equatable, Sendable {
    case cannotCapture(Capture.Failure)
    case library(LibraryProblem)
}

/// The state behind the Shapes page and the drawing overlay: the shapes, the one being edited, and what stops it.
@MainActor
@Observable
public final class ShapesModel {
    public private(set) var shapes: [UserShape] = []
    public private(set) var editor: ShapeEditor?
    /// Why the last edit did nothing.
    public private(set) var refusal: EditRefusal?
    public private(set) var message: ShapesMessage?
    public private(set) var screen: ScreenInfo?
    /// The apps with a window open on that screen.
    public private(set) var apps: [SeatApp] = []
    /// True while a change of shape waits for the person to give up their changes.
    public private(set) var isAskingToDiscard = false

    private let library: ShapeLibrary
    private let system: any WindowSystem
    private let preference: @Sendable (String) -> AppPreference
    private let changed: @Sendable () async -> Void
    private var waiting: ShapeEditor?
    /// The shape as it was opened, to tell whether anything was done to it.
    private var opened: UserShape?

    public init(
        library: ShapeLibrary, system: any WindowSystem,
        preference: @escaping @Sendable (String) -> AppPreference,
        changed: @escaping @Sendable () async -> Void = {}
    ) {
        self.library = library
        self.system = system
        self.preference = preference
        self.changed = changed
        shapes = library.shapes
    }

    /// A new shape, or one that differs from what is saved.
    public var hasUnsavedChanges: Bool {
        guard let editor else { return false }
        return !shapes.contains(editor.shape)
    }

    /// Whether anything was done since the shape was opened.
    public var hasDrawn: Bool { editor.map { $0.shape != opened } ?? false }

    /// The page is shown for the screen being worked on, which may have changed since it was last looked at.
    public func appear() async {
        await look(screen: nil)
        shapes = library.shapes
        message = library.problem.map { .library($0) }
        if editor == nil, let first = shapes.first { show(ShapeEditor(shape: first)) }
    }

    /// Lists the shapes again, after they were saved from somewhere else.
    public func reload() {
        shapes = library.shapes
    }

    public func new() async {
        await look(screen: nil)
        switchTo(ShapeEditor.new(orientation: orientation))
    }

    /// A fresh shape for drawing over that screen. Whatever was being edited is given up.
    public func drawNew(screen id: ScreenID) async {
        await look(screen: id)
        shapes = library.shapes
        show(ShapeEditor.new(orientation: orientation))
    }

    public func open(_ id: UUID) async {
        guard id != editor?.shape.id, let shape = library.shapes.first(where: { $0.id == id }) else { return }
        switchTo(ShapeEditor(shape: shape))
    }

    /// An unsaved copy of the open shape.
    public func duplicate() async {
        guard var copy = editor?.shape else { return }
        let name = copy.name.isEmpty ? nextName() : "\(copy.name) copy"
        copy = UserShape(
            id: UUID(), name: name, partition: copy.partition, rules: copy.rules, inCycle: copy.inCycle,
            orientation: copy.orientation)
        // The original's changes live on in the copy, so nothing is lost.
        show(ShapeEditor(shape: copy))
    }

    /// An unsaved shape drawn like a built in one.
    public func duplicate(_ entry: MapEntry, name: String) async {
        await look(screen: nil)
        let drawn = Partition(seats: entry.seats) ?? (try? Capture.partition(entry.seats).get())
        guard let partition = drawn else { return }
        let rules = partition.seats.indices.map { $0 == 0 ? SeatRule.inUse : .next }
        switchTo(
            ShapeEditor(
                shape: UserShape(
                    id: UUID(), name: name, partition: partition, rules: rules, inCycle: true,
                    orientation: orientation)))
    }

    public func edit(_ change: (inout ShapeEditor) -> EditRefusal?) {
        guard var next = editor else { return }
        refusal = change(&next)
        message = nil
        editor = next
    }

    public func select(_ seat: Int?) {
        editor?.selected = seat
        refusal = nil
    }

    public func rename(_ name: String) {
        update { $0.name = name }
    }

    public func setInCycle(_ inCycle: Bool) {
        update { $0.inCycle = inCycle }
    }

    /// A shape from where the windows are: each seat asks for that window's app, the focused one is "in use".
    public func captureWindows() async {
        await look(screen: nil)
        let snapshot = await system.snapshot()
        let preference = self.preference
        guard
            let candidates = CandidateSelector.select(snapshot, preference: preference, screenOverride: screen?.id)
        else {
            message = .cannotCapture(.notStraightCuts)
            return
        }
        let area = candidates.screen.usable
        let frames = candidates.ordered.map { window in
            CGRect(
                x: (window.frame.minX - area.minX) / max(area.width, 1),
                y: (window.frame.minY - area.minY) / max(area.height, 1),
                width: window.frame.width / max(area.width, 1), height: window.frame.height / max(area.height, 1))
        }
        switch Capture.partition(frames) {
        case .failure(let failure):
            message = .cannotCapture(failure)
        case .success(let partition):
            let rules = candidates.ordered.enumerated().map { index, window in
                index == 0 ? SeatRule.inUse : .app(window.bundleID, orNext: true)
            }
            switchTo(
                ShapeEditor(
                    shape: UserShape(
                        id: UUID(), name: nextName(), partition: partition, rules: rules, inCycle: true,
                        orientation: orientation)))
        }
    }

    /// False when it could not be kept, with the reason in `message`.
    public func save() async -> Bool {
        guard var shape = editor?.shape else { return false }
        let name = shape.name.trimmingCharacters(in: .whitespacesAndNewlines)
        shape.name = name.isEmpty ? nextName() : name
        guard library.save(shape) else {
            message = .library(library.problem ?? .cannotSave)
            return false
        }
        var kept = ShapeEditor(shape: shape)
        kept.selected = editor?.selected
        show(kept)
        shapes = library.shapes
        await changed()
        return true
    }

    /// Removes the open shape. The page asks the person before calling this.
    public func delete() async {
        guard let id = editor?.shape.id else { return }
        if shapes.contains(where: { $0.id == id }) {
            guard library.delete(id) else {
                message = .library(library.problem ?? .cannotSave)
                return
            }
            shapes = library.shapes
            await changed()
        }
        editor = nil
        if let first = shapes.first { show(ShapeEditor(shape: first)) }
    }

    public func discard() {
        let next = waiting ?? shapes.first.map { ShapeEditor(shape: $0) }
        editor = nil
        if let next { show(next) } else { clearAsking() }
    }

    public func keepEditing() {
        clearAsking()
    }

    private var orientation: Orientation { screen.map { Orientation(area: $0.usable) } ?? .landscape }

    private func switchTo(_ next: ShapeEditor) {
        // Only a blank new shape, or one already saved, can be left without asking.
        if hasUnsavedChanges, hasDrawn || editor?.shape.partition != .whole {
            waiting = next
            isAskingToDiscard = true
        } else {
            show(next)
        }
    }

    private func show(_ next: ShapeEditor) {
        editor = next
        opened = next.shape
        refusal = nil
        message = nil
        clearAsking()
    }

    private func clearAsking() {
        waiting = nil
        isAskingToDiscard = false
    }

    private func update(_ change: (inout UserShape) -> Void) {
        guard var shape = editor?.shape else { return }
        change(&shape)
        editor?.shape = shape
    }

    private func nextName() -> String {
        let used = Set(library.shapes.map(\.name))
        var number = library.shapes.count + 1
        while used.contains("Shape \(number)") { number += 1 }
        return "Shape \(number)"
    }

    private func look(screen id: ScreenID?) async {
        guard system.isTrusted else { return }
        let snapshot = await system.snapshot()
        let preference = self.preference
        let candidates = CandidateSelector.select(snapshot, preference: preference, screenOverride: id)
        let wanted = id ?? candidates?.screen.id ?? snapshot.pointerScreen
        screen = snapshot.screens.first { $0.id == wanted } ?? snapshot.screens.first
        var seen: Set<String> = []
        let windows = candidates?.screen.id == screen?.id ? candidates?.ordered ?? [] : []
        apps = windows.filter { seen.insert($0.bundleID).inserted }
            .map { SeatApp(bundleID: $0.bundleID, name: $0.appName) }
    }
}
