import CoreGraphics
import Foundation

public struct CycleStep: Equatable, Sendable {
    /// The windows the step may seat, the one in use first.
    public let group: [WindowID]
    public let shape: ShapeRef
    /// Which group of waiting windows this belongs to. Nil for a person's shape, which fills from all of them.
    public let groupIndex: Int?

    public init(group: [WindowID], shape: ShapeRef, groupIndex: Int?) {
        self.group = group
        self.shape = shape
        self.groupIndex = groupIndex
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
        ordered: [WindowID], screen: ScreenID, orientation: Orientation, perScreen: Int = 4, custom: [UUID] = [],
        preferred: (Int) -> ShapeRef?
    ) -> CycleState {
        let leader = ordered.first ?? WindowID(raw: 0)
        let others = Array(ordered.dropFirst())
        let beside = max(perScreen - 1, 1)
        var groups = stride(from: 0, to: others.count, by: beside).map {
            [leader] + others[$0..<min($0 + beside, others.count)]
        }
        if groups.isEmpty { groups = [[leader]] }
        var steps: [CycleStep] = []
        for (index, group) in groups.enumerated() {
            let first = preferred(group.count)?.builtInID
            steps += ShapeCatalog.shapes(count: group.count, orientation: orientation, preferred: first)
                .map { CycleStep(group: group, shape: .builtIn($0), groupIndex: index) }
            // The person's shapes follow the first group, once.
            if index == 0 {
                steps += custom.map { CycleStep(group: ordered, shape: .user($0), groupIndex: nil) }
            }
        }
        // A picked shape of the person's starts the cycle.
        if let picked = preferred(groups[0].count)?.userID,
            let index = steps.firstIndex(where: { $0.shape == .user(picked) })
        {
            steps.insert(steps.remove(at: index), at: 0)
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
}
