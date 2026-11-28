import CoreGraphics
import Foundation
import Testing

@testable import ArightCore

private final class Lines: @unchecked Sendable {
    private let lock = NSLock()
    private var stored: [String] = []
    var all: [String] { lock.withLock { stored } }
    func add(_ line: String) { lock.withLock { stored.append(line) } }
    func take() -> String {
        lock.withLock {
            defer { stored = [] }
            return stored.joined(separator: "\n")
        }
    }
}

private func desk() -> (Suite, FakeWindowSystem, Lines, Engine) {
    let suite = Suite()
    let windows = [raw(1, "claude"), raw(2, "com.google.Chrome"), raw(3, "com.apple.finder")]
    let system = FakeWindowSystem(windows, focused: 1)
    let lines = Lines()
    let engine = Engine(system: system, store: suite.store(), log: { lines.add($0) })
    return (suite, system, lines, engine)
}

@Test func logSaysWhetherAPressWasAgain() async {
    let (_, _, lines, engine) = desk()
    _ = await engine.arrange()
    let first = lines.take()
    #expect(first.contains("fresh: first press"))
    #expect(first.contains("step 1 of 4, shape threeDefault"))
    #expect(first.contains("window 3 com.apple.finder asked 692,4 304x294 got 692,4 304x294"))
    _ = await engine.arrange()
    let second = lines.take()
    #expect(second.contains("again"))
    #expect(second.contains("step 2 of 4, shape threeColumns"))
}

@Test func logSaysWhyAPressStartedAfresh() async {
    let (_, system, lines, engine) = desk()
    _ = await engine.arrange()
    _ = lines.take()
    system.change(2) { $0.window.frame.origin.x += 50 }
    _ = await engine.arrange()
    #expect(lines.take().contains("fresh: window 2 moved from 742,302 304x694 (left at 692,302 304x694)"))
    system.setFocus(2)
    _ = await engine.arrange()
    #expect(lines.take().contains("fresh: focus changed from 1 to 2"))
    system.change(3) { $0.isMinimized = true }
    _ = await engine.arrange()
    #expect(lines.take().contains("fresh: windows changed, new [], gone [3]"))
}

@Test func logNeverContainsTitles() async {
    let (_, _, lines, engine) = desk()
    _ = await engine.arrange()
    _ = await engine.putBack()
    #expect(lines.all.contains { $0.contains("put back") })
    #expect(!lines.all.contains { $0.contains("w1") || $0.contains("w2") })
}
