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

/// The state behind the Shapes page and the drawing overlay. On the page every change is saved as it is made; a drawing
/// is kept only when the person saves it.
@MainActor
@Observable
public final class ShapesModel {
    public private(set) var shapes: [UserShape] = []
    public private(set) var editor: ShapeEditor?
    /// True while the starting points are on show.
    public private(set) var isChoosing = false
    /// Why the last edit did nothing.
    public private(set) var refusal: EditRefusal?
    public private(set) var message: ShapesMessage?
    public private(set) var screen: ScreenInfo?
    /// The apps with a window open on that screen.
    public private(set) var apps: [SeatApp] = []
    /// The windows on that screen as a shape, when they can be one.
    public private(set) var captured: UserShape?
    public private(set) var captureProblem: Capture.Failure?
    /// The shape just deleted, which can be brought back.
    public private(set) var deleted: UserShape?

    private static let quiet = Duration.milliseconds(200)

    private let library: ShapeLibrary
    private let system: any WindowSystem
    private let preference: @Sendable (String) -> AppPreference
    private let autosaves: Bool
    private let changed: @Sendable () async -> Void
    private var telling: Task<Void, Never>?
    private var deletedPlace = 0
    /// The shape as it was opened, to tell whether anything was done to it.
    private var opened: UserShape?

    public init(
        library: ShapeLibrary, system: any WindowSystem,
        preference: @escaping @Sendable (String) -> AppPreference, autosaves: Bool = true,
        changed: @escaping @Sendable () async -> Void = {}
    ) {
        self.library = library
        self.system = system
        self.preference = preference
        self.autosaves = autosaves
        self.changed = changed
        shapes = library.shapes
    }

    /// Whether anything was done since the shape was opened.
    public var hasDrawn: Bool { editor.map { $0.shape != opened } ?? false }

    /// The page is shown for the screen being worked on, which may have changed since it was last looked at.
    public func appear() async {
        await look(screen: nil)
        shapes = library.shapes
        message = library.problem.map { .library($0) }
        if editor == nil, !isChoosing, let first = shapes.first { show(ShapeEditor(shape: first)) }
        if editor == nil { isChoosing = true }
    }

    /// Lists the shapes again, after they were saved from somewhere else.
    public func reload() {
        shapes = library.shapes
    }

    public func startChoosing() async {
        await look(screen: nil)
        isChoosing = true
        editor = nil
        refusal = nil
        message = nil
    }

    public func open(_ id: UUID) async {
        guard id != editor?.shape.id, let shape = library.shapes.first(where: { $0.id == id }) else { return }
        show(ShapeEditor(shape: shape))
    }

    public func create(_ template: ShapeTemplate, name: String) async {
        await look(screen: nil)
        add(template.shape(name: unused(name), orientation: orientation))
    }

    /// A shape from where the windows are: each seat asks for that window's app, the focused one is "in use".
    public func createFromWindows(name: String) async {
        await look(screen: nil)
        guard let captured else {
            message = .cannotCapture(captureProblem ?? .notStraightCuts)
            return
        }
        add(copy(captured, name: unused(name)))
    }

    public func duplicate() async {
        guard let shape = editor?.shape else { return }
        add(copy(shape, name: unused("\(shape.name) copy")))
    }

    /// A shape drawn like a built in one.
    public func duplicate(_ entry: MapEntry, name: String) async {
        await look(screen: nil)
        let drawn = Partition(seats: entry.seats) ?? (try? Capture.partition(entry.seats).get())
        guard let partition = drawn else { return }
        let rules = partition.seats.indices.map { $0 == 0 ? SeatRule.inUse : .next }
        add(
            UserShape(
                id: UUID(), name: unused(name), partition: partition, rules: rules, inCycle: true,
                orientation: orientation))
    }

    /// A fresh shape for drawing over that screen. Nothing is saved until `save`.
    public func drawNew(screen id: ScreenID) async {
        await look(screen: id)
        shapes = library.shapes
        show(ShapeEditor.new(orientation: orientation))
    }

