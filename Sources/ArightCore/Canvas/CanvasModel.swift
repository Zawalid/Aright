import CoreGraphics
import Foundation
import Observation

/// The state behind the desktop picture: what the key will do, and the ways to change it.
@MainActor
@Observable
public final class CanvasModel {
    public private(set) var state: CanvasState?

    private let engine: Engine
    private let system: any WindowSystem
    private let store: any ChoiceStore
    /// Nil follows the focused window's screen.
    private var chosen: ScreenID?
    private var edit: PendingEdit?
    private var refreshes = 0

    public init(engine: Engine, system: any WindowSystem, store: any ChoiceStore) {
        self.engine = engine
        self.system = system
        self.store = store
    }

    public func refresh() async {
        refreshes += 1
        let mine = refreshes
        let next = await read()
        // A slower, older read must not replace a newer picture.
        if mine == refreshes { state = next }
    }

    public func choose(screen: ScreenID) async {
        chosen = screen
        await refresh()
    }

    /// Drags a window onto another's place. Either may be waiting.
    public func swap(_ dragged: WindowID, _ target: WindowID) async {
        guard dragged != target, let preview = await engine.preview(screen: chosen) else { return }
        var arrangement = preview.arrangement
        let known = Set(arrangement.placements.map(\.window) + arrangement.waiting)
        guard known.contains(dragged), known.contains(target) else { return await refresh() }
        let other = { (window: WindowID) in
            if window == dragged { return target }
            return window == target ? dragged : window
        }
        arrangement.placements = arrangement.placements.map { placement in
            var placement = placement
            placement.window = other(placement.window)
            return placement
        }
        arrangement.waiting = arrangement.waiting.map(other)
        let candidates = preview.candidates
        let ids = Set(candidates.ordered.map(\.id))
        guard let leader = candidates.ordered.first?.id else { return }
        var moved: Set<WindowID> = [dragged]
        if let edit, edit.screen == candidates.screen.id, edit.candidates == ids, edit.focused == leader {
            moved.formUnion(edit.dragged)
        }
        let next = PendingEdit(
            arrangement: arrangement, dragged: moved, screen: candidates.screen.id, candidates: ids, focused: leader)
        edit = next
        await engine.setPending(next)
        await refresh()
    }

    public func makeMain(_ window: WindowID) async {
        guard let big = state?.seats.first?.window.id else { return }
        await swap(window, big)
    }

    /// Makes a shape from the strip the first one tried.
    public func pick(_ entry: MapEntry) async {
        guard let area = state?.screen?.usable else { return }
        store.setPreferredShape(entry.choice, count: entry.choiceCount, orientation: Orientation(area: area))
        await restart()
    }

    public func setMainShare(_ share: CGFloat) async {
        guard let count = state?.seats.count else { return }
        store.setMainShare(share, count: count)
        await restart()
    }

    /// Moves one line of the shape on show. The main line is the main width; any other is kept for that shape.
    public func resize(_ handle: LayoutNode.Handle, to position: CGFloat) async {
        guard let state, case .builtIn(let shape)? = state.shape,
            let result = Desk.resize(state, handle, to: position, snapping: false)
        else { return }
        if Desk.isMain(handle, in: state) {
            let mirrored = Desk.isMirrored(state)
            guard let share = mirrored ? result.fractions.last : result.fractions.first else { return }
            store.setMainShare(share, count: state.seats.count)
        } else {
            var sizes = store.shapeSizes(for: shape)
            sizes[handle.key] = result.fractions
            store.setShapeSizes(sizes, for: shape)
        }
        await restart()
    }

    /// One line back to where its shape puts it.
    public func resetSize(_ handle: LayoutNode.Handle) async {
        guard let state, case .builtIn(let shape)? = state.shape else { return }
        if Desk.isMain(handle, in: state) {
            store.setMainShare(Planner.defaultMainShare, count: state.seats.count)
        } else {
            var sizes = store.shapeSizes(for: shape)
            sizes[handle.key] = nil
            store.setShapeSizes(sizes, for: shape)
        }
        await restart()
    }

    /// Back to the sizes the shape on show starts with.
    public func resetSizes() async {
        guard let state, case .builtIn(let shape)? = state.shape else { return }
        store.setShapeSizes(nil, for: shape)
        if shape.hasMainWidth { store.setMainShare(Planner.defaultMainShare, count: state.seats.count) }
        await restart()
    }

    /// The windows on a screen that would be arranged but for their app being set to be ignored.
    private func ignored(_ snapshot: SystemSnapshot, on screen: ScreenID?) -> [ManagedWindow] {
        snapshot.windows.filter {
            $0.screen == screen && $0.isStandard && $0.isResizable && !$0.isMinimized && !$0.isHidden
                && !$0.isFullScreen && !$0.isOwn && store.preference(for: $0.window.bundleID) == .ignore
        }.map(\.window)
    }

    private func isResized(_ shape: ShapeRef, count: Int) -> Bool {
        guard case .builtIn(let id) = shape else { return false }
        return !store.shapeSizes(for: id).isEmpty
            || (id.hasMainWidth && abs(store.mainShare(count: count) - Planner.defaultMainShare) > 0.0001)
    }

    public func setGap(_ gap: CGFloat) async {
        store.gap = gap
        await restart()
    }

    public func setWindowsPerScreen(_ count: Int) async {
        store.windowsPerScreen = count
        await restart()
    }

