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
    private let opener: (OpenItem) -> String?
    /// Whether the apps in sight are known.
    private var looked = false
    /// The apps with a window open, front to back.
    private var open: [SeatApp] = []
    private var windows: [ManagedWindow] = []
    private var deletedPlace = 0
    private var toldOfProblem = false

    public init(
        library: LayoutLibrary, system: any WindowSystem,
        preference: @escaping @Sendable (String) -> AppPreference, name: @escaping (String) -> String?,
        opener: @escaping (OpenItem) -> String? = { _ in nil }, changed: @escaping () -> Void = {}
    ) {
        self.library = library
        self.system = system
        self.preference = preference
        self.name = name
        self.opener = opener
        self.changed = changed
        list()
    }

    /// Everything saved was replaced.
    public func restored() {
        screen = LayoutsScreen()
        list()
        changed()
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

    /// Keeps what came of opening a layout, and looks at the desk it left.
    public func noteOpened(_ id: UUID, _ report: LayoutReport) async {
        screen.opened[id] = report
        screen.undoable = report.map == nil ? nil : id
        _ = await look(screen: nil)
        names()
    }

    /// The last opening was undone, so what is said about it no longer holds.
    public func noteUndone() async {
        guard let id = screen.undoable else { return }
        screen.opened[id] = nil
        screen.undoable = nil
        _ = await look(screen: nil)
        names()
    }

    /// A new layout with a shape's boxes, asking for the apps the shape names.
    public func create(from shape: UserShape) async {
        let info = await look(screen: nil)?.0
        _ = add(
            Layout(
                id: UUID(), name: unused(shape.name), partition: shape.partition,
                seats: Layout.seats(of: shape.rules), screenName: info?.name ?? ""))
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

    /// Keeps an arrangement that is only being shown, such as what the next press would do. With the apps of its
    /// seats known, as for one shown some time ago, it does not matter that their windows or the screen have gone.
    @discardableResult
    public func keep(_ entry: MapEntry, screen wanted: ScreenID, name: String, apps known: [String?]? = nil) async
        -> Bool
    {
        guard system.isTrusted else { return false }
        let snapshot = await system.snapshot()
        let apps: [String?] =
            known ?? entry.windows.map { id in snapshot.windows.first { $0.window.id == id }?.window.bundleID }
        let drawn =
            Partition(seats: entry.seats) ?? (try? Capture.partition(entry.seats).get())
            ?? Self.centred(entry.seats)
        guard let (partition, middle) = drawn.map({ ($0, $0.seats.count == 3 && entry.seats.count == 1) }),
            case let info = snapshot.screens.first(where: { $0.id == wanted }),
            info != nil || known != nil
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
            Layout(id: UUID(), name: unused(name), partition: partition, seats: seats, screenName: info?.name ?? ""))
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
        screen.refusal = nil
        screen.open = id
        screen.message = nil
        screen.deleted = nil
        list()
    }

    public func rename(_ name: String) {
        update { $0.name = name }
    }

    public func setApp(_ bundleID: String?, seat: Int) {
        // Chosen again, it keeps what it was showing.
        if let layout = screen.editing, layout.seats.indices.contains(seat), layout.seats[seat] == bundleID { return }
        reshape { editor in
            editor.setRule(bundleID.map { .app($0, orNext: false) } ?? .empty, for: seat)
            return nil
        }
    }

    /// Asks the app of a box to show a folder, file or page there; nil asks for no more than the app.
    public func setShows(_ item: OpenItem?, seat: Int) {
        guard let layout = screen.editing, layout.seats.indices.contains(seat), let app = layout.seats[seat],
            layout.shows[seat] != item
        else { return }
        if let item, !ItemCheck.mayShow(item, in: app) {
            screen.message = .refusedItem
            return
        }
        reshape { editor in
            editor.setRule(item.map { .opening(app, $0) } ?? .app(app, orNext: false), for: seat)
            return nil
        }
        // What the person picked here is theirs to open.
        if let item, Layout.needsApproval(item) {
            update { layout in
                if layout.shows[seat] == item { layout.approved.insert(item) }
            }
        }
    }

    /// The screen the open layout comes up on. Empty is whichever the person is on.
    public func setScreen(_ name: String) {
        update { $0.screenName = name }
    }

    /// Changes the open layout's boxes, and saves it when they changed.
    public func reshape(_ change: (inout ShapeEditor) -> EditRefusal?) {
        guard var editor = screen.editor else { return }
        let before = editor.shape
        screen.refusal = change(&editor)
        screen.editor = editor
        guard editor.shape != before else { return }
        update { layout in
            layout.partition = editor.shape.partition
            layout.seats = Layout.seats(of: editor.shape.rules)
            layout.shows = Layout.shows(of: editor.shape.rules)
        }
        // Not saved: the boxes shown go back to the saved ones.
        follow()
    }

    /// Takes the boxes and apps of the screen as it is now, keeping everything else about the open layout.
    public func updateFromScreen() async {
        guard let id = screen.open else { return }
        guard let (info, windows) = await look(screen: nil), !windows.isEmpty else {
            screen.message = .noWindows
            return
        }
        guard screen.open == id else { return }
        switch LayoutCapture.layout(name: "", screen: info, windows: windows) {
        case .failure(let failure):
            screen.message = .cannotSave(failure)
        case .success(let now):
            screen.message = nil
            var rules = now.asShape.rules
            // What an app was showing stays with it.
            for (_, item) in (screen.editing?.shows ?? [:]).sorted(by: { $0.key < $1.key }) {
                guard let was = screen.editing?.shows.first(where: { $0.value == item })?.key,
                    let app = screen.editing?.seats[was],
                    let box = rules.indices.first(where: { rules[$0] == .app(app, orNext: false) })
                else { continue }
                rules[box] = .opening(app, item)
            }
            reshape { $0.replace(now.partition, rules: rules) }
            // Chosen to open wherever the person is, it stays so.
            update { if !$0.screenName.isEmpty { $0.screenName = now.screenName } }
        }
    }

    /// Copies a layout of the list, and opens the copy.
    public func duplicate(_ id: UUID, name: String) {
        guard var copy = library.layouts.first(where: { $0.id == id }) else { return }
        copy.id = UUID()
        copy.name = unused(name)
        _ = add(copy)
    }

    /// Puts a layout where another one is in the list.
    public func move(_ id: UUID, onto target: UUID) {
        guard id != target, let place = library.layouts.firstIndex(where: { $0.id == target }) else { return }
        put(id, at: place)
    }

    /// Moves a layout earlier (negative) or later in the list.
    public func move(_ id: UUID, by offset: Int) {
        guard let from = library.layouts.firstIndex(where: { $0.id == id }) else { return }
        let target = min(max(from + offset, 0), library.layouts.count - 1)
        if target != from { put(id, at: target) }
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

    /// Puts another item where one is. Leaving it as it was changes nothing, so it allows nothing.
    public func replaceItem(at index: Int, with item: OpenItem) {
        guard let items = screen.editing?.items, items.indices.contains(index), items[index] != item else { return }
        guard ItemCheck.mayOpen(item) else {
            screen.message = .refusedItem
            return
        }
        update { layout in
            let old = layout.items[index]
            if Layout.needsApproval(item) { layout.approved.insert(item) }
            if layout.items.contains(item) {
                layout.items.remove(at: index)
            } else {
                layout.items[index] = item
            }
            // A box may still show the old one.
            if !layout.everything.contains(old) { layout.approved.remove(old) }
        }
    }

    /// Moves an item to another one's place.
    public func moveItem(from: Int, to: Int) {
        update { layout in
            guard layout.items.indices.contains(from), layout.items.indices.contains(to) else { return }
            layout.items.insert(layout.items.remove(at: from), at: to)
        }
    }

    /// Adds what was dragged onto the open layout.
    public func drop(_ urls: [URL]) {
        let items = urls.map { OpenItem.dropped($0) }
        for case let item? in items { add(item) }
        if items.contains(nil) { screen.message = .refusedItem }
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
        if let id = screen.open { delete(id) }
    }

    /// Deletes a layout of the list; it can be brought back.
    public func delete(_ id: UUID) {
        guard let place = library.layouts.firstIndex(where: { $0.id == id }) else { return }
        let saved = library.layouts[place]
        guard library.delete(id) else { return fail() }
        screen.layouts = library.layouts
        // Its neighbour takes its place on the page.
        if screen.open == id {
            screen.open = screen.layouts.indices.contains(place) ? screen.layouts[place].id : screen.layouts.last?.id
        }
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

    /// Writes these layouts, or all of them, to a file.
    public func export(_ ids: [UUID]? = nil, to place: URL) {
        screen.message = library.export(ids, to: place) ? nil : .cannotExport
    }

    private func put(_ id: UUID, at index: Int) {
        guard library.move(id, to: index) else { return fail() }
        list()
        changed()
    }

    /// Keeps the boxes shown to those of the open layout, with their history for as long as they agree.
    private func follow() {
        guard let layout = screen.editing else {
            screen.editor = nil
            return
        }
        if let editor = screen.editor, editor.shape.id == layout.id, editor.shape.partition == layout.partition,
            Layout.seats(of: editor.shape.rules) == layout.seats, Layout.shows(of: editor.shape.rules) == layout.shows
        {
            return
        }
        screen.editor = ShapeEditor(shape: layout.asShape)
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
        // What happened last time was to another setup.
        if layout.partition != before.partition || layout.seats != before.seats
            || layout.everything != before.everything
        {
            screen.opened[layout.id] = nil
        }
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
        screen.present = Set(open.map(\.bundleID))
        follow()
        screen.forecast =
            looked
            ? screen.editing.map { LayoutForecast($0, open: open.map(\.bundleID), windows: windows, opener: opener) }
            : nil
    }

    /// The screen being worked on and the windows in sight on it, front to back.
    private func look(screen wanted: ScreenID?) async -> (ScreenInfo, [ManagedWindow])? {
        looked = system.isTrusted
        guard looked else { return nil }
        let snapshot = await system.snapshot()
        let usable = LayoutRunner.usable(snapshot)
        self.windows = usable.map(\.window)
        screen.screens = snapshot.screens.map(\.name)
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
