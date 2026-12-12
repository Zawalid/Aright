import Foundation

public struct SoundOutput: Equatable, Sendable {
    /// Stays the same each time the device is connected.
    public let uid: String
    public let name: String

    public init(uid: String, name: String) {
        self.uid = uid
        self.name = name
    }
}

public protocol SoundSwitching: Sendable {
    func outputs() -> [SoundOutput]
    func current() -> String?
    func choose(_ uid: String) -> Bool
}

public struct NoSound: SoundSwitching {
    public init() {}
    public func outputs() -> [SoundOutput] { [] }
    public func current() -> String? { nil }
    public func choose(_ uid: String) -> Bool { false }
}

/// What came of starting or ending an automation.
public struct RunReport: Equatable, Sendable {
    public let automation: UUID
    /// The steps that could not be done.
    public let skipped: [AutomationStep]
    /// The person, or the end of its trigger, stopped it part way.
    public let stopped: Bool
    /// What the last step that moved windows did.
    public let outcome: Outcome?
    /// Whether this is the undoing after a trigger was over.
    public let ending: Bool
    /// Whether this was a try whose doing can be put back.
    public let undoable: Bool
    /// The condition that kept it from starting.
    public let heldBack: AutomationCondition?

    public init(
        automation: UUID, skipped: [AutomationStep], stopped: Bool, outcome: Outcome?, ending: Bool = false,
        undoable: Bool = false, heldBack: AutomationCondition? = nil
    ) {
        self.heldBack = heldBack
        self.undoable = undoable
        self.ending = ending
        self.automation = automation
        self.skipped = skipped
        self.stopped = stopped
        self.outcome = outcome
    }
}

