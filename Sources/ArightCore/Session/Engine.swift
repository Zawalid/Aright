import CoreGraphics
import Foundation

/// Arrange and put back, from a snapshot of the desktop to moved windows.
public actor Engine {
    /// How far past its seat a window must stay before it counts as refusing.
    private static let refusal: CGFloat = 6
    /// Time an app gets to finish applying a size before it is believed.
    private static let settling = Duration.milliseconds(80)
    /// A "smallest size" this close to the whole screen is more likely a window that did not listen.
    private static let believable: CGFloat = 0.85

    private let system: any WindowSystem
    private let store: any ChoiceStore
    private let shapes: any ShapeProviding
    /// Where each press is described. Never receives window titles.
    private let log: @Sendable (String) -> Void
    private var cycle: CycleState?
    private var history = History()
    /// What each running automation moved and hid, kept apart so that its ending undoes only that.
    private var records: [UUID: History] = [:]
    /// The record of what the person's last opening of a layout moved and hid, so that it alone can be undone.
    private static let ownOpening = UUID()
    /// The record the move in progress belongs to.
    private var recording: UUID?
    /// What each layout still being opened has opened, and the request that is opening it.
    private var opening: [UUID: (ticket: Int, done: [OpeningStep])] = [:]
    /// Records whose automation is to move nothing more.
    private var stopped: Set<UUID> = []
    /// The person's requests still being carried out, and the automations waiting for them.
    private var busy = 0
    private var waiters: [CheckedContinuation<Void, Never>] = []
    private var pending: PendingEdit?
    private var tail: Task<Void, Never>?
    /// The parts of the last press that moved windows.
    public private(set) var lastTiming: [PressTiming] = []
    private var aiming: Aiming?
    private let launcher: any Launching
    private let pause: @Sendable (Duration) async -> Void
    /// Counts the person's requests, so that a layout still waiting knows it has been overtaken.
    private var request = 0

    /// How long a layout waits for windows, how often it looks, and how long what it opened gets to show.
    private static let patience = Duration.seconds(10)
    private static let look = Duration.milliseconds(250)
    private static let moment = Duration.seconds(1)
    /// An app already running either shows a window quickly or has it somewhere else.
    private static let shortPatience = Duration.seconds(3)

    /// An aim in progress: what the desktop was, what is picked, and whether anything was changed.
    private struct Aiming {
        let snapshot: SystemSnapshot
        var decision: Decision
        var changed = false
    }

    /// What was aimed at, to be found again when it is applied.
    private struct Target {
        let screen: ScreenID
        let leader: WindowID
        let step: CycleStep
    }

    public init(
        system: any WindowSystem, store: any ChoiceStore, shapes: any ShapeProviding = NoShapes(),
        launcher: any Launching = NoLauncher(),
        log: @escaping @Sendable (String) -> Void = { _ in },
        pause: @escaping @Sendable (Duration) async -> Void = { try? await Task.sleep(for: $0) }
    ) {
        self.launcher = launcher
        self.pause = pause
        self.shapes = shapes
        self.system = system
        self.store = store
        self.log = log
    }

    public func arrange(screen: ScreenID? = nil) async -> Outcome {
        begin()
        defer { finish() }
        return await inTurn { await self.performArrange(screen: screen) }
    }

    /// Arranges with one of the person's shapes, starting a new cycle at it. Nothing moves when it cannot be shown.
    public func arrange(screen: ScreenID? = nil, shape: UUID) async -> Outcome {
        begin()
        defer { finish() }
        return await inTurn { await self.performArrange(screen: screen, forcing: shape) }
    }

    /// The same for an automation, which waits for the person and is stopped by them.
    public func arrange(screen: ScreenID?, shape: UUID, record: UUID) async -> Outcome {
        await waitForPerson()
        let ticket = request
        return await inTurn {
            await self.performArrange(screen: screen, forcing: shape, record: record, ticket: ticket)
        }
    }

    /// Hides every other app for an automation.
    public func hide(except kept: Set<String>, record: UUID) async {
        await waitForPerson()
        let ticket = request
        await inTurn { await self.performHide(except: kept, record: record, ticket: ticket) }
    }

    /// Undoes what a record still holds: windows nobody has moved since, and apps no other record keeps hidden.
    public func end(_ record: UUID) async -> Outcome {
        await waitForPerson()
        return await inTurn { await self.performEnd(record) }
    }

    /// How many things the person has asked for, to tell whether they took over.
    public var requests: Int { request }

    /// Stops what a record's automation is doing before it moves anything more, until `resume`.
    public func stop(_ record: UUID) {
        stopped.insert(record)
    }

    public func resume(_ record: UUID) {
        stopped.remove(record)
    }

    /// Whether ending the record would put anything back.
    public func holds(_ record: UUID) -> Bool {
        records[record].map { !$0.isEmpty } ?? false
    }

    /// Forgets a record that will never be ended.
    public func discard(_ record: UUID) async {
        await inTurn { await self.forget(record) }
    }

    /// Returns once nothing the person asked for is still going on.
    public func waitForPerson() async {
        while busy > 0 || aiming != nil {
            await withCheckedContinuation { waiters.append($0) }
        }
    }

    /// Starts aiming at what a press would do now. Nothing moves until it is applied.
    public func beginAim() async -> Result<AimView, AimRefusal> {
        begin()
        defer { finish() }
        return await inTurn { await self.performBeginAim() }
    }

    /// The next or an earlier shape, through every group. Nil when not aiming.
    public func stepAim(_ by: Int) async -> AimView? {
        await inTurn { await self.performStep(by) }
    }

    /// Gives the window with that number the big seat.
    public func leadAim(_ number: Int) async -> AimView? {
        await inTurn { await self.performLead(number) }
    }

    /// Moves the windows as aimed. Nil when not aiming.
    public func applyAim() async -> Outcome? {
        begin()
        defer { finish() }
        return await inTurn { await self.performApplyAim() }
    }

    public func cancelAim() async {
        await inTurn { await self.endAim() }
        wake()
    }

    /// Undoes what the person's last opening of a layout moved and hid. What was moved by hand since stays, and apps
    /// it started stay open.
    public func undoOpen() async -> Outcome {
        begin()
        defer { finish() }
        return await inTurn { await self.performUndoOpen() }
    }

    public func putBack() async -> Outcome {
        begin()
        defer { finish() }
        return await inTurn { await self.performPutBack() }
    }

    /// Opens what a layout needs, waits for its windows, and places them. A newer request of the person's stops it
    /// before it moves anything. The waiting is not queued, so that the newer request does not wait behind it. With a
    /// record it is an automation's: it waits for the person and does not stop what they asked for.
    public func apply(_ layout: Layout, on screen: ScreenID? = nil, record: UUID? = nil) async -> Outcome {
        if record == nil { begin() } else { await waitForPerson() }
        defer { if record == nil { finish() } }
        let ticket = request
        guard system.isTrusted else { return .needsPermission }
        var windows = LayoutRunner.usable(await system.snapshot()).map(\.window)
        var present = Set(windows.map(\.bundleID))
        var missing: [OpenItem] = []
        // The apps waited for, each with how long.
        var awaited: [String: Duration] = [:]
        var running: [String] = []
        var openedThings = false
        // Pressed again before it was done: what was just opened is not opened a second time.
        var done = opening[layout.id]?.done ?? []
        let mine = (opening[layout.id]?.ticket ?? 0) &+ 1
        opening[layout.id] = (mine, done)
        defer { if opening[layout.id]?.ticket == mine { opening[layout.id] = nil } }
        // How many windows are waited for, of an app asked for more than whatever it shows.
        var wanted: [String: Int] = [:]
        // Apps that start because a box asks them for something.
        var started: Set<String> = []
        for box in LayoutRunner.boxesToOpen(layout, windows: windows) where !layout.waiting.contains(box.item) {
            guard !isOver(ticket, record) else { return .superseded }
            let step = OpeningStep(item: box.item, app: box.app)
            if done.contains(step) {
                openedThings = true
                started.insert(box.app)
                continue
            }
            let wasRunning = await launcher.isRunning(box.app)
            guard LayoutRunner.mayRun(box, in: layout), await launcher.open(box.item, with: box.app) else {
                missing.append(box.item)
                continue
            }
            openedThings = true
            started.insert(box.app)
            done.append(step)
            opening[layout.id]?.done = done
            wanted[box.app] = layout.seats.filter { $0 == box.app }.count
            awaited[box.app] = wasRunning ? Self.shortPatience : Self.patience
            if wasRunning { running.append(box.app) }
        }
        for item in LayoutRunner.toOpen(layout, present: present) {
            guard !isOver(ticket, record) else { return .superseded }
            if case .app(let app) = item, started.contains(app) { continue }
            let step = OpeningStep(item: item, app: nil)
            if done.contains(step) {
                openedThings = true
                continue
            }
            // Said apart from what failed: the person only has to allow it.
            if layout.waiting.contains(item) { continue }
            var wasRunning = false
            if case .app(let app) = item { wasRunning = await launcher.isRunning(app) }
            guard LayoutRunner.mayRun(item, in: layout), await launcher.open(item) else {
                missing.append(item)
                continue
            }
            if case .app(let app) = item {
                guard layout.seats.contains(app) else { continue }
                awaited[app] = wasRunning ? Self.shortPatience : Self.patience
                if wasRunning { running.append(app) }
            } else {
                openedThings = true
                done.append(step)
                opening[layout.id]?.done = done
            }
        }

        var waited = Duration.zero
        while !isOver(ticket, record),
            awaited.contains(where: { app, patience in
                let count = windows.filter { $0.bundleID == app }.count
                // Another window of an app that has one may never come, as when a page opens in a tab.
                return count < wanted[app, default: 1] && waited < (count == 0 ? patience : Self.shortPatience)
            }) || (openedThings && waited < Self.moment)
        {
            await pause(Self.look)
            waited += Self.look
            windows = LayoutRunner.usable(await system.snapshot()).map(\.window)
            present = Set(windows.map(\.bundleID))
        }
        let absent = LayoutRunner.seatApps(layout).filter { awaited[$0] != nil && !present.contains($0) }
        let elsewhere = absent.filter { running.contains($0) }
        missing += absent.filter { !running.contains($0) }.map { .app($0) }
        let named = missing
        return await inTurn {
            await self.performLayout(
                layout, ticket: ticket, missing: named, elsewhere: elsewhere, on: screen, record: record)
        }
    }

    /// What `arrange` would do now. Changes nothing.
    public func preview(screen: ScreenID? = nil) async -> Preview? {
        guard system.isTrusted else { return nil }
        let snapshot = await system.snapshot()
        return decide(snapshot, screen: screen).map {
            Preview(candidates: $0.candidates, arrangement: $0.arrangement, map: map($0, showing: $0.arrangement))
        }
    }

    /// Makes the next press a first press, so a changed setting shows from the start.
    public func restartCycle() async {
        await inTurn { await self.clearCycle() }
        wake()
    }

    public var canPutBack: Bool { !history.isEmpty }

    public func setPending(_ edit: PendingEdit?) async {
        await inTurn { await self.keep(edit) }
        wake()
    }

    private func forget(_ record: UUID) {
        records[record] = nil
        stopped.remove(record)
    }

    /// Whether a request has been overtaken: by the person, or its automation told to stop.
    private func isOver(_ ticket: Int, _ record: UUID?) -> Bool {
        ticket != request || record.map { stopped.contains($0) } ?? false
    }

    private func begin() {
        request += 1
        busy += 1
    }

    private func finish() {
        busy -= 1
        wake()
    }

    /// Lets waiting automations look again.
    private func wake() {
        let waiting = waiters
        waiters = []
        for waiter in waiting { waiter.resume() }
    }

    private func endAim() {
        aiming = nil
    }

    private func clearCycle() {
        aiming = nil
        cycle = nil
        pending = nil
    }

    private func keep(_ edit: PendingEdit?) {
        pending = edit
    }

    /// An actor lets other calls in at every `await`, so presses are chained to run strictly one after another.
    private func inTurn<Value: Sendable>(_ work: @escaping @Sendable () async -> Value) async -> Value {
        let previous = tail
        let task = Task {
            await previous?.value
            return await work()
        }
        tail = Task { _ = await task.value }
        return await task.value
    }

    // MARK: Deciding

    private struct Decision {
        var candidates: Candidates
        var cycle: CycleState
        var arrangement: Arrangement
        /// The pending edit this decision uses, if any.
        var edit: PendingEdit?
        /// Whether this continues the last press, and if not, why.
        var reason: String
        /// The steps that fit and whose arrangement differs from every earlier one.
        var distinct: [Int]
        /// The person's shapes as they were when this was decided.
        var own: [UserShape]
    }

    private func decide(
        _ snapshot: SystemSnapshot, screen: ScreenID?, forcing: UUID? = nil, leader chosen: WindowID? = nil
    ) -> Decision? {
        let store = self.store
        guard
            var candidates = CandidateSelector.select(
                snapshot, preference: { store.preference(for: $0) }, home: { store.homeScreen(for: $0) },
                screenOverride: screen)
        else { return nil }
        // A window picked while aiming leads in place of the one in use.
        if let chosen, let index = candidates.ordered.firstIndex(where: { $0.id == chosen }) {
            var ordered = candidates.ordered
            ordered.insert(ordered.remove(at: index), at: 0)
            candidates = Candidates(screen: candidates.screen, ordered: ordered)
        }
        guard let leader = candidates.ordered.first?.id else { return nil }
        let ids = candidates.ordered.map(\.id)
        let area = candidates.screen.usable
        let orientation = Orientation(area: area)
        let preferred = { (count: Int) in
            forcing.map { ShapeRef.user($0) } ?? store.preferredShape(count: count, orientation: orientation)
        }

        let own = shapes.shapes
        let custom = own.filter {
            ($0.inCycle || $0.id == forcing)
                && $0.isOffered(windows: ids.count, orientation: orientation, screen: candidates.screen.name)
        }.map(\.id)

        if let edit = pending, edit.screen == candidates.screen.id, edit.candidates == Set(ids), edit.focused == leader,
            var arrangement = Fitting.refit(
                edit.arrangement, area: area, gap: store.gap, minimums: minimums(candidates),
                protecting: protected(edit.arrangement))
        {
            let seated = arrangement.placements.map(\.window)
            arrangement.waiting = ids.filter { !seated.contains($0) }
            let mine = arrangement.shape.userID
            var state = CycleState.start(
                ordered: mine == nil ? seated + arrangement.waiting : ids, screen: candidates.screen.id,
                orientation: orientation,
                perScreen: mine == nil ? max(store.windowsPerScreen, seated.count) : store.windowsPerScreen,
                custom: custom,
                preferred: { mine == nil && $0 == seated.count ? arrangement.shape : preferred($0) })
            if mine != nil {
                state.index = state.steps.firstIndex { $0.shape == arrangement.shape } ?? 0
            }
            return Decision(
                candidates: candidates, cycle: state, arrangement: arrangement, edit: edit, reason: "canvas edit",
                distinct: distinctSteps(state, candidates, own), own: own)
        }

        let frames = Dictionary(uniqueKeysWithValues: candidates.ordered.map { ($0.id, $0.frame) })
        let change =
            cycle.map { $0.change(screen: candidates.screen.id, focused: leader, frames: frames) } ?? "first press"
        var state: CycleState
        if let cycle, change == nil {
            state = cycle
        } else {
            state = CycleState.start(
                ordered: ids, screen: candidates.screen.id, orientation: orientation,
                perScreen: store.windowsPerScreen, custom: custom, preferred: preferred)
        }
        // Shapes that come out the same, because windows would not fit them, are shown once.
        let distinct = distinctSteps(state, candidates, own)
        let next = change == nil ? distinct.first { $0 > state.index } : nil
        guard let index = next ?? distinct.first,
            let arrangement = plan(state.steps[index], candidates, state, own)
        else { return nil }
        state.index = index
        return Decision(
            candidates: candidates, cycle: state, arrangement: arrangement, edit: nil,
            reason: change.map { "fresh: \($0)" } ?? "again", distinct: distinct, own: own)
    }

    /// A person's shape protects no seat; a built in one keeps its big seat at half the screen or more.
    private func protected(_ arrangement: Arrangement) -> Int? {
        arrangement.shape.userID == nil ? 0 : nil
    }

    /// The shapes available to the group of windows the decision seats, with `arrangement` as the current one.
    private func map(_ decision: Decision, showing arrangement: Arrangement) -> ShapeMap {
        let state = decision.cycle
        let area = decision.candidates.screen.usable
        // A person's shape is shown beside the first group.
        let group = state.steps[state.index].groupIndex ?? 0
        let shown = decision.distinct.filter {
            state.steps[$0].groupIndex == group || state.steps[$0].groupIndex == nil || $0 == state.index
        }
        let current = shown.firstIndex(of: state.index) ?? 0
        let firstCount = state.steps.first { $0.groupIndex == 0 }?.group.count ?? 1
        let entry = { (index: Int, arrangement: Arrangement) in
            let step = state.steps[index]
            let made = decision.own.firstIndex { .user($0.id) == step.shape }
            return MapEntry(
                arrangement, area: area, step: step,
                count: step.groupIndex == nil ? firstCount : step.group.count,
                name: made.map { decision.own[$0].name }, made: made)
        }
        let entries = shown.compactMap { index -> MapEntry? in
            if index == state.index { return entry(index, arrangement) }
            return plan(state.steps[index], decision.candidates, state, decision.own).map { entry(index, $0) }
        }
        let groups = Set(state.steps.compactMap(\.groupIndex)).count
        let shownShapes = Set(entries.compactMap(\.made))
        let unavailable = decision.own.enumerated().compactMap { place, shape -> MapUnavailable? in
            guard shape.isValid, !shownShapes.contains(place) else { return nil }
            return MapUnavailable(
                id: shape.id, name: shape.name, made: place, seats: shape.partition.seats,
                reason: reason(shape, decision))
        }
        let windows = arrangement.placements.map(\.window)
        let apps = windows.compactMap { id in decision.candidates.ordered.first { $0.id == id }?.bundleID }
        return ShapeMap(
            entries: entries, current: current, group: group + 1, groups: max(groups, 1), windows: windows, apps: apps,
            screen: decision.candidates.screen.id, unavailable: unavailable)
    }

    /// The steps that fit and whose arrangement differs from every earlier one.
    private func distinctSteps(_ state: CycleState, _ candidates: Candidates, _ own: [UserShape]) -> [Int] {
        var shown: [[WindowID: CGRect]] = []
        var result: [Int] = []
        for (index, step) in state.steps.enumerated() {
            guard let planned = plan(step, candidates, state, own) else { continue }
            let arrangement = frames(planned)
            if !shown.contains(arrangement) {
                shown.append(arrangement)
                result.append(index)
            }
        }
        return result
    }

    /// Nil when a person's shape is gone or these windows cannot fit it.
    private func plan(
        _ step: CycleStep, _ candidates: Candidates, _ state: CycleState, _ own: [UserShape]
    ) -> Arrangement? {
        let windows = Dictionary(uniqueKeysWithValues: candidates.ordered.map { ($0.id, $0) })
        let group = step.group.compactMap { windows[$0] }
        let store = self.store
        switch step.shape {
        case .user(let id):
            guard let placed = placed(id, group: group, candidates, own) else { return nil }
            return Fitting.refit(
                placed, area: candidates.screen.usable, gap: store.gap, minimums: minimums(candidates), protecting: nil)
        case .builtIn(let shape):
            // The rest in the order frozen at the first press.
            var seen = Set(step.group)
            let waiting = state.steps.filter { $0.groupIndex != nil }.flatMap(\.group).filter {
                seen.insert($0).inserted
            }
            let orientation = Orientation(area: candidates.screen.usable)
            let preferences = Dictionary(
                uniqueKeysWithValues: group.map { ($0.id, store.preference(for: $0.bundleID)) })
            return Fitting.plan(
                PlanRequest(
                    seated: group, preferences: preferences, area: candidates.screen.usable, shape: shape,
                    gap: store.gap, mainShare: store.mainShare(count: group.count),
                    sizes: store.shapeSizes(for: shape)),
                candidatesBeyondSeats: waiting, minimums: minimums(candidates),
                preferredShape: { store.preferredShape(count: $0, orientation: orientation)?.builtInID },
                mainShare: { store.mainShare(count: $0) }, sizes: { store.shapeSizes(for: $0) })
        }
    }

    /// A person's shape with its windows in their boxes, before any box is made bigger for a window that insists.
    private func placed(
        _ id: UUID, group: [ManagedWindow], _ candidates: Candidates, _ own: [UserShape]
    ) -> Arrangement? {
        guard let shape = own.first(where: { $0.id == id }) else { return nil }
        let store = self.store
        let filled = Filling.fill(
            shape, windows: group, preference: { store.preference(for: $0) }, kind: { store.kind(for: $0) })
        let tree = shape.partition.tree()
        let frames = tree.frames(in: candidates.screen.usable, gap: store.gap)
        let placements = filled.seats.compactMap { seat in
            frames[seat.seat].map { Placement(window: seat.window, seat: seat.seat, frame: $0) }
        }
        guard !placements.isEmpty else { return nil }
        return Arrangement(shape: .user(id), tree: tree, placements: placements, waiting: filled.waiting)
    }

    /// Why the next press cannot use one of the person's shapes. The first thing that is so, from what the person can
    /// change least to most.
    private func reason(_ shape: UserShape, _ decision: Decision) -> ShapeReason {
        let candidates = decision.candidates
        let screen = candidates.screen
        let orientation = Orientation(area: screen.usable)
        if shape.orientation != orientation { return .otherOrientation(shape.orientation) }
        if let name = shape.screenName, name != screen.name { return .onlyOnScreen(name) }
        let needed = shape.rules.filter(\.needsAWindow).count
        let open = candidates.ordered.count
        if open < needed { return .needsWindows(needed: needed, open: open) }
        let step = CycleStep(group: candidates.ordered.map(\.id), shape: .user(shape.id), groupIndex: nil)
        if plan(step, candidates, decision.cycle, decision.own) != nil {
            return shape.inCycle ? .sameAsAnother : .leftOut
        }
        // The window that asks for the most beyond its box is the one to name.
        let minimums = minimums(candidates)
        let group = candidates.ordered
        var worst: (window: ManagedWindow, needs: CGSize, has: CGSize, excess: CGFloat)?
        for placement in placed(shape.id, group: group, candidates, decision.own)?.placements ?? [] {
            guard let needs = minimums[placement.window], let window = group.first(where: { $0.id == placement.window })
            else { continue }
            let excess = max(
                needs.width / max(placement.frame.width, 1), needs.height / max(placement.frame.height, 1))
            guard excess > 1.005, excess > (worst?.excess ?? 1) else { continue }
            worst = (window, needs, placement.frame.size, excess)
        }
        guard let worst else { return .notTogether }
        let has = CGSize(width: worst.has.width.rounded(), height: worst.has.height.rounded())
        return .windowTooBig(app: worst.window.appName, needs: worst.needs, has: has)
    }

    private func minimums(_ candidates: Candidates) -> [WindowID: CGSize] {
        var result: [WindowID: CGSize] = [:]
        for window in candidates.ordered { result[window.id] = store.minimumSize(for: window.bundleID) }
        return result
    }

    // MARK: Aiming

    private func performBeginAim() async -> Result<AimView, AimRefusal> {
        aiming = nil
        guard system.isTrusted else { return .failure(.needsPermission) }
        let snapshot = await system.snapshot()
        // As a press would, so that what is shown is what will happen.
        relaxMinimums(snapshot)
        guard let decision = decide(snapshot, screen: nil) else { return .failure(.nothingToArrange) }
        aiming = Aiming(snapshot: snapshot, decision: decision)
        return .success(view(decision))
    }

    private func performStep(_ by: Int) -> AimView? {
        guard var aim = aiming else { return nil }
        let distinct = aim.decision.distinct
        if let place = distinct.firstIndex(of: aim.decision.cycle.index), !distinct.isEmpty {
            let next = ((place + by) % distinct.count + distinct.count) % distinct.count
            aim.decision = show(distinct[next], in: aim.decision)
            aim.changed = true
            aiming = aim
        }
        return view(aim.decision)
    }

    private func performLead(_ number: Int) -> AimView? {
        guard var aim = aiming else { return nil }
        let placements = aim.decision.arrangement.placements
        guard placements.indices.contains(number - 1) else { return view(aim.decision) }
        let window = placements[number - 1].window
        let step = aim.decision.cycle.steps[aim.decision.cycle.index]
        guard
            var decision = decide(
                aim.snapshot, screen: aim.decision.candidates.screen.id, leader: window)
        else { return view(aim.decision) }
        // The same shape as before, with the new window leading it.
        if let same = decision.distinct.first(where: { decision.cycle.steps[$0].shape == step.shape }) {
            decision = show(same, in: decision)
        }
        aim.decision = decision
        aim.changed = true
        aiming = aim
        return view(decision)
    }

    private func performApplyAim() async -> Outcome? {
        guard let aim = aiming else { return nil }
        aiming = nil
        // Nothing changed: letting go does what a tap would have done.
        guard aim.changed, let leader = aim.decision.candidates.ordered.first?.id else {
            return await performArrange(screen: nil)
        }
        let step = aim.decision.cycle.steps[aim.decision.cycle.index]
        return await performArrange(
            screen: nil, aimed: Target(screen: aim.decision.candidates.screen.id, leader: leader, step: step))
    }

    /// The decision with another of its steps picked.
    private func show(_ index: Int, in decision: Decision) -> Decision {
        var next = decision
        next.cycle.index = index
        if let arrangement = plan(next.cycle.steps[index], next.candidates, next.cycle, next.own) {
            next.arrangement = arrangement
            next.edit = nil
            next.reason = "aimed"
        }
        return next
    }

    private func view(_ decision: Decision) -> AimView {
        let windows = Dictionary(uniqueKeysWithValues: decision.candidates.ordered.map { ($0.id, $0) })
        let ghosts = decision.arrangement.placements.enumerated().compactMap { index, placement in
            windows[placement.window].map {
                AimGhost(window: $0, frame: placement.frame, number: index + 1, isLead: index == 0)
            }
        }
        return AimView(
            screen: decision.candidates.screen, ghosts: ghosts, map: map(decision, showing: decision.arrangement))
    }

    // MARK: Layouts

    private func performLayout(
        _ layout: Layout, ticket: Int, missing: [OpenItem], elsewhere: [String], on wanted: ScreenID?, record: UUID?
    ) async -> Outcome {
        guard !isOver(ticket, record) else { return .superseded }
        if record == nil { records[Self.ownOpening] = History() }
        recording = record ?? Self.ownOpening
        defer { recording = nil }
        clearCycle()
        let snapshot = await system.snapshot()
        relaxMinimums(snapshot)
        let sent = snapshot.screens.first { $0.id == wanted }
        guard let screen = sent ?? LayoutRunner.screen(for: layout, in: snapshot) else { return .nothingToArrange }
        let usable = LayoutRunner.usable(snapshot).map(\.window)
        let seating = LayoutRunner.seating(layout, windows: usable)
        let candidates = Candidates(screen: screen, ordered: seating.map(\.window))
        let tree = layout.partition.tree()
        let frames = tree.frames(in: screen.usable, gap: store.gap)
        let planned = Arrangement(
            shape: .user(layout.id), tree: tree,
            placements: seating.compactMap { seat, window in
                frames[seat].map { Placement(window: window.id, seat: seat, frame: $0) }
            }, waiting: [])

        var arrangement = fitting(planned, candidates)
        let before = Dictionary(uniqueKeysWithValues: candidates.ordered.map { ($0.id, $0.frame) })
        let order = snapshot.windows.map(\.window.id).filter { before[$0] != nil }
        var targets = self.frames(arrangement)
        var actual = await move(targets, from: before, order: order)
        if await learnRefusals(targets, &actual, before: before, candidates) {
            arrangement = fitting(planned, candidates)
            var second = self.frames(arrangement)
            // A window that no longer fits goes back to where it was found.
            for window in targets.keys where second[window] == nil { second[window] = before[window] }
            for window in second.keys where targets[window] == nil { actual[window] = before[window] }
            second = second.filter { actual[$0.key] != nil }
            let moved = await correct(second, from: actual, order: order)
            for window in second.keys { actual[window] = moved[window] }
            targets = second
        }

        let seated = arrangement.placements.map(\.window).filter { actual[$0] != nil }
        let placed = Set(arrangement.placements.map(\.window))
        let tooLarge = candidates.ordered.filter { !placed.contains($0.id) }.map(\.bundleID)
        var hidden: [String] = []
        // With nothing placed, hiding the rest would only leave an empty screen.
        if layout.hidesOthers, !seated.isEmpty {
            var kept = Set(LayoutRunner.seatApps(layout) + layout.kept)
            // What the layout opened is part of it.
            for item in layout.items where LayoutRunner.mayRun(item, in: layout) && !missing.contains(item) {
                if let opener = await launcher.opener(of: item) { kept.insert(opener) }
            }
            hidden = await launcher.hide(except: kept)
            note(hidden: hidden, kept: kept)
        }
        await system.raise(seated, focus: seated.first)

        var map: ShapeMap?
        if !seated.isEmpty {
            let entry = MapEntry(
                arrangement, area: screen.usable,
                step: CycleStep(group: seated, shape: .user(layout.id), groupIndex: nil), count: seated.count,
                name: layout.name, made: nil)
            map = ShapeMap(
                entries: [entry], current: 0, group: 1, groups: 1, windows: seated,
                apps: seated.compactMap { id in candidates.ordered.first { $0.id == id }?.bundleID },
                screen: screen.id)
        }
        // Neither the layout's name nor what it opens goes in the log.
        log(
            "layout: placed \(seated.count) of \(layout.seats.count) seats, not opened \(missing.count), "
                + "too large \(tooLarge.count), hidden \(hidden.count)")
        return .laidOut(
            LayoutReport(
                map: map, missing: missing, tooLarge: tooLarge, elsewhere: elsewhere, waiting: layout.waiting))
    }

    /// The arrangement resized for what windows insist on, leaving out those that cannot be given it.
    private func fitting(_ planned: Arrangement, _ candidates: Candidates) -> Arrangement {
        let smallest = minimums(candidates)
        let area = candidates.screen.usable
        var result = planned
        while true {
            if let fitted = Fitting.refit(result, area: area, gap: store.gap, minimums: smallest, protecting: nil) {
                return fitted
            }
            // The one asking for the most beyond its seat waits.
            let excess = { (placement: Placement) -> CGFloat in
                let need = smallest[placement.window] ?? .zero
                return max(need.width - placement.frame.width, 0) + max(need.height - placement.frame.height, 0)
            }
            guard
                let worst = result.placements.indices.max(by: {
                    excess(result.placements[$0]) < excess(result.placements[$1])
                })
            else { return result }
            result.placements.remove(at: worst)
        }
    }

    // MARK: Doing

    private func performArrange(
        screen: ScreenID?, forcing: UUID? = nil, aimed: Target? = nil, record: UUID? = nil, ticket: Int? = nil
    ) async -> Outcome {
        // An automation the person overtook while it waited its turn.
        if let ticket, isOver(ticket, record) { return .superseded }
        recording = record
        defer { recording = nil }
        aiming = nil
        guard system.isTrusted else { return .needsPermission }
        var watch = Stopwatch()
        let snapshot = await system.snapshot()
        relaxMinimums(snapshot)
        if forcing != nil { clearCycle() }
        // The screen aimed at may have gone since; then the press goes where the windows are.
        let held = aimed.flatMap { target in snapshot.screens.contains { $0.id == target.screen } ? target : nil }
        var decided = decide(snapshot, screen: held?.screen ?? screen, forcing: forcing, leader: aimed?.leader)
        if let aimed, let decision = decided {
            let same = { (index: Int) in
                let step = decision.cycle.steps[index]
                return step.shape == aimed.step.shape && step.groupIndex == aimed.step.groupIndex
            }
            if let index = decision.distinct.first(where: same) { decided = show(index, in: decision) }
        }
        if let forcing, decided.map({ $0.cycle.steps[$0.cycle.index].shape != .user(forcing) }) ?? true {
            let why = decided.flatMap { decision in
                decision.own.first { $0.id == forcing }.map { reason($0, decision) }
            }
            log("press: the shape asked for does not fit these windows")
            return .doesNotFit(why)
        }
        guard var decision = decided else {
            pending = nil
            log("press: nothing to arrange among \(snapshot.windows.count) windows")
            return .nothingToArrange
        }
        if let edit = decision.edit, edit.arrangement.shape.userID == nil {
            savePreferences(edit, decision.candidates)
        }
        pending = nil

        let candidates = decision.candidates
        let own = decision.own
        let before = Dictionary(uniqueKeysWithValues: candidates.ordered.map { ($0.id, $0.frame) })
        let order = snapshot.windows.map(\.window.id).filter { before[$0] != nil }

        var arrangement = decision.arrangement
        var targets = frames(arrangement)
        watch.note(.read)
        var actual = await move(targets, from: before, order: order)
        watch.note(.move)

        if await learnRefusals(targets, &actual, before: before, candidates) {
            watch.note(.check)
            let kept =
                decision.edit == nil
                ? nil
                : Fitting.refit(
                    arrangement, area: candidates.screen.usable, gap: store.gap, minimums: minimums(candidates),
                    protecting: protected(arrangement))
            var replanned = kept ?? plan(decision.cycle.steps[decision.cycle.index], candidates, decision.cycle, own)
            if replanned == nil {
                // A person's shape these windows turn out not to fit: move on to the next one that does.
                decision.distinct = distinctSteps(decision.cycle, candidates, own)
                if let next = decision.distinct.first(where: { $0 > decision.cycle.index }) ?? decision.distinct.first {
                    decision.cycle.index = next
                    replanned = plan(decision.cycle.steps[next], candidates, decision.cycle, own)
                }
            }
            guard let replanned else { return .nothingToArrange }
            var second = frames(replanned)
            // A window that lost its seat goes back to where this press found it.
            for window in targets.keys where second[window] == nil { second[window] = before[window] }
            // A shape moved on to may seat windows the first move left alone; they are still where they were.
            for window in second.keys where targets[window] == nil { actual[window] = before[window] }
            second = second.filter { actual[$0.key] != nil }
            let moved = await correct(second, from: actual, order: order)
            for window in second.keys { actual[window] = moved[window] }
            arrangement = replanned
            targets = second
            watch.note(.correct)
        }

        let seated = arrangement.placements.map(\.window).filter { actual[$0] != nil }
        // An uncounted window in use, such as a dialog, keeps the focus.
        let real = snapshot.windows.first { $0.window.id == snapshot.focused }
        let steals = screen != nil || real.map { $0.isOwn || before[$0.window.id] != nil } ?? true
        await system.raise(seated, focus: steals ? seated.first : nil)
        watch.note(.raise)
        lastTiming = watch.parts

        var state = decision.cycle
        state.applied = actual.filter { seated.contains($0.key) }
        cycle = state
        let result = map(decision, showing: arrangement)
        describe(decision, result, asked: targets, actual: actual, focused: snapshot.focused)
        return .arranged(result)
    }

    /// A window already smaller than what was learned shows the learned size was wrong.
    private func relaxMinimums(_ snapshot: SystemSnapshot) {
        for raw in snapshot.windows where !raw.isMinimized && !raw.isFullScreen && !raw.isOwn {
            store.relaxMinimum(to: raw.window.frame.size, for: raw.window.bundleID)
        }
    }

    private func describe(
        _ decision: Decision, _ map: ShapeMap, asked: [WindowID: CGRect], actual: [WindowID: CGRect],
        focused: WindowID?
    ) {
        let groups = map.groups > 1 ? ", windows \(map.group) of \(map.groups)" : ""
        // A person's shape is logged by its identifier; its name stays out of the log.
        let shape = map.entries.indices.contains(map.current) ? map.entries[map.current].shape.name : "none"
        var lines = [
            "press: \(decision.reason); step \(map.current + 1) of \(map.entries.count)\(groups), shape \(shape); "
                + "focused \(focused.map { String($0.raw) } ?? "none"), screen \(decision.candidates.screen.usable.short)"
        ]
        for window in decision.candidates.ordered {
            guard let target = asked[window.id] else {
                lines.append("  window \(window.id.raw) \(window.bundleID) waiting at \(window.frame.short)")
                continue
            }
            lines.append(
                "  window \(window.id.raw) \(window.bundleID) asked \(target.short) got \(actual[window.id]?.short ?? "nothing")"
            )
        }
        lines.append("  took " + lastTiming.map { "\($0.part.rawValue) \($0.milliseconds) ms" }.joined(separator: ", "))
        log(lines.joined(separator: "\n"))
    }

    /// Records the move for put back, applies it, and notes where windows really ended.
    private func move(
        _ targets: [WindowID: CGRect], from: [WindowID: CGRect], order: [WindowID], glides: Bool = true
    ) async -> [WindowID: CGRect] {
        let moves = targets.compactMap { window, to in from[window].map { Move(window: window, from: $0, to: to) } }
        history.record(moves, order: order)
        if let recording { records[recording, default: History()].record(moves, order: order) }
        // A correction follows a move just seen; a second glide would only make the press slower.
        let actual = await system.apply(targets, animated: glides && store.animates)
        // A window that did not answer keeps its earlier place on record; put back skips it if it is gone.
        settle(actual)
        return actual
    }

    /// Moves again around a window that refused. Without a glide an app may answer before it has finished, so one that
    /// does not answer with what was asked is read again after a moment.
    private func correct(
        _ targets: [WindowID: CGRect], from: [WindowID: CGRect], order: [WindowID]
    ) async -> [WindowID: CGRect] {
        var moved = await move(targets, from: from, order: order, glides: false)
        let unsure = moved.filter { window, got in targets[window].map { !got.isClose(to: $0) } ?? false }.map(\.key)
        guard !unsure.isEmpty else { return moved }
        try? await Task.sleep(for: Self.settling)
        let again = await system.frames(of: unsure)
        settle(again)
        moved.merge(again) { _, new in new }
        return moved
    }

    private func settle(_ actual: [WindowID: CGRect]) {
        history.settle(actual)
        if let recording { records[recording]?.settle(actual) }
    }

    /// Keeps what was hidden. An app an earlier record already holds hidden is this one's to keep hidden too.
    private func note(hidden: [String], kept: Set<String>) {
        history.record(hidden: hidden)
        guard let recording else { return }
        // Undoing the person's opening shows only what that opening hid.
        let held =
            recording == Self.ownOpening
            ? [] : records.filter { $0.key != recording }.flatMap(\.value.hiddenApps).filter { !kept.contains($0) }
        records[recording, default: History()].record(hidden: hidden + held)
    }

    private func performHide(except kept: Set<String>, record: UUID, ticket: Int) async {
        guard !isOver(ticket, record), system.isTrusted else { return }
        recording = record
        defer { recording = nil }
        note(hidden: await launcher.hide(except: kept), kept: kept)
    }

    private func performEnd(_ record: UUID) async -> Outcome {
        guard system.isTrusted else { return .needsPermission }
        guard var undone = records.removeValue(forKey: record) else { return .nothingToPutBack }
        let others = Set(records.values.flatMap(\.hiddenApps))
        let shown = undone.takeHidden().filter { !others.contains($0) }
        let snapshot = await show(shown, waitingFor: undone.windows)
        let there = snapshot.windows.filter { !$0.isMinimized && !$0.isHidden && !$0.isFullScreen }
        let current = Dictionary(uniqueKeysWithValues: there.map { ($0.window.id, $0.window.frame) })
        let restoration = undone.takeUntouched(current, screens: snapshot.screens)
        var returned: [WindowID: CGRect] = [:]
        if let restoration {
            returned = await system.apply(restoration.frames, animated: store.animates)
            // Nobody asked just now, so the keys stay with the window in use.
            await system.raise(restoration.order, focus: nil)
            clearCycle()
        }
        history.release(returned: returned, shown: shown)
        let what = record == Self.ownOpening ? "layout undone" : "automation ended"
        log("\(what): \(returned.count) windows returned, \(shown.count) apps shown")
        return returned.isEmpty && shown.isEmpty ? .nothingToPutBack : .restored
    }

    /// Shows hidden apps again and looks until the windows wanted are on the desktop, or for a moment.
    private func show(_ apps: [String], waitingFor wanted: Set<WindowID>) async -> SystemSnapshot {
        var snapshot = await system.snapshot()
        guard !apps.isEmpty else { return snapshot }
        await launcher.unhide(apps)
        // Hidden windows are not on the desktop until their app has shown them again.
        var waited = Duration.zero
        repeat {
            await pause(Self.look)
            waited += Self.look
            snapshot = await system.snapshot()
        } while waited < Self.moment
            && !wanted.isSubset(of: snapshot.windows.filter { !$0.isHidden }.map(\.window.id))
        return snapshot
    }

    private func frames(_ arrangement: Arrangement) -> [WindowID: CGRect] {
        Dictionary(uniqueKeysWithValues: arrangement.placements.map { ($0.window, $0.frame) })
    }

    /// Learns the smallest size of windows that would not shrink to their seat, after giving them a moment.
    private func learnRefusals(
        _ targets: [WindowID: CGRect], _ actual: inout [WindowID: CGRect], before: [WindowID: CGRect],
        _ candidates: Candidates
    ) async -> Bool {
        let large = { (got: CGRect, asked: CGRect) in
            got.width > asked.width + Self.refusal || got.height > asked.height + Self.refusal
        }
        let suspects = actual.filter { window, got in targets[window].map { large(got, $0) } ?? false }.map(\.key)
        guard !suspects.isEmpty else { return false }
        try? await Task.sleep(for: Self.settling)
        let settled = await system.frames(of: suspects)
        settle(settled)
        let area = candidates.screen.usable
        var learned = false
        for window in candidates.ordered {
            guard let asked = targets[window.id], let got = settled[window.id] else { continue }
            actual[window.id] = got
            // Not moved at all: the request was ignored, which says nothing about a smallest size.
            if let old = before[window.id], got.isClose(to: old), !asked.isClose(to: old) { continue }
            let wide = got.width > asked.width + Self.refusal && got.width <= area.width * Self.believable
            let high = got.height > asked.height + Self.refusal && got.height <= area.height * Self.believable
            guard wide || high else { continue }
            store.learnMinimum(
                CGSize(width: wide ? got.width : 0, height: high ? got.height : 0), for: window.bundleID)
            learned = true
        }
        return learned
    }

    /// An app dragged into the one smallest seat beside the big one becomes Small, into the one largest Tall.
    private func savePreferences(_ edit: PendingEdit, _ candidates: Candidates) {
        let others = edit.arrangement.placements.filter { $0.seat != 0 }
        guard others.count > 1 else { return }
        let areas = others.map { $0.frame.width * $0.frame.height }
        // Rounding to whole points can leave equal seats a point apart.
        let slack = others.map { $0.frame.width + $0.frame.height }.max() ?? 0
        guard let low = areas.min(), let high = areas.max() else { return }
        for (placement, area) in zip(others, areas) where edit.dragged.contains(placement.window) {
            guard let window = candidates.ordered.first(where: { $0.id == placement.window }) else { continue }
            if area <= low + slack, areas.filter({ $0 <= low + slack }).count == 1 {
                store.setPreference(.small, for: window.bundleID)
            } else if area >= high - slack, areas.filter({ $0 >= high - slack }).count == 1 {
                store.setPreference(.tall, for: window.bundleID)
            }
        }
    }

    private func performUndoOpen() async -> Outcome {
        clearCycle()
        return await performEnd(Self.ownOpening)
    }

    private func performPutBack() async -> Outcome {
        guard system.isTrusted else { return .needsPermission }
        let hidden = history.takeHidden()
        records[Self.ownOpening] = nil
        for record in records.keys { records[record]?.forgetHidden() }
        let snapshot = await show(hidden, waitingFor: history.windows)
        let alive = snapshot.windows.filter { !$0.isMinimized && !$0.isHidden && !$0.isFullScreen }
        cycle = nil
        pending = nil
        guard
            let restoration = history.take(alive: Set(alive.map(\.window.id)), screens: snapshot.screens)
        else {
            if !hidden.isEmpty { return .restored }
            log("put back: nothing to put back")
            return .nothingToPutBack
        }
        let actual = await system.apply(restoration.frames, animated: store.animates)
        log("put back: \(actual.count) of \(restoration.frames.count) windows returned")
        await system.raise(restoration.order, focus: restoration.order.first)
        return .restored
    }
}

/// One thing already opened for a layout: an item, or what a box asked its app for.
private struct OpeningStep: Equatable {
    let item: OpenItem
    let app: String?
}
