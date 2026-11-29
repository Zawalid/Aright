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

    public init(
        automation: UUID, skipped: [AutomationStep], stopped: Bool, outcome: Outcome?, ending: Bool = false
    ) {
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

    private let engine: Engine
    private let library: AutomationLibrary
    private let layouts: any LayoutProviding
    private let shapes: any ShapeProviding
    private let system: any WindowSystem
    private let launcher: any Launching
    private let sound: any SoundSwitching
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
        system: any WindowSystem, launcher: any Launching, sound: any SoundSwitching
    ) {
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

    /// A try has no trigger that could be over, so it leaves nothing to undo later; put back still undoes it.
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
        let report = { (stopped: Bool) in
            RunReport(automation: id, skipped: skipped, stopped: stopped, outcome: outcome)
        }
        guard system.isTrusted else {
            outcome = .needsPermission
            return (report(true), false)
        }
        await engine.waitForPerson()
        await engine.resume(record)
        let requests = await engine.requests
        // What a screen starts goes to that screen.
        let screen = await connected(automation.trigger)
        if ends { active[id] = automation.putsBack }
        for step in automation.steps {
            if cancelled.contains(id) { return (report(true), false) }
            if await engine.requests != requests { return (report(true), true) }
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
                if result == .doesNotFit || result == .nothingToArrange { skipped.append(step) }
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
                if !choose(uid, for: automation, ends: ends) { skipped.append(step) }
            }
            if outcome == .superseded {
                return (report(true), !cancelled.contains(id))
            }
        }
        let overtaken = await engine.requests != requests
        if !ends { await engine.discard(record) }
        return (report(cancelled.contains(id)), overtaken)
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
        var soundBack = false
        if let heard, sound.current() == heard.chosen { soundBack = sound.choose(heard.before) }
        let outcome = await engine.end(id)
        guard outcome == .restored || soundBack else { return nil }
        return RunReport(automation: id, skipped: [], stopped: false, outcome: .restored, ending: true)
    }
}
