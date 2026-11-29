import CoreGraphics
import Foundation
import Observation

/// What the Layouts page has to tell the person.
public enum LayoutsMessage: Equatable, Sendable {
    case cannotSave(Capture.Failure)
    case noWindows
    case library(LibraryProblem)
    case cannotImport(ImportRefusal)
    /// Opening it would run something.
    case refusedItem
    case cannotExport
}

/// The state behind the Layouts page. Every change is saved as it is made.
@MainActor
@Observable
public final class LayoutsModel {
    public private(set) var screen = LayoutsScreen()

    private let library: LayoutLibrary
    private let system: any WindowSystem
    private let preference: @Sendable (String) -> AppPreference
    private let name: (String) -> String?
    private let changed: () -> Void
    /// The apps with a window open, front to back.
    private var open: [SeatApp] = []
    private var deletedPlace = 0
    private var toldOfProblem = false

    public init(
        library: LayoutLibrary, system: any WindowSystem,
        preference: @escaping @Sendable (String) -> AppPreference, name: @escaping (String) -> String?,
        changed: @escaping () -> Void = {}
    ) {
        self.library = library
        self.system = system
        self.preference = preference
        self.name = name
        self.changed = changed
        list()
    }

    /// The page is shown, or looked at again.
    public func appear() async {
        if let (info, windows) = await look(screen: nil) {
            screen.current = try? LayoutCapture.layout(name: "", screen: info, windows: windows).get()
        } else {
            screen.current = nil
        }
        if !toldOfProblem, let problem = library.problem {
            toldOfProblem = true
            screen.message = .library(problem)
        }
        list()
    }

    /// Puts away whatever is being said.
    public func dismiss() {
        screen.message = nil
        screen.deleted = nil
    }

    /// Keeps the windows of a screen, as they are, as a new layout.
    @discardableResult
    public func saveScreen(name: String, screen wanted: ScreenID? = nil) async -> Bool {
        guard let (info, windows) = await look(screen: wanted), !windows.isEmpty else {
            screen.message = .noWindows
            return false
        }
        switch LayoutCapture.layout(name: unused(name), screen: info, windows: windows) {
        case .failure(let failure):
            screen.message = .cannotSave(failure)
            return false
        case .success(let layout):
            return add(layout)
        }
    }

    /// Keeps an arrangement that is only being shown, such as what the next press would do.
    @discardableResult
    public func keep(_ entry: MapEntry, screen wanted: ScreenID, name: String) async -> Bool {
        guard system.isTrusted else { return false }
        let snapshot = await system.snapshot()
        let apps = entry.windows.map { id in snapshot.windows.first { $0.window.id == id }?.window.bundleID }
        let drawn =
            Partition(seats: entry.seats) ?? (try? Capture.partition(entry.seats).get())
            ?? Self.centred(entry.seats)
        guard let (partition, middle) = drawn.map({ ($0, $0.seats.count == 3 && entry.seats.count == 1) }),
            let info = snapshot.screens.first(where: { $0.id == wanted })
        else {
            screen.message = .cannotSave(.notStraightCuts)
            return false
        }
        // A centred window's seat is the middle one of three.
        let seats = partition.seats.indices.map { index in
            let window = middle ? index - 1 : index
            return apps.indices.contains(window) ? apps[window] : nil
        }
        return add(
            Layout(id: UUID(), name: unused(name), partition: partition, seats: seats, screenName: info.name))
    }

    /// One window held in the middle of the screen, as a column with an empty seat on each side. The narrow margin
    /// above and below is too small to be a seat, so the column is the full height.
    private static func centred(_ seats: [CGRect]) -> Partition? {
        guard seats.count == 1, let only = seats.first else { return nil }
        let side = (1 - only.width) / 2
        return Partition(seats: [
            CGRect(x: 0, y: 0, width: side, height: 1), CGRect(x: side, y: 0, width: only.width, height: 1),
            CGRect(x: side + only.width, y: 0, width: side, height: 1),
        ])
    }

    public func edit(_ id: UUID?) {
        screen.open = id
        screen.message = nil
        screen.deleted = nil
        list()
    }

    public func rename(_ name: String) {
        update { $0.name = name }
    }

    public func setApp(_ bundleID: String?, seat: Int) {
        update { layout in
            guard layout.seats.indices.contains(seat) else { return }
            layout.seats[seat] = bundleID
        }
    }

    public func add(_ item: OpenItem) {
        guard ItemCheck.mayOpen(item) else {
            screen.message = .refusedItem
            return
        }
        update { layout in
            // What the person typed or picked here is theirs to open.
            if Layout.needsApproval(item) { layout.approved.insert(item) }
            if !layout.items.contains(item) { layout.items.append(item) }
        }
    }

    public func remove(at index: Int) {
        update { layout in
            guard layout.items.indices.contains(index) else { return }
            layout.items.remove(at: index)
        }
    }

    /// Agrees to something that came from a file.
    public func allow(_ item: OpenItem) {
        update { layout in
            if layout.items.contains(item) { layout.approved.insert(item) }
        }
    }

