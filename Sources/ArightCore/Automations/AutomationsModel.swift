import Foundation
import Observation

/// The state behind the Automations page. Every change is saved as it is made.
@MainActor
@Observable
public final class AutomationsModel {
    public private(set) var screen = AutomationsScreen()

    private let library: AutomationLibrary
    private let layouts: any LayoutProviding
    private let shapes: any ShapeProviding
    private let system: any WindowSystem
    private let sound: any SoundSwitching
    private let runner: AutomationRunner
    private let history: RunHistory
    private let sharing: AutomationSharing?
    /// Told when one was added from a file, which may have brought layouts and shapes.
    private let imported: () -> Void
    private let running: (String) -> Bool
    private let name: (String) -> String?
    private let changed: () -> Void
    /// Told of what was undone because an automation was deleted or given another trigger.
    private let ended: (RunReport) -> Void
    private var ending: Task<Void, Never>?
    /// The apps with a window open.
    private var open: [SeatApp] = []
    private var deletedPlace = 0
    private var toldOfProblem = false

    public init(
        library: AutomationLibrary, layouts: any LayoutProviding, shapes: any ShapeProviding,
        system: any WindowSystem, sound: any SoundSwitching, runner: AutomationRunner,
        name: @escaping (String) -> String?, changed: @escaping () -> Void = {},
        ended: @escaping (RunReport) -> Void = { _ in }, history: RunHistory = RunHistory(file: nil),
        sharing: AutomationSharing? = nil, imported: @escaping () -> Void = {},
        running: @escaping (String) -> Bool = { _ in false }
    ) {
        self.sharing = sharing
        self.imported = imported
        self.running = running
        self.history = history
        self.ended = ended
        self.library = library
        self.layouts = layouts
        self.shapes = shapes
        self.system = system
        self.sound = sound
        self.runner = runner
        self.name = name
        self.changed = changed
        // A file that could not be read says nothing about which automations are gone.
        if library.problem == nil { history.keepOnly(Set(library.automations.map(\.id))) }
        list()
    }

    /// Everything saved was replaced. What a replaced automation did is undone, as when it is deleted.
    public func restored() {
        let kept = library.automations
        for old in screen.automations {
            let new = kept.first { $0.id == old.id }
            if new?.trigger != old.trigger || new?.isOn != old.isOn { end(old.id) }
        }
        screen.automations = []
        screen.skipped = [:]
        screen.tried = nil
        screen.deleted = nil
        screen.message = nil
        screen.incoming = nil
        list()
        changed()
    }

    /// Saves one to a file the person chose.
    public func export(_ id: UUID, to place: URL) {
        screen.deleted = nil
        screen.message = sharing?.export(id, to: place) == true ? .saved : .cannotExport
    }

    /// Looks into a file, to show what it holds before anything is added.
    public func read(_ place: URL) {
        guard let sharing else { return }
        screen.deleted = nil
        switch sharing.read(place) {
        case .success(let shared):
            screen.incoming = shared
            screen.message = nil
        case .failure(let refusal):
            screen.incoming = nil
            screen.message = .refusedFile(refusal)
        }
    }

    public func cancelIncoming() {
        screen.incoming = nil
    }

    /// Adds the one on show, switched off. What it would run comes only when `allowing`.
    public func addIncoming(allowing: Bool = false) {
        guard let sharing, let shared = screen.incoming else { return }
        screen.incoming = nil
        guard let id = sharing.add(shared, allowing: allowing) else { return fail() }
        imported()
        screen.message = nil
        screen.selected = id
        list()
        changed()
    }

    public func select(_ id: UUID?) {
        screen.selected = id
        screen.message = nil
        screen.deleted = nil
    }

    /// The times of those switched on, for the clock to watch.
    public var times: [(UUID, DayTime)] {
        library.automations.compactMap { automation in
            guard automation.isOn, case .time(let time) = automation.trigger else { return nil }
            return (automation.id, time)
        }
    }

    /// Something happened on the Mac, which may change what is said to be waited for.
    public func notice(_ event: MacEvent) {
        if case .displays(let names) = event { screen.displays = names }
        look()
    }

    /// The page is shown, or looked at again.
    public func appear() async {
        let snapshot = await system.snapshot()
        if system.isTrusted {
            var seen: Set<String> = []
            open = snapshot.windows.filter { !$0.isOwn && $0.isStandard }.map(\.window)
                .filter { seen.insert($0.bundleID).inserted }
                .map { SeatApp(bundleID: $0.bundleID, name: $0.appName) }
        }
        screen.displays = snapshot.screens.map(\.name)
        if !toldOfProblem, let problem = library.problem {
            toldOfProblem = true
            screen.message = .library(problem)
        }
        list()
    }

