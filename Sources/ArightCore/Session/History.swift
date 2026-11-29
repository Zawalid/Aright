import CoreGraphics

public struct Move: Equatable, Sendable {
    public let window: WindowID
    public let from: CGRect
    public let to: CGRect

    public init(window: WindowID, from: CGRect, to: CGRect) {
        self.window = window
        self.from = from
        self.to = to
    }
}

public struct Restoration: Equatable, Sendable {
    public let frames: [WindowID: CGRect]
    /// Front to back.
    public let order: [WindowID]
}

/// Where windows were before they were moved, so one "put back" can return them. Follows Rimline's `WindowHistory`.
public struct History: Sendable {
    private struct Entry: Sendable {
        var original: CGRect
        /// Places that still count as "where it was left". Two while a move is unconfirmed: the target, and where
        /// the window started in case it never moved.
        var left: [CGRect]
    }

    private var entries: [WindowID: Entry] = [:]
    private var order: [WindowID] = []
    private var hidden: [String] = []

    public init() {}

    public var isEmpty: Bool { entries.isEmpty && hidden.isEmpty }
    /// The windows with a place on record.
    public var windows: Set<WindowID> { Set(entries.keys) }

    /// Apps hidden on the person's behalf, to be shown again.
    public mutating func record(hidden apps: [String]) {
        hidden += apps.filter { !hidden.contains($0) }
    }

    public mutating func takeHidden() -> [String] {
        defer { hidden = [] }
        return hidden
    }

    /// Call before moving windows. The earlier place is kept while a window is still where it was last put; once the
    /// person has moved it by hand, the new place is the one to return to.
    public mutating func record(_ moves: [Move], order current: [WindowID]) {
        order += current.filter { !order.contains($0) }
        for move in moves {
            if var entry = entries[move.window] {
                if !entry.left.contains(where: { $0.isClose(to: move.from) }) { entry.original = move.from }
                entry.left = [move.to, move.from]
                entries[move.window] = entry
            } else {
                entries[move.window] = Entry(original: move.from, left: [move.to, move.from])
            }
        }
    }

    /// What the windows really ended at, which can differ from what was asked.
    public mutating func settle(_ actual: [WindowID: CGRect]) {
        for (window, frame) in actual { entries[window]?.left = [frame] }
    }

    /// Everything needed to put back, for the windows still around. The history is empty afterwards.
    public mutating func take(alive: Set<WindowID>, screens: [ScreenInfo]) -> Restoration? {
        defer {
            entries = [:]
            order = []
        }
        let frames = entries.filter { alive.contains($0.key) }.mapValues { Self.visible($0.original, on: screens) }
        guard !frames.isEmpty else { return nil }
        return Restoration(frames: frames, order: order.filter { alive.contains($0) })
    }

    /// As `take`, but only for windows nobody has moved since: those still where they were left, and those left on a
    /// screen that has since gone, which the system moved itself. The history is empty afterwards.
    public mutating func takeUntouched(_ current: [WindowID: CGRect], screens: [ScreenInfo]) -> Restoration? {
        entries = entries.filter { window, entry in
            guard let now = current[window] else { return false }
            if entry.left.contains(where: { $0.isClose(to: now) }) { return true }
            // One that also started on that screen has no place to go back to; it stays where it landed.
            return entry.left.allSatisfy { Self.isGone($0, from: screens) }
                && !Self.isGone(entry.original, from: screens)
        }
        return take(alive: Set(current.keys), screens: screens)
    }

    /// Forgets what has already been undone by other means: windows back at their first place, and apps shown again.
    public mutating func release(returned: [WindowID: CGRect], shown: [String]) {
        for (window, frame) in returned where entries[window]?.original.isClose(to: frame) == true {
            entries[window] = nil
        }
        hidden.removeAll { shown.contains($0) }
    }

    /// The apps on record as hidden.
    public var hiddenApps: [String] { hidden }

    /// Apps shown again by other means.
    public mutating func forgetHidden() {
        hidden = []
    }

    /// Less than half of it is on any connected screen.
    private static func isGone(_ frame: CGRect, from screens: [ScreenInfo]) -> Bool {
        let seen = screens.reduce(CGFloat(0)) { total, screen in
            let shared = screen.frame.intersection(frame)
            return total + (shared.isNull ? 0 : shared.width * shared.height)
        }
        return seen < frame.width * frame.height / 2
    }

    /// A frame that is less than half visible, because its screen is gone or smaller, is pulled inside a screen.
    private static func visible(_ frame: CGRect, on screens: [ScreenInfo]) -> CGRect {
        let overlap = { (screen: ScreenInfo) -> CGFloat in
            let shared = screen.frame.intersection(frame)
            return shared.isNull ? 0 : shared.width * shared.height
        }
        let seen = screens.reduce(0) { $0 + overlap($1) }
        guard seen < frame.width * frame.height / 2,
            let best = screens.first(where: { overlap($0) > 0 }) ?? screens.first
        else { return frame }
        let area = best.usable
        let width = min(frame.width, area.width)
        let height = min(frame.height, area.height)
        return CGRect(
            x: min(max(frame.minX, area.minX), area.maxX - width),
            y: min(max(frame.minY, area.minY), area.maxY - height), width: width, height: height)
    }
}
