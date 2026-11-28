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
    private var screens = [mainScreen, sideScreen]
    private var previous: WindowID?

    init(_ windows: [RawWindow], focused: UInt32?) {
        self.windows = windows
        focusedID = focused.map(id)
    }

    var isTrusted: Bool { lock.withLock { trusted } }
    var applyCalls: [[WindowID: CGRect]] { lock.withLock { applied } }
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
    func distrust() { lock.withLock { trusted = false } }
    func setMinimum(_ size: CGSize, _ number: UInt32) { lock.withLock { minimums[id(number)] = size } }
    func vanishOnMove(_ number: UInt32) { lock.withLock { _ = vanishing.insert(id(number)) } }
    func slow(_ duration: Duration) { lock.withLock { delay = duration } }
    func setFocus(_ number: UInt32?) { lock.withLock { focusedID = number.map(id) } }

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
                windows[index].window.frame = frame
                actual[window] = frame
            }
            return actual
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
