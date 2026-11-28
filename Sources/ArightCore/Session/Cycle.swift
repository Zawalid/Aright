import CoreGraphics

public struct CycleStep: Equatable, Sendable {
    /// The seated windows, the big seat first.
    public let group: [WindowID]
    public let shape: ShapeID

    public init(group: [WindowID], shape: ShapeID) {
        self.group = group
        self.shape = shape
    }
}

/// Where "press again" has got to. The steps are fixed at the first press, so raising windows does not reshuffle them.
public struct CycleState: Equatable, Sendable {
    public let screen: ScreenID
    public let focused: WindowID
    public let candidates: Set<WindowID>
    public let steps: [CycleStep]
    public var index: Int
    /// Where the seated windows of the current step ended up.
    public var applied: [WindowID: CGRect]

    public static func start(
        ordered: [WindowID], screen: ScreenID, orientation: Orientation, preferred: (Int) -> ShapeID?
    ) -> CycleState {
        let leader = ordered.first ?? WindowID(raw: 0)
        let others = Array(ordered.dropFirst())
        var groups = stride(from: 0, to: others.count, by: 3).map {
            [leader] + others[$0..<min($0 + 3, others.count)]
        }
        if groups.isEmpty { groups = [[leader]] }
        let steps = groups.flatMap { group in
            ShapeCatalog.shapes(count: group.count, orientation: orientation, preferred: preferred(group.count))
                .map { CycleStep(group: group, shape: $0) }
        }
        return CycleState(
            screen: screen, focused: leader, candidates: Set(ordered), steps: steps, index: 0, applied: [:])
    }

    /// Whether the next press is "again": same screen, same focus, same windows, seated windows still in place.
    public func continues(screen: ScreenID, focused: WindowID, frames: [WindowID: CGRect]) -> Bool {
        change(screen: screen, focused: focused, frames: frames) == nil
    }

    /// Why the next press is not "again", in words for the log. Nil when it is.
    func change(screen: ScreenID, focused: WindowID, frames: [WindowID: CGRect]) -> String? {
        if applied.isEmpty { return "nothing was arranged" }
        if screen != self.screen { return "another screen" }
        if focused != self.focused { return "focus changed from \(self.focused.raw) to \(focused.raw)" }
        let now = Set(frames.keys)
        if now != candidates {
            let list = { (set: Set<WindowID>) in set.map(\.raw).sorted().map(String.init).joined(separator: " ") }
            return
                "windows changed, new [\(list(now.subtracting(candidates)))], gone [\(list(candidates.subtracting(now)))]"
        }
        for (window, left) in applied.sorted(by: { $0.key.raw < $1.key.raw }) {
            guard let frame = frames[window], !frame.isClose(to: left) else { continue }
            return "window \(window.raw) moved from \(frame.short) (left at \(left.short))"
        }
        return nil
    }

    public func advanced() -> CycleState {
        var next = self
        next.index = (index + 1) % max(steps.count, 1)
        return next
    }
}
