import CoreGraphics
import Testing

@testable import ArightCore

/// Four windows of which three cannot share a column, so the first two four-window shapes fall back to the same one.
private func crowded() -> (Suite, FakeWindowSystem, Engine) {
    let suite = Suite()
    let store = suite.store()
    for app in ["b", "c", "d"] { store.learnMinimum(CGSize(width: 0, height: 400), for: app) }
    let system = FakeWindowSystem([raw(1, "a"), raw(2, "b"), raw(3, "c"), raw(4, "d")], focused: 1)
    for number: UInt32 in 2...4 { system.setMinimum(CGSize(width: 0, height: 400), number) }
    return (suite, system, Engine(system: system, store: store))
}

@Test func everyPressShowsADifferentArrangement() async {
    let (suite, system, engine) = crowded()
    defer { withExtendedLifetime(suite) {} }
    var seen: [[CGRect?]] = []
    var labels: [Outcome] = []
    for _ in 0..<8 {
        labels.append(await engine.arrange())
        seen.append((1...4).map { system.frame($0) })
        if case .arranged(let step, let count) = labels.last, step == count { break }
    }
    let count = labels.count
    #expect(count > 1)
    #expect(labels == (1...count).map { .arranged(step: $0, of: count) })
    for (index, frames) in seen.enumerated() {
        #expect(!seen.dropFirst(index + 1).contains(frames), "step \(index + 1) is shown again")
    }
}

@Test func afterTheLastShapeTheFirstComesBack() async {
    let (suite, system, engine) = crowded()
    defer { withExtendedLifetime(suite) {} }
    guard case .arranged(_, let count) = await engine.arrange() else {
        Issue.record("nothing arranged")
        return
    }
    let first = (1...3).map { system.frame($0) }
    for _ in 1..<count { _ = await engine.arrange() }
    #expect(await engine.arrange() == .arranged(step: 1, of: count))
    #expect((1...3).map { system.frame($0) } == first)
}