    /// A new one, switched off until it has something to do.
    public func create(_ trigger: Trigger, name: String) {
        let automation = Automation(
            id: UUID(), name: unused(name), isOn: false, trigger: trigger, steps: [], putsBack: trigger.canEnd)
        guard library.save(automation) else { return fail() }
        screen.message = nil
        screen.deleted = nil
        screen.selected = automation.id
        list()
        changed()
    }

    public func change(_ automation: Automation) {
        guard let index = screen.automations.firstIndex(where: { $0.id == automation.id }) else { return }
        var shown = automation
        if shown.steps.isEmpty { shown.isOn = false }
        let before = screen.automations[index]
        guard shown != before else { return }
        var saved = shown
        // A name being retyped is empty for a moment; the old one stays on disk meanwhile.
        if saved.name.trimmingCharacters(in: .whitespaces).isEmpty {
            saved.name = library.automations.first { $0.id == saved.id }?.name ?? before.name
        }
        guard library.save(saved) else { return fail() }
        screen.automations[index] = shown
        look()
        // What failed last time says nothing about steps that have changed.
        if shown.steps != before.steps { screen.skipped[shown.id] = nil }
        screen.message = nil
        screen.deleted = nil
        if shown.trigger != before.trigger { end(shown.id) }
        changed()
    }

    public func add(_ step: AutomationStep, to id: UUID) {
        guard var automation = screen.automations.first(where: { $0.id == id }) else { return }
        guard accepts(step) else { return }
        automation.steps.append(step)
        change(automation)
    }

    /// Whether opening it would only show something, or run what the person typed here.
    private func accepts(_ step: AutomationStep) -> Bool {
        switch step {
        case .open(let item) where !ItemCheck.mayOpen(item):
            screen.message = .refusedItem
        case .link(let address)
        where [nil, "file"].contains(address.scheme?.lowercased()) || !ItemCheck.showsAsItIs(.web(address)):
            screen.message = .refusedLink
        default:
            return true
        }
        return false
    }

    /// Puts another step where one is.
    public func replaceStep(at index: Int, with step: AutomationStep, of id: UUID) {
        guard var automation = screen.automations.first(where: { $0.id == id }),
            automation.steps.indices.contains(index), accepts(step)
        else { return }
        automation.steps[index] = step
        change(automation)
    }

    /// Moves a step to another one's place. They are done in this order.
    public func moveStep(from: Int, to: Int, of id: UUID) {
        guard var automation = screen.automations.first(where: { $0.id == id }),
            automation.steps.indices.contains(from), automation.steps.indices.contains(to)
        else { return }
        automation.steps.insert(automation.steps.remove(at: from), at: to)
        change(automation)
    }

    /// A copy after the original, switched off so that the two do not both run, and shown.
    public func duplicate(_ id: UUID, name: String) {
        guard let place = library.automations.firstIndex(where: { $0.id == id }) else { return }
        var copy = library.automations[place]
        copy.id = UUID()
        copy.name = unused(name)
        copy.isOn = false
        guard library.insert(copy, at: place + 1) else { return fail() }
        screen.message = nil
        screen.deleted = nil
        screen.selected = copy.id
        list()
        changed()
    }

    /// Puts an automation where another one is in the list. They run in that order.
    public func move(_ id: UUID, onto target: UUID) {
        guard id != target, let place = library.automations.firstIndex(where: { $0.id == target }) else { return }
        put(id, at: place)
    }

    /// Moves an automation earlier (negative) or later in the list.
    public func move(_ id: UUID, by offset: Int) {
        guard let from = library.automations.firstIndex(where: { $0.id == id }) else { return }
        let target = min(max(from + offset, 0), library.automations.count - 1)
        if target != from { put(id, at: target) }
    }

    private func put(_ id: UUID, at index: Int) {
        // The one on show stays on show, wherever it goes.
        screen.selected = screen.editing?.id
        guard library.move(id, to: index) else { return fail() }
        list()
        changed()
    }

    public func delete(_ id: UUID) {
        guard let place = library.automations.firstIndex(where: { $0.id == id }) else { return }
        let gone = library.automations[place]
        guard library.delete(id) else { return fail() }
        deletedPlace = place
        screen.message = nil
        screen.deleted = gone
        // Its neighbour takes its place on the page.
        if screen.selected == id || (screen.selected == nil && place == 0) {
            let left = library.automations
            screen.selected = left.indices.contains(place) ? left[place].id : left.last?.id
        }
        list()
        end(id)
        if screen.tried == id { screen.tried = nil }
        let runner = self.runner
        let before = ending
        ending = Task {
            await before?.value
            await runner.dropTry(id)
        }
        changed()
    }

