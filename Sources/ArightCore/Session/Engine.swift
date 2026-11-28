import CoreGraphics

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
    /// Where each press is described. Never receives window titles.
    private let log: @Sendable (String) -> Void
    private var cycle: CycleState?
    private var history = History()
    private var pending: PendingEdit?
    private var tail: Task<Void, Never>?

    public init(
        system: any WindowSystem, store: any ChoiceStore, log: @escaping @Sendable (String) -> Void = { _ in }
    ) {
        self.system = system
        self.store = store
        self.log = log
    }

    public func arrange(screen: ScreenID? = nil) async -> Outcome {
        await inTurn { await self.performArrange(screen: screen) }
    }

    public func putBack() async -> Outcome {
        await inTurn { await self.performPutBack() }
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
    }

    public var canPutBack: Bool { !history.isEmpty }

    public func setPending(_ edit: PendingEdit?) async {
        await inTurn { await self.keep(edit) }
    }

    private func clearCycle() {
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
        /// The steps whose arrangement differs from every earlier one.
        var distinct: [Int]
    }

    private func decide(_ snapshot: SystemSnapshot, screen: ScreenID?) -> Decision? {
        let store = self.store
        guard
            let candidates = CandidateSelector.select(
                snapshot, preference: { store.preference(for: $0) }, screenOverride: screen),
            let leader = candidates.ordered.first?.id
        else { return nil }
        let ids = candidates.ordered.map(\.id)
        let area = candidates.screen.usable
        let orientation = Orientation(area: area)
        let preferred = { (count: Int) in store.preferredShape(count: count, orientation: orientation) }

        if let edit = pending, edit.screen == candidates.screen.id, edit.candidates == Set(ids), edit.focused == leader,
            var arrangement = Fitting.refit(
                edit.arrangement, area: area, gap: store.gap, minimums: minimums(candidates))
        {
            let seated = arrangement.placements.map(\.window)
            arrangement.waiting = ids.filter { !seated.contains($0) }
            let state = CycleState.start(
                ordered: seated + arrangement.waiting, screen: candidates.screen.id, orientation: orientation,
                perScreen: max(store.windowsPerScreen, seated.count),
                preferred: { $0 == seated.count ? arrangement.shape : preferred($0) })
            return Decision(
                candidates: candidates, cycle: state, arrangement: arrangement, edit: edit, reason: "canvas edit",
                distinct: distinctSteps(state, candidates))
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
                perScreen: store.windowsPerScreen, preferred: preferred)
        }
        // Shapes that come out the same, because windows would not fit them, are shown once.
        let distinct = distinctSteps(state, candidates)
        if change == nil {
            state.index = distinct.first { $0 > state.index } ?? 0
        }
        return Decision(
            candidates: candidates, cycle: state, arrangement: plan(state.steps[state.index], candidates, state),
            edit: nil, reason: change.map { "fresh: \($0)" } ?? "again", distinct: distinct)
    }

    /// The shapes available to the group of windows the decision seats, with `arrangement` as the current one.
    private func map(_ decision: Decision, showing arrangement: Arrangement) -> ShapeMap {
        let state = decision.cycle
        let area = decision.candidates.screen.usable
        let group = state.steps[state.index].group
        let own = decision.distinct.filter { state.steps[$0].group == group }
        let current = own.firstIndex(of: state.index) ?? 0
        var entries = own.map {
            MapEntry(plan(state.steps[$0], decision.candidates, state), area: area, step: state.steps[$0])
        }
        if entries.indices.contains(current) {
            entries[current] = MapEntry(arrangement, area: area, step: state.steps[state.index])
        }
        var groups: [[WindowID]] = []
        for step in state.steps where !groups.contains(step.group) { groups.append(step.group) }
        let windows = arrangement.placements.sorted { $0.seat < $1.seat }.map(\.window)
        let apps = windows.compactMap { id in decision.candidates.ordered.first { $0.id == id }?.bundleID }
        return ShapeMap(
            entries: entries, current: current, group: (groups.firstIndex(of: group) ?? 0) + 1, groups: groups.count,
            windows: windows, apps: apps, screen: decision.candidates.screen.id)
    }

    /// The steps whose arrangement differs from every earlier one.
    private func distinctSteps(_ state: CycleState, _ candidates: Candidates) -> [Int] {
        var shown: [[WindowID: CGRect]] = []
        var result: [Int] = []
        for (index, step) in state.steps.enumerated() {
            let arrangement = frames(plan(step, candidates, state))
            if !shown.contains(arrangement) {
                shown.append(arrangement)
                result.append(index)
            }
        }
        return result
    }

    private func plan(_ step: CycleStep, _ candidates: Candidates, _ state: CycleState) -> Arrangement {
        let windows = Dictionary(uniqueKeysWithValues: candidates.ordered.map { ($0.id, $0) })
        let seated = step.group.compactMap { windows[$0] }
        // The rest in the order frozen at the first press.
        var seen = Set(step.group)
        let waiting = state.steps.flatMap(\.group).filter { seen.insert($0).inserted }
        let orientation = Orientation(area: candidates.screen.usable)
        let preferences = Dictionary(
            uniqueKeysWithValues: seated.map { ($0.id, store.preference(for: $0.bundleID)) })
        return Fitting.plan(
            PlanRequest(
                seated: seated, preferences: preferences, area: candidates.screen.usable, shape: step.shape,
                gap: store.gap, mainShare: store.mainShare(count: seated.count)),
            candidatesBeyondSeats: waiting, minimums: minimums(candidates),
            preferredShape: { store.preferredShape(count: $0, orientation: orientation) },
            mainShare: { self.store.mainShare(count: $0) })
    }

    private func minimums(_ candidates: Candidates) -> [WindowID: CGSize] {
        var result: [WindowID: CGSize] = [:]
        for window in candidates.ordered { result[window.id] = store.minimumSize(for: window.bundleID) }
        return result
    }

    // MARK: Doing

    private func performArrange(screen: ScreenID?) async -> Outcome {
        guard system.isTrusted else { return .needsPermission }
        let snapshot = await system.snapshot()
        // A window already smaller than what was learned shows the learned size was wrong.
        for raw in snapshot.windows where !raw.isMinimized && !raw.isFullScreen && !raw.isOwn {
            store.relaxMinimum(to: raw.window.frame.size, for: raw.window.bundleID)
        }
        guard let decision = decide(snapshot, screen: screen) else {
            pending = nil
            log("press: nothing to arrange among \(snapshot.windows.count) windows")
            return .nothingToArrange
        }
        if let edit = decision.edit { savePreferences(edit, decision.candidates) }
        pending = nil

        let candidates = decision.candidates
        let before = Dictionary(uniqueKeysWithValues: candidates.ordered.map { ($0.id, $0.frame) })
        let order = snapshot.windows.map(\.window.id).filter { before[$0] != nil }

        var arrangement = decision.arrangement
        var targets = frames(arrangement)
        var actual = await move(targets, from: before, order: order)

        if await learnRefusals(targets, &actual, before: before, candidates) {
            let step = decision.cycle.steps[decision.cycle.index]
            let kept =
                decision.edit == nil
                ? nil
                : Fitting.refit(
                    arrangement, area: candidates.screen.usable, gap: store.gap, minimums: minimums(candidates))
            let replanned = kept ?? plan(step, candidates, decision.cycle)
            var second = frames(replanned)
            // A window that lost its seat goes back to where this press found it.
            for window in targets.keys where second[window] == nil { second[window] = before[window] }
            second = second.filter { actual[$0.key] != nil }
            let moved = await move(second, from: actual, order: order)
            for window in second.keys { actual[window] = moved[window] }
            arrangement = replanned
            targets = second
        }

        let seated = arrangement.placements.map(\.window).filter { actual[$0] != nil }
        // An uncounted window in use, such as a dialog, keeps the focus.
        let real = snapshot.windows.first { $0.window.id == snapshot.focused }
        let steals = screen != nil || real.map { $0.isOwn || before[$0.window.id] != nil } ?? true
        await system.raise(seated, focus: steals ? seated.first : nil)

        var state = decision.cycle
        state.applied = actual.filter { seated.contains($0.key) }
        cycle = state
        let result = map(decision, showing: arrangement)
        describe(decision, result, asked: targets, actual: actual, focused: snapshot.focused)
        return .arranged(result)
    }

    private func describe(
        _ decision: Decision, _ map: ShapeMap, asked: [WindowID: CGRect], actual: [WindowID: CGRect],
        focused: WindowID?
    ) {
        let groups = map.groups > 1 ? ", windows \(map.group) of \(map.groups)" : ""
        let shape = map.entries.indices.contains(map.current) ? map.entries[map.current].shape.rawValue : "none"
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
        log(lines.joined(separator: "\n"))
    }

    /// Records the move for put back, applies it, and notes where windows really ended.
    private func move(
        _ targets: [WindowID: CGRect], from: [WindowID: CGRect], order: [WindowID]
    ) async -> [WindowID: CGRect] {
        let moves = targets.compactMap { window, to in from[window].map { Move(window: window, from: $0, to: to) } }
        history.record(moves, order: order)
        let actual = await system.apply(targets, animated: store.animates)
        // A window that did not answer keeps its earlier place on record; put back skips it if it is gone.
        history.settle(actual)
        return actual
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
        history.settle(settled)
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

    private func performPutBack() async -> Outcome {
        guard system.isTrusted else { return .needsPermission }
        let snapshot = await system.snapshot()
        let alive = snapshot.windows.filter { !$0.isMinimized && !$0.isHidden && !$0.isFullScreen }
        cycle = nil
        pending = nil
        guard
            let restoration = history.take(alive: Set(alive.map(\.window.id)), screens: snapshot.screens)
        else {
            log("put back: nothing to put back")
            return .nothingToPutBack
        }
        let actual = await system.apply(restoration.frames, animated: store.animates)
        log("put back: \(actual.count) of \(restoration.frames.count) windows returned")
        await system.raise(restoration.order, focus: restoration.order.first)
        return .restored
    }
}
