import CoreGraphics
import Foundation

@testable import ArightCore

/// A desktop in memory. Windows keep minimum sizes, can vanish when moved, and remember what was asked of them.
final class FakeWindowSystem: WindowSystem, @unchecked Sendable {
    private let lock = NSLock()
    private var windows: [RawWindow]
    private var focusedID: WindowID?
    private var trusted = true
    private var minimums: [WindowID: CGSize] = [:]
    private var vanishing: Set<WindowID> = []
    private var delay: Duration?
    private var applied: [[WindowID: CGRect]] = []
    private var glided: [Bool] = []
    private var screens = [mainScreen, sideScreen]
    private var previous: WindowID?
    private var ignoring: Set<WindowID> = []
    private var late: [WindowID: CGSize] = [:]
    private var stale: [WindowID: Int] = [:]
    private var silent: [WindowID: Bool] = [:]

    init(_ windows: [RawWindow], focused: UInt32?) {
        self.windows = windows
        focusedID = focused.map(id)
    }

    var isTrusted: Bool { lock.withLock { trusted } }
    var applyCalls: [[WindowID: CGRect]] { lock.withLock { applied } }
    /// Whether each move asked to glide.
    var glides: [Bool] { lock.withLock { glided } }
    var order: [WindowID] { lock.withLock { windows.map(\.window.id) } }
    var focus: WindowID? { lock.withLock { focusedID } }

    func frame(_ number: UInt32) -> CGRect? {
        lock.withLock { windows.first { $0.window.id == id(number) }?.window.frame }
    }

    func setScreens(_ new: [ScreenInfo]) {
        lock.withLock {
            screens = new
            windows.removeAll { window in !new.contains { $0.id == window.screen } }
        }
    }
    func setPrevious(_ number: UInt32?) { lock.withLock { previous = number.map(id) } }
    /// The window does not move at all, whatever is asked.
    func ignoreResizes(_ number: UInt32) { lock.withLock { _ = ignoring.insert(id(number)) } }
    /// The move reports this size once, while the window really takes the asked one.
    func answerLate(_ number: UInt32, with size: CGSize) { lock.withLock { late[id(number)] = size } }
    /// The move with this number reports where the window was before it, as an app still applying it would.
    func answerStale(_ number: UInt32, onMove move: Int) { lock.withLock { stale[id(number)] = move } }
    /// The next move does not report the window, which either moved or did not.
    func staySilentOnce(_ number: UInt32, afterMoving: Bool = false) {
        lock.withLock { silent[id(number)] = afterMoving }
    }
    func distrust() { lock.withLock { trusted = false } }
    func trust() { lock.withLock { trusted = true } }
    func setMinimum(_ size: CGSize, _ number: UInt32) { lock.withLock { minimums[id(number)] = size } }
    func vanishOnMove(_ number: UInt32) { lock.withLock { _ = vanishing.insert(id(number)) } }
    func slow(_ duration: Duration) { lock.withLock { delay = duration } }
    func setFocus(_ number: UInt32?) { lock.withLock { focusedID = number.map(id) } }

    /// A window that appears, in front, as when an app has just opened it.
    func add(_ window: RawWindow) { lock.withLock { windows.insert(window, at: 0) } }
    var all: [RawWindow] { lock.withLock { windows } }

    func change(_ number: UInt32, _ change: (inout RawWindow) -> Void) {
        lock.withLock {
            guard let index = windows.firstIndex(where: { $0.window.id == id(number) }) else { return }
            change(&windows[index])
        }
    }

    func snapshot() async -> SystemSnapshot {
        lock.withLock {
            SystemSnapshot(
                windows: windows, screens: screens, focused: focusedID, previousFocused: previous,
                pointerScreen: mainScreen.id)
        }
    }

    func apply(_ frames: [WindowID: CGRect], animated: Bool) async -> [WindowID: CGRect] {
        if let delay = lock.withLock({ delay }) { try? await Task.sleep(for: delay) }
        return lock.withLock {
            applied.append(frames)
            glided.append(animated)
            var actual: [WindowID: CGRect] = [:]
            for (window, asked) in frames {
                if vanishing.contains(window) {
                    windows.removeAll { $0.window.id == window }
                    continue
                }
                guard let index = windows.firstIndex(where: { $0.window.id == window }) else { continue }
                let minimum = minimums[window] ?? .zero
                var frame = asked
                frame.size = CGSize(width: max(asked.width, minimum.width), height: max(asked.height, minimum.height))
                if ignoring.contains(window) { frame = windows[index].window.frame }
                if let moved = silent.removeValue(forKey: window) {
                    if moved { windows[index].window.frame = frame }
                    continue
                }
                let before = windows[index].window.frame
                windows[index].window.frame = frame
                actual[window] = frame
                if let left = stale[window] {
                    stale[window] = left - 1
                    if left == 1 { actual[window] = before }
                }
                if let size = late.removeValue(forKey: window) { actual[window]?.size = size }
            }
            return actual
        }
    }

    func frames(of wanted: [WindowID]) async -> [WindowID: CGRect] {
        lock.withLock {
            Dictionary(
                uniqueKeysWithValues: windows.filter { wanted.contains($0.window.id) }.map {
                    ($0.window.id, $0.window.frame)
                })
        }
    }

    func raise(_ frontToBack: [WindowID], focus: WindowID?) async {
        lock.withLock {
            let raised = frontToBack.compactMap { wanted in windows.first { $0.window.id == wanted } }
            windows = raised + windows.filter { !frontToBack.contains($0.window.id) }
            if let focus { focusedID = focus }
        }
    }
}