/// Runs automations one after another, and undoes them when their trigger is over.
public actor AutomationRunner {
    /// What an automation that will put things back has done to the sound.
    private struct Sounded {
        let before: String
        var chosen: String
    }

    private struct Tried {
        let automation: UUID
        let record: UUID
        let sound: Sounded?
    }

    /// How often a wait looks whether it is still wanted.
    private static let look = Duration.milliseconds(250)

    private let engine: Engine
    private let library: AutomationLibrary
    private let layouts: any LayoutProviding
    private let shapes: any ShapeProviding
    private let system: any WindowSystem
    private let launcher: any Launching
    private let sound: any SoundSwitching
    private let pause: @Sendable (Duration) async -> Void
    private let now: @Sendable () -> Date
    private let calendar: Calendar
    /// The last try, while what it did can still be put back.
    private var tried: Tried?
    private var tail: Task<Void, Never>?
    /// Waiting their turn or running; none of these starts a second time.
    private var coming: Set<UUID> = []
    /// Those whose trigger ended before they finished.
    private var cancelled: Set<UUID> = []
    /// Those that ran and have an ending still to come.
    private var active: [UUID: Bool] = [:]
    private var sounded: [UUID: Sounded] = [:]

    public init(
        engine: Engine, library: AutomationLibrary, layouts: any LayoutProviding, shapes: any ShapeProviding,
        system: any WindowSystem, launcher: any Launching, sound: any SoundSwitching,
        pause: @escaping @Sendable (Duration) async -> Void = { try? await Task.sleep(for: $0) },
        now: @escaping @Sendable () -> Date = { Date() }, calendar: Calendar = .autoupdatingCurrent
    ) {
        self.now = now
        self.calendar = calendar
        self.pause = pause
        self.engine = engine
        self.library = library
        self.layouts = layouts
        self.shapes = shapes
        self.system = system
        self.launcher = launcher
        self.sound = sound
    }

    /// Endings first, then starts, each in list order.
    public func handle(_ firing: Firing) async -> [RunReport] {
        // Said at once, so that a run still going stops without waiting for its turn to be over.
        for id in firing.ends where coming.contains(id) {
            cancelled.insert(id)
            await engine.stop(id)
        }
        let starts = firing.starts.filter { !coming.contains($0) }
        let ends = firing.ends.filter { coming.contains($0) || active[$0] != nil }
        // With nothing to do there is no turn to wait for.
        guard !starts.isEmpty || !ends.isEmpty else { return [] }
        coming.formUnion(starts)
        return await inTurn { await self.work(ends: ends, starts: starts) }
    }

    /// True once an ending has been heard for a run that has not finished.
    func isStopping(_ id: UUID) -> Bool { cancelled.contains(id) }

    /// Ends one whose trigger will not be heard of any more, because it was deleted or given another.
    public func forget(_ id: UUID) async -> RunReport? {
        await handle(Firing(starts: [], ends: [id])).first
    }

    /// Runs one now, whether or not it is switched on.
    public func tryNow(_ id: UUID) async -> RunReport? {
        guard !coming.contains(id), library.automations.contains(where: { $0.id == id }) else { return nil }
        coming.insert(id)
        return await inTurn { await self.work(ends: [], starts: [id], trying: true) }.first
    }

    /// Undoes what the last try of this one did. Nil when there is nothing to undo.
    public func putBackTry(_ id: UUID) async -> RunReport? {
        await inTurn { await self.undoTry(id) }.first
    }

    /// Forgets the last try of this one, or of any, leaving things as they are.
    public func dropTry(_ id: UUID? = nil) async {
        guard let last = tried, id == nil || last.automation == id else { return }
        tried = nil
        await engine.discard(last.record)
    }

    private func undoTry(_ id: UUID) async -> [RunReport] {
        guard let last = tried, last.automation == id else { return [] }
        guard system.isTrusted else {
            return [RunReport(automation: id, skipped: [], stopped: false, outcome: .needsPermission, ending: true)]
        }
        tried = nil
        let soundBack = restore(last.sound)
        let outcome = await engine.end(last.record)
        guard outcome == .restored || soundBack else { return [] }
        return [RunReport(automation: id, skipped: [], stopped: false, outcome: .restored, ending: true)]
    }

    /// Goes back to the output there was, unless the person has chosen another since.
    private func restore(_ heard: Sounded?) -> Bool {
        guard let heard, sound.current() == heard.chosen else { return false }
        return sound.choose(heard.before)
    }

    private func inTurn(_ work: @escaping @Sendable () async -> [RunReport]) async -> [RunReport] {
        let previous = tail
        let task = Task {
            await previous?.value
            return await work()
        }
        tail = Task { _ = await task.value }
        return await task.value
    }

    private func work(ends: [UUID], starts: [UUID], trying: Bool = false) async -> [RunReport] {
        var reports: [RunReport] = []
        for id in ends {
            if let report = await end(id) { reports.append(report) }
        }
        // Once the person has taken over, those still waiting are not run either.
        var overtaken = false
        for id in starts {
            defer {
                coming.remove(id)
                cancelled.remove(id)
            }
            guard let automation = library.automations.first(where: { $0.id == id }) else { continue }
            if overtaken {
                reports.append(RunReport(automation: id, skipped: [], stopped: true, outcome: nil))
                continue
            }
            let (report, byPerson) = await run(automation, trying: trying)
            overtaken = byPerson
            reports.append(report)
        }
        return reports
    }

    /// A try has no trigger that could be over, so nothing of it is undone later unless the person asks.
    private func run(_ automation: Automation, trying: Bool) async -> (RunReport, byPerson: Bool) {
        let id = automation.id
        var skipped: [AutomationStep] = []
        var outcome: Outcome?
        // Apps this run is about, which its own hiding spares.
        var used: Set<String> = []
        if case .appOpens(let app) = automation.trigger { used.insert(app) }
        let ends = automation.trigger.canEnd && !trying
        // A try keeps its moves apart from those of a real run still waiting for its ending.
        let record = trying ? UUID() : id
        guard system.isTrusted else {
            return (RunReport(automation: id, skipped: [], stopped: true, outcome: .needsPermission), false)
        }
        if trying { await dropTry() }
        await engine.waitForPerson()
        // Asking for a try is asking for it now, whatever it waits for otherwise.
        if !trying, let unmet = await unmet(automation) {
            return (RunReport(automation: id, skipped: [], stopped: false, outcome: nil, heldBack: unmet), false)
        }
        await engine.resume(record)
        let requests = await engine.requests
        // What a screen starts goes to that screen.
        let screen = await connected(automation.trigger)
        if ends { active[id] = automation.putsBack }
        // What a try did to the sound.
        var heard: Sounded?
        // Set when it stops part way: true when the person took over.
        var halted: Bool?
        for step in automation.steps {
            if cancelled.contains(id) {
                halted = false
                break
            }
            if await engine.requests != requests {
                halted = true
                break
            }
            switch step {
            case .layout(let wanted):
                guard let layout = layouts.layouts.first(where: { $0.id == wanted }) else {
                    skipped.append(step)
                    continue
                }
                outcome = await engine.apply(layout, on: screen, record: record)
                used.formUnion(LayoutRunner.seatApps(layout))
                for item in layout.items where LayoutRunner.mayRun(item, in: layout) {
                    if let opener = await launcher.opener(of: item) { used.insert(opener) }
                }
            case .shape(let wanted):
                guard shapes.shapes.contains(where: { $0.id == wanted }) else {
                    skipped.append(step)
                    continue
                }
                let result = await engine.arrange(screen: screen, shape: wanted, record: record)
                if case .arranged(let map) = result { used.formUnion(map.apps) }
                switch result {
                case .doesNotFit, .nothingToArrange: skipped.append(step)
                default: break
                }
                outcome = result
            case .open(let item):
                if ItemCheck.mayOpen(item), await launcher.open(item) {
                    if let opener = await launcher.opener(of: item) { used.insert(opener) }
                } else {
                    skipped.append(step)
                }
            case .hideOthers(let kept):
                await engine.hide(except: used.union(kept), record: record)
            case .link(let address):
                // Any address the person typed, such as one that runs a shortcut, but never a file.
                let scheme = address.scheme?.lowercased()
                if let scheme, scheme != "file", ItemCheck.showsAsItIs(.web(address)),
                    await launcher.open(.web(address))
                {
                    continue
                }
                skipped.append(step)
            case .sound(let uid, _):
                let before = sound.current()
                if !choose(uid, for: automation, ends: ends) {
                    skipped.append(step)
                } else if trying, let before = heard?.before ?? before {
                    heard = Sounded(before: before, chosen: uid)
                }
            case .wait(let seconds):
                await wait(.seconds(seconds), in: id, since: requests)
            }
            if outcome == .superseded {
                halted = !cancelled.contains(id)
                break
            }
        }
        var overtaken = halted ?? false
        if halted == nil { overtaken = await engine.requests != requests }
        var undoable = false
        if trying {
            let moved = await engine.holds(record)
            undoable = moved || heard.map { $0.before != $0.chosen } ?? false
            if undoable { tried = Tried(automation: id, record: record, sound: heard) }
        }
        if !ends, !undoable { await engine.discard(record) }
        let report = RunReport(
            automation: id, skipped: skipped, stopped: halted != nil || cancelled.contains(id), outcome: outcome,
            undoable: undoable)
        return (report, overtaken)
    }

    /// The first of its conditions that is not so.
    private func unmet(_ automation: Automation) async -> AutomationCondition? {
        guard !automation.conditions.isEmpty else { return nil }
        let screens = Set(await system.snapshot().screens.map(\.name))
        var running: Set<String> = []
        for condition in automation.conditions {
            if case .app(let app, _) = condition, await launcher.isRunning(app) { running.insert(app) }
        }
        let time = now()
        return automation.conditions.first {
            !$0.holds(now: time, calendar: calendar, screens: screens, running: running)
        }
    }

    /// Waits, giving up as soon as the person takes over or the trigger is over.
    private func wait(_ time: Duration, in id: UUID, since requests: Int) async {
        var left = time
        while left > .zero, !cancelled.contains(id) {
            if await engine.requests != requests { return }
            await pause(Self.look)
            left -= Self.look
        }
    }

    private func connected(_ trigger: Trigger) async -> ScreenID? {
        guard case .display(let name) = trigger else { return nil }
        return await system.snapshot().screens.first { $0.name == name }?.id
    }

    private func choose(_ uid: String, for automation: Automation, ends: Bool) -> Bool {
        guard sound.outputs().contains(where: { $0.uid == uid }) else { return false }
        let before = sound.current()
        guard sound.choose(uid) else { return false }
        guard ends, automation.putsBack else { return true }
        if sounded[automation.id] != nil {
            sounded[automation.id]?.chosen = uid
        } else if let before {
            sounded[automation.id] = Sounded(before: before, chosen: uid)
        }
        return true
    }

    /// Nil when there was nothing to undo.
    private func end(_ id: UUID) async -> RunReport? {
        guard let putBackThen = active[id] else { return nil }
        // Left to be ended later: nothing can be undone now.
        guard system.isTrusted else {
            return RunReport(automation: id, skipped: [], stopped: false, outcome: .needsPermission, ending: true)
        }
        active[id] = nil
        let heard = sounded.removeValue(forKey: id)
        // The switch may have changed since it ran; what it says now is what the person wants. One deleted since has
        // only what it said then.
        guard library.automations.first(where: { $0.id == id })?.putsBack ?? putBackThen else {
            await engine.discard(id)
            return nil
        }
        let soundBack = restore(heard)
        let outcome = await engine.end(id)
        guard outcome == .restored || soundBack else { return nil }
        return RunReport(automation: id, skipped: [], stopped: false, outcome: .restored, ending: true)
    }
}