    /// The shapes changed elsewhere: start the cycle again and look.
    public func shapesChanged() async {
        await restart()
    }

    public func setPreference(_ preference: AppPreference, of window: WindowID) async {
        let all = (state?.seats.map(\.window) ?? []) + (state?.waiting ?? []) + (state?.ignored ?? [])
        guard let bundleID = all.first(where: { $0.id == window })?.bundleID else { return }
        store.setPreference(preference, for: bundleID)
        await restart()
    }

    public func arrange() async -> Outcome {
        // The screen on show may have been unplugged since the last look.
        if let chosen, !(await system.snapshot()).screens.contains(where: { $0.id == chosen }) {
            self.chosen = nil
        }
        let outcome = await engine.arrange(screen: chosen)
        edit = nil
        await refresh()
        return outcome
    }

    /// Arranges with one of the person's shapes now.
    public func arrange(shape: UUID) async -> Outcome {
        let outcome = await engine.arrange(screen: chosen, shape: shape)
        edit = nil
        await refresh()
        return outcome
    }

    public func putBack() async -> Outcome {
        let outcome = await engine.putBack()
        edit = nil
        await refresh()
        return outcome
    }

    private func restart() async {
        edit = nil
        await engine.restartCycle()
        await refresh()
    }

    private func read() async -> CanvasState {
        let gap = store.gap
        guard system.isTrusted else {
            return CanvasState(
                trusted: false, screens: [], screen: nil, seats: [], waiting: [], map: nil, mainShare: nil, gap: gap,
                canPutBack: false, windowsPerScreen: store.windowsPerScreen)
        }
        let snapshot = await system.snapshot()
        if let chosen, !snapshot.screens.contains(where: { $0.id == chosen }) { self.chosen = nil }
        let preview = await engine.preview(screen: chosen)
        let canPutBack = await engine.canPutBack
        guard let preview else {
            let wanted = chosen ?? snapshot.pointerScreen
            let screen = snapshot.screens.first { $0.id == wanted } ?? snapshot.screens.first
            return CanvasState(
                trusted: true, screens: snapshot.screens, screen: screen, seats: [], waiting: [], map: nil,
                mainShare: nil, gap: gap, canPutBack: canPutBack, windowsPerScreen: store.windowsPerScreen,
                ignored: ignored(snapshot, on: screen?.id))
        }
        let windows = Dictionary(uniqueKeysWithValues: preview.candidates.ordered.map { ($0.id, $0) })
        // Already in order: the window in use first.
        let placed = preview.arrangement.placements
        let units =
            preview.map.entries.indices.contains(preview.map.current)
            ? preview.map.entries[preview.map.current].seats : []
        let seats = zip(placed, units).enumerated().compactMap { index, pair in
            windows[pair.0.window].map {
                CanvasSeat(window: $0, index: index, frame: pair.1, preference: store.preference(for: $0.bundleID))
            }
        }
        let taken = Set(seats.map(\.window.id))
        let mainShare =
            preview.arrangement.shape.hasMainWidth ? store.mainShare(count: seats.count) : nil
        let area = preview.candidates.screen.usable
        return CanvasState(
            trusted: true, screens: snapshot.screens, screen: preview.candidates.screen, seats: seats,
            waiting: preview.candidates.ordered.filter { !taken.contains($0.id) }, map: preview.map,
            mainShare: mainShare, gap: gap, canPutBack: canPutBack,
            open: open(snapshot, windows, area: area, inUse: preview.candidates.ordered.first?.id),
            mainLimit: mainShare == nil ? nil : limit(seats, area: area, gap: gap),
            windowsPerScreen: store.windowsPerScreen, tree: preview.arrangement.tree,
            shape: preview.arrangement.shape,
            minimums: Dictionary(
                uniqueKeysWithValues: seats.compactMap { seat in
                    store.minimumSize(for: seat.window.bundleID).map { (seat.window.id, $0) }
                }),
            isResized: isResized(preview.arrangement.shape, count: seats.count),
            ignored: ignored(snapshot, on: preview.candidates.screen.id))
    }

    private func open(
        _ snapshot: SystemSnapshot, _ windows: [WindowID: ManagedWindow], area: CGRect, inUse: WindowID?
    ) -> [OpenWindow] {
        snapshot.windows.compactMap { raw in
            guard let window = windows[raw.window.id] else { return nil }
            let frame = window.frame
            let unit = CGRect(
                x: (frame.minX - area.minX) / max(area.width, 1), y: (frame.minY - area.minY) / max(area.height, 1),
                width: frame.width / max(area.width, 1), height: frame.height / max(area.height, 1))
            return OpenWindow(window: window, frame: unit, isInUse: window.id == inUse)
        }
    }

    /// The widest window beside the big seat decides how far the big seat can grow.
    private func limit(_ seats: [CanvasSeat], area: CGRect, gap: CGFloat) -> MainLimit? {
        let needs = seats.dropFirst().compactMap { seat in
            store.minimumSize(for: seat.window.bundleID).map { (seat.window.appName, $0.width) }
        }
        guard let widest = needs.max(by: { $0.1 < $1.1 }), widest.1 > 0 else { return nil }
        // A column at the edge of the screen carries a whole gap outside and half a gap inside.
        let share = 1 - (widest.1 + gap * 1.5) / max(area.width, 1)
        guard share < Desk.mainShares.upperBound else { return nil }
        return MainLimit(share: max(share, Desk.mainShares.lowerBound), appName: widest.0)
    }
}