    public func setHidesOthers(_ hides: Bool) {
        update { $0.hidesOthers = hides }
    }

    public func keep(app: String, visible: Bool) {
        update { layout in
            layout.kept.removeAll { $0 == app }
            if visible { layout.kept.append(app) }
        }
    }

    public func delete() {
        guard let layout = screen.editing, let place = library.layouts.firstIndex(where: { $0.id == layout.id })
        else { return }
        let saved = library.layouts[place]
        guard library.delete(layout.id) else { return fail() }
        screen.layouts = library.layouts
        // Its neighbour takes its place on the page.
        screen.open = screen.layouts.indices.contains(place) ? screen.layouts[place].id : screen.layouts.last?.id
        names()
        screen.message = nil
        screen.deleted = saved
        deletedPlace = place
        changed()
    }

    public func undoDelete() {
        guard let layout = screen.deleted else { return }
        guard library.insert(layout, at: deletedPlace) else { return fail() }
        screen.deleted = nil
        screen.open = layout.id
        list()
        changed()
    }

    /// Reads a file to be imported. Nothing is added until `accept`.
    public func read(_ place: URL) {
        screen.deleted = nil
        switch library.reading(place) {
        case .success(let plan):
            screen.importing = plan
            screen.message = nil
        case .failure(let refusal):
            screen.importing = nil
            screen.message = .cannotImport(refusal)
        }
    }

    public func cancelImport() {
        screen.importing = nil
    }

    public func accept(allowing: Bool) {
        guard let plan = screen.importing else { return }
        screen.importing = nil
        guard library.accept(plan, allowing: allowing) else { return fail() }
        list()
        changed()
    }

    public func export(to place: URL) {
        screen.message = library.export(to: place) ? nil : .cannotExport
    }

    private func add(_ layout: Layout) -> Bool {
        guard library.save(layout) else {
            fail()
            return false
        }
        screen.open = layout.id
        screen.message = nil
        screen.deleted = nil
        list()
        changed()
        return true
    }

    /// Changes the open layout and saves it.
    private func update(_ change: (inout Layout) -> Void) {
        guard var layout = screen.editing,
            let index = screen.layouts.firstIndex(where: { $0.id == layout.id })
        else { return }
        let before = layout
        change(&layout)
        guard layout != before else { return }
        var saved = layout
        // A name being retyped is empty for a moment; the old one stays on disk meanwhile.
        if saved.name.trimmingCharacters(in: .whitespaces).isEmpty {
            saved.name = library.layouts.first { $0.id == saved.id }?.name ?? before.name
        }
        guard library.save(saved) else { return fail() }
        screen.layouts[index] = layout
        screen.message = nil
        screen.deleted = nil
        names()
        changed()
    }

    private func fail() {
        screen.message = .library(library.problem ?? .cannotSave)
    }

    /// Reads the saved layouts again.
    private func list() {
        let typing = screen.editing.flatMap { $0.name.trimmingCharacters(in: .whitespaces).isEmpty ? $0 : nil }
        screen.layouts = library.layouts
        if let typing, let index = screen.layouts.firstIndex(where: { $0.id == typing.id }) {
            screen.layouts[index].name = typing.name
        }
        // While there is a layout, one is open.
        if screen.editing == nil { screen.open = screen.layouts.first?.id }
        names()
    }

    /// The apps that can be chosen, with those the layouts already name.
    private func names() {
        var seen = Set(open.map(\.bundleID))
        let others = screen.layouts.flatMap { layout in
            layout.seats.compactMap { $0 } + layout.kept
                + layout.items.compactMap { if case .app(let app) = $0 { app } else { nil } }
        }
        screen.apps =
            open
            + others.filter { seen.insert($0).inserted }.map { SeatApp(bundleID: $0, name: name($0) ?? $0) }
    }

    /// The screen being worked on and the windows in sight on it, front to back.
    private func look(screen wanted: ScreenID?) async -> (ScreenInfo, [ManagedWindow])? {
        guard system.isTrusted else { return nil }
        let snapshot = await system.snapshot()
        let usable = LayoutRunner.usable(snapshot)
        var seen: Set<String> = []
        open = usable.map(\.window).filter { seen.insert($0.bundleID).inserted }
            .map { SeatApp(bundleID: $0.bundleID, name: $0.appName) }
        let preference = self.preference
        let leading = CandidateSelector.select(snapshot, preference: preference, screenOverride: wanted)
        let id = wanted ?? leading?.screen.id ?? snapshot.pointerScreen
        guard let info = snapshot.screens.first(where: { $0.id == id }) ?? snapshot.screens.first else { return nil }
        let windows = usable.filter { $0.screen == info.id && preference($0.window.bundleID) != .ignore }
        return (info, LayoutCapture.inSight(windows.map(\.window)))
    }

    private func unused(_ name: String) -> String {
        let used = Set(library.layouts.map(\.name))
        guard used.contains(name) else { return name }
        var number = 2
        while used.contains("\(name) \(number)") { number += 1 }
        return "\(name) \(number)"
    }
}