    public func edit(_ change: (inout ShapeEditor) -> EditRefusal?) {
        guard var next = editor else { return }
        refusal = change(&next)
        let altered = next.shape != editor?.shape
        editor = next
        guard altered else { return }
        deleted = nil
        keep()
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

    /// Takes a shape out of the cycle without opening it. It stays in the list, to be put back.
    public func leaveOut(_ id: UUID) async {
        guard var shape = library.shapes.first(where: { $0.id == id }), shape.inCycle else { return }
        shape.inCycle = false
        guard library.save(shape) else {
            message = .library(library.problem ?? .cannotSave)
            return
        }
        shapes = library.shapes
        if editor?.shape.id == id { editor?.shape.inCycle = false }
        await changed()
    }

    /// Moves a shape earlier (negative) or later in the list, which is the order the cycle offers them in.
    public func move(_ id: UUID, by offset: Int) async {
        guard let place = library.shapes.firstIndex(where: { $0.id == id }) else { return }
        let target = min(max(place + offset, 0), library.shapes.count - 1)
        guard target != place, library.move(id, to: target) else { return }
        shapes = library.shapes
        await changed()
    }

    /// Keeps a drawing. False when it could not be kept, with the reason in `message`.
    public func save() async -> Bool {
        guard var shape = editor?.shape else { return false }
        let name = shape.name.trimmingCharacters(in: .whitespacesAndNewlines)
        shape.name = name.isEmpty ? unusedNumbered() : name
        guard library.save(shape) else {
            message = .library(library.problem ?? .cannotSave)
            return false
        }
        show(ShapeEditor(shape: shape))
        shapes = library.shapes
        await changed()
        return true
    }

    public func delete() async {
        guard let shape = editor?.shape else { return }
        let place = library.shapes.firstIndex { $0.id == shape.id }
        guard library.delete(shape.id) else {
            message = .library(library.problem ?? .cannotSave)
            return
        }
        shapes = library.shapes
        editor = nil
        if let first = shapes.first {
            show(ShapeEditor(shape: first))
        } else {
            isChoosing = true
        }
        deleted = shape
        deletedPlace = place ?? shapes.count
        await changed()
    }

    public func undoDelete() async {
        guard let shape = deleted else { return }
        guard library.insert(shape, at: deletedPlace) else {
            message = .library(library.problem ?? .cannotSave)
            return
        }
        show(ShapeEditor(shape: shape))
        shapes = library.shapes
        await changed()
    }

    /// Waits until everyone has been told of the last change.
    public func settled() async {
        await telling?.value
    }

    private var orientation: Orientation { screen.map { Orientation(area: $0.usable) } ?? .landscape }

    private func add(_ shape: UserShape) {
        show(ShapeEditor(shape: shape))
        keep()
    }

    private func show(_ next: ShapeEditor) {
        editor = next
        opened = next.shape
        isChoosing = false
        refusal = nil
        message = nil
        deleted = nil
    }

    private func update(_ change: (inout UserShape) -> Void) {
        guard var shape = editor?.shape else { return }
        change(&shape)
        guard shape != editor?.shape else { return }
        editor?.shape = shape
        deleted = nil
        keep()
    }

    /// Saves the open shape on the page, where there is no Save button.
    private func keep() {
        guard autosaves, var shape = editor?.shape else { return }
        // A name being retyped is empty for a moment; the old one stays on disk meanwhile.
        if shape.name.trimmingCharacters(in: .whitespaces).isEmpty {
            shape.name = library.shapes.first { $0.id == shape.id }?.name ?? unusedNumbered()
        }
        guard library.save(shape) else {
            message = .library(library.problem ?? .cannotSave)
            return
        }
        shapes = library.shapes
        message = nil
        // Several changes close together, such as letters of a name, are told once.
        let changed = self.changed
        let before = telling
        before?.cancel()
        telling = Task {
            await before?.value
            try? await Task.sleep(for: Self.quiet)
            if !Task.isCancelled { await changed() }
        }
    }

    private func copy(_ shape: UserShape, name: String) -> UserShape {
        UserShape(
            id: UUID(), name: name, partition: shape.partition, rules: shape.rules, inCycle: shape.inCycle,
            orientation: shape.orientation)
    }

    /// The name, numbered if another shape has it.
    private func unused(_ name: String) -> String {
        let used = Set(library.shapes.map(\.name))
        guard used.contains(name) else { return name }
        var number = 2
        while used.contains("\(name) \(number)") { number += 1 }
        return "\(name) \(number)"
    }

    private func unusedNumbered() -> String {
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
        let windows = candidates?.screen.id == screen?.id ? candidates?.ordered ?? [] : []
        var seen: Set<String> = []
        apps = windows.filter { seen.insert($0.bundleID).inserted }
            .map { SeatApp(bundleID: $0.bundleID, name: $0.appName) }
        capture(windows)
    }

    private func capture(_ windows: [ManagedWindow]) {
        captured = nil
        captureProblem = nil
        guard let area = screen?.usable, !windows.isEmpty else { return }
        let frames = windows.map { window in
            CGRect(
                x: (window.frame.minX - area.minX) / max(area.width, 1),
                y: (window.frame.minY - area.minY) / max(area.height, 1),
                width: window.frame.width / max(area.width, 1), height: window.frame.height / max(area.height, 1))
        }
        switch Capture.partition(frames) {
        case .failure(let failure):
            captureProblem = failure
        case .success(let partition):
            let rules = windows.enumerated().map { index, window in
                index == 0 ? SeatRule.inUse : .app(window.bundleID, orNext: true)
            }
            captured = UserShape(
                id: UUID(), name: "", partition: partition, rules: rules, inCycle: true, orientation: orientation)
        }
    }
}
