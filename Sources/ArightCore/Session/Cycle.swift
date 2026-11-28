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
        guard !applied.isEmpty, screen == self.screen, focused == self.focused, Set(frames.keys) == candidates else {
            return false
        }
        return applied.allSatisfy { window, frame in frames[window]?.isClose(to: frame) == true }
    }

    public func advanced() -> CycleState {
        var next = self
        next.index = (index + 1) % max(steps.count, 1)
        return next
    }
}