    public func undoDelete() {
        guard let gone = screen.deleted else { return }
        guard library.insert(gone, at: deletedPlace) else { return fail() }
        screen.deleted = nil
        screen.selected = gone.id
        list()
        changed()
    }

    public func dismiss() {
        screen.message = nil
        screen.deleted = nil
    }

    public func tryIt(_ id: UUID) async -> RunReport? {
        screen.tried = nil
        return await runner.tryNow(id)
    }

    /// Undoes what the last try did.
    public func putBackTry(_ id: UUID) async {
        screen.tried = nil
        if let report = await runner.putBackTry(id) {
            // Without the permission it waits to be asked again.
            if report.outcome == .needsPermission { screen.tried = id }
            ended(report)
        }
    }

    /// The person put everything back, a try with it.
    public func noteUndone() {
        screen.tried = nil
        let runner = self.runner
        let before = ending
        ending = Task {
            await before?.value
            await runner.dropTry()
        }
    }

    /// Keeps what a run could not do, to say it beside the step.
    public func note(_ report: RunReport, at date: Date = Date()) {
        // What did not start says nothing new about its steps or its last try.
        if report.heldBack != nil { return record(.heldBack, of: report.automation, at: date) }
        if report.undoable { screen.tried = report.automation }
        screen.skipped[report.automation] = report.skipped.isEmpty ? nil : report.skipped
        record(Self.result(report), of: report.automation, at: date)
    }

    private func record(_ result: RunResult, of id: UUID, at date: Date) {
        history.add(RunRecord(date: date, result: result), for: id)
        screen.history[id] = history.records(for: id)
    }

    private static func result(_ report: RunReport) -> RunResult {
        if report.outcome == .needsPermission { return .needsPermission }
        if report.ending { return .putBack }
        if report.stopped { return .stopped }
        return report.skipped.isEmpty ? .ran : .skipped(report.skipped.count)
    }

    /// Waits until everything being undone is done.
    public func settled() async {
        await ending?.value
    }

    private func end(_ id: UUID) {
        let before = ending
        let runner = self.runner
        ending = Task { [ended] in
            await before?.value
            if let report = await runner.forget(id) { ended(report) }
        }
    }

    private func fail() {
        screen.message = .library(library.problem ?? .cannotSave)
    }

    private func list() {
        let typing = screen.automations.filter { $0.name.trimmingCharacters(in: .whitespaces).isEmpty }
        screen.automations = library.automations.map { saved in
            var shown = saved
            if let draft = typing.first(where: { $0.id == saved.id }) { shown.name = draft.name }
            return shown
        }
        screen.history = Dictionary(
            uniqueKeysWithValues: screen.automations.map { ($0.id, history.records(for: $0.id)) }
        ).filter { !$0.value.isEmpty }
        screen.layouts = layouts.layouts
        screen.shapes = shapes.shapes
        screen.outputs = sound.outputs()
        var seen = Set(open.map(\.bundleID))
        let others = screen.automations.flatMap(Self.apps)
        screen.apps =
            open
            + others.filter { seen.insert($0).inserted }.map { SeatApp(bundleID: $0, name: name($0) ?? $0) }
        look()
    }

    /// Which of the apps that conditions ask about are open.
    private func look() {
        let asked = screen.automations.flatMap(\.conditions).compactMap { condition in
            if case .app(let app, _) = condition { app } else { nil }
        }
        screen.running = Set(asked.filter(running))
    }

    /// The apps an automation names.
    private static func apps(_ automation: Automation) -> [String] {
        var apps: [String] = []
        switch automation.trigger {
        case .appOpens(let app), .appQuits(let app): apps.append(app)
        case .display, .time, .wake, .displayGone, .shortcut, .link: break
        }
        for case .app(let app, _) in automation.conditions { apps.append(app) }
        for step in automation.steps {
            switch step {
            case .hideOthers(let kept): apps += kept
            case .open(.app(let app)): apps.append(app)
            default: break
            }
        }
        return apps.filter { !$0.isEmpty }
    }

    private func unused(_ name: String) -> String {
        let used = Set(library.automations.map(\.name))
        guard used.contains(name) else { return name }
        var number = 2
        while used.contains("\(name) \(number)") { number += 1 }
        return "\(name) \(number)"
    }
}
