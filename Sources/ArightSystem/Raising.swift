import ApplicationServices
import ArightCore

/// The order of calls that puts windows forward without disturbing focus more than needed. See
/// `docs/spikes/raise-and-speed.md`.
enum Raising {
    enum Step: Equatable {
        /// Brings the window's app to the front. It lifts that app's other windows too, so it comes first.
        case bringAppForward(WindowID)
        case raise(WindowID)
        case makeMain(WindowID)
    }

    static func steps(frontToBack: [WindowID], focus: WindowID?, focusIsInFront: Bool) -> [Step] {
        var steps: [Step] = []
        if let focus, !focusIsInFront { steps.append(.bringAppForward(focus)) }
        steps += frontToBack.reversed().filter { $0 != focus }.map { .raise($0) }
        if let focus { steps += [.raise(focus), .makeMain(focus)] }
        return steps
    }

    /// Blocking. Windows without a handle are skipped.
    static func perform(_ steps: [Step], handle: (WindowID) -> WindowHandle?) {
        for step in steps {
            switch step {
            case .bringAppForward(let window):
                guard let found = handle(window) else { continue }
                AXUIElementSetAttributeValue(
                    WindowReader.application(found.pid), kAXFrontmostAttribute as CFString, kCFBooleanTrue)
                // Activation finishes a moment later and would otherwise reorder what is raised next.
                Thread.sleep(forTimeInterval: 0.05)
            case .raise(let window):
                guard let found = handle(window) else { continue }
                AXUIElementPerformAction(found.element, kAXRaiseAction as CFString)
            case .makeMain(let window):
                guard let found = handle(window) else { continue }
                AXUIElementSetAttributeValue(found.element, kAXMainAttribute as CFString, kCFBooleanTrue)
            }
        }
    }
}
