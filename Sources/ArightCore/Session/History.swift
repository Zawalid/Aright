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
        var applied: CGRect
    }

    private var entries: [WindowID: Entry] = [:]
    private var order: [WindowID] = []

    public init() {}

    public var isEmpty: Bool { entries.isEmpty }

    /// Call before moving windows. The earlier place is kept while a window is still where it was last put; once the
    /// person has moved it by hand, the new place is the one to return to.
    public mutating func record(_ moves: [Move], order current: [WindowID]) {
        order += current.filter { !order.contains($0) }
        for move in moves {
            if var entry = entries[move.window] {
                if !entry.applied.isClose(to: move.from) { entry.original = move.from }
                entry.applied = move.to
                entries[move.window] = entry
            } else {
                entries[move.window] = Entry(original: move.from, applied: move.to)
            }
        }
    }

    /// What the windows really ended at, which can differ from what was asked.
    public mutating func settle(_ actual: [WindowID: CGRect]) {
        for (window, frame) in actual { entries[window]?.applied = frame }
    }

    /// Drops windows that vanished while being moved.
    public mutating func forget(_ windows: Set<WindowID>) {
        for window in windows { entries[window] = nil }
        order.removeAll { windows.contains($0) }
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
