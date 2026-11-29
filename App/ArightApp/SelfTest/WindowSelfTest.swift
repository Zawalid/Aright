import AppKit
import ArightCore
import ArightSystem

/// Arranges windows of its own on the real desktop and reports what happened. It never touches another app's window.
@MainActor
enum WindowSelfTest {
    static func run(report: @escaping (String) -> Void) async -> Bool {
        var passed = true
        func check(_ name: String, _ ok: Bool, _ detail: String = "") {
            passed = passed && ok
            report("\(ok ? "PASS" : "FAIL") \(name)\(detail.isEmpty ? "" : " (\(detail))")")
        }

        let system = AXWindowSystem(onlyProcess: getpid(), includeOwn: true)
        guard system.isTrusted else {
            check("accessibility permission", false, "grant it to Aright, then run again")
            return false
        }

        let suite = "aright-selftest-\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suite) else { return false }
        defer { UserDefaults.standard.removePersistentDomain(forName: suite) }
        let engine = Engine(system: system, store: DefaultsStore(defaults: defaults))

        NSApp.setActivationPolicy(.regular)
        let usable = NSScreen.main?.visibleFrame.size ?? CGSize(width: 1200, height: 800)
        // Wider than its seat would be. Minimums are remembered per app and all six windows are one app, so three of
        // these must still fit one column.
        let minimum = CGSize(width: (usable.width * 0.4).rounded(), height: (usable.height * 0.3).rounded())
        report("info usable screen \(Int(usable.width)) x \(Int(usable.height))")
        let windows = (1...6).map { number -> NSWindow in
            let offset = CGFloat(number) * 28
            let window = NSWindow(
                contentRect: NSRect(x: 120 + offset, y: 120 + offset, width: 420, height: 300),
                styleMask: [.titled, .closable, .resizable], backing: .buffered, defer: false)
            window.title = "Aright self test \(number)"
            window.isReleasedWhenClosed = false
            window.collectionBehavior = [.moveToActiveSpace]
            return window
        }
        windows[1].minSize = minimum
        windows[1].setContentSize(minimum)
        defer { for window in windows { window.close() } }
        // Last ordered is frontmost: window 1 leads, window 2 follows it.
        for window in windows.reversed() { window.orderFrontRegardless() }
        NSApp.activate(ignoringOtherApps: true)
        windows[0].makeKeyAndOrderFront(nil)
        await pause()
        let before = windows.map(\.frame)
        guard windows.allSatisfy(\.isOnActiveSpace) else {
            check(
                "test windows are on the current desktop", false,
                "run it from an ordinary desktop, not a full screen app")
            return false
        }

        var times: [Double] = []
        func timed() async -> Outcome {
            let began = Date()
            let outcome = await engine.arrange()
            let took = Date().timeIntervalSince(began) * 1000
            times.append(took)
            let parts = await engine.lastTiming.map { "\($0.part.rawValue) \($0.milliseconds)" }
            report("info press \(Int(took)) ms: \(parts.joined(separator: ", "))")
            await pause()
            return outcome
        }

        let first = await timed()
        check("first press arranges", first.position?.step == 1, "shape \(first.position?.step ?? 0)")
        let moved = windows.indices.filter { !close(windows[$0].frame, before[$0]) }
        check("four windows take a seat", moved.count == 4, "moved \(moved.map { $0 + 1 })")
        check(
            "the window in use is the biggest",
            moved.contains(0)
                && area(windows[0])
                    == moved.map {
                        area(windows[$0])
                    }.max()
        )
        check("a window keeps its minimum size", windows[1].frame.width >= minimum.width - 6)
        check("seated windows do not overlap", !overlapping(moved.map { windows[$0].frame }))
        check(
            "seated windows stay on screen",
            moved.allSatisfy { index in
                NSScreen.screens.contains { $0.visibleFrame.insetBy(dx: -2, dy: -2).contains(windows[index].frame) }
            })
        check("the window in use stays focused", windows[0].isKeyWindow)

        let second = await timed()
        check("pressing again gives the next shape", second.position?.step == 2, "shape \(second.position?.step ?? 0)")

        let restored = await engine.putBack()
        await pause()
        check("put back reports success", restored == .restored, "\(restored)")
        let wrong = windows.indices.filter { !close(windows[$0].frame, before[$0]) }
        check("put back returns every window", wrong.isEmpty, "off: \(wrong.map { $0 + 1 })")

        let slowest = times.max() ?? 0
        check("a press settles quickly", slowest < 600, "slowest \(Int(slowest)) ms")
        return passed
    }

    private static func pause() async {
        try? await Task.sleep(for: .milliseconds(500))
    }

    private static func close(_ a: NSRect, _ b: NSRect) -> Bool {
        abs(a.minX - b.minX) <= 2 && abs(a.minY - b.minY) <= 2 && abs(a.width - b.width) <= 2
            && abs(a.height - b.height) <= 2
    }

    private static func area(_ window: NSWindow) -> CGFloat {
        window.frame.width * window.frame.height
    }

    private static func overlapping(_ frames: [NSRect]) -> Bool {
        frames.enumerated().contains { index, frame in
            frames.dropFirst(index + 1).contains { other in
                let shared = frame.insetBy(dx: 1, dy: 1).intersection(other)
                return !shared.isNull && !shared.isEmpty
            }
        }
    }
}
