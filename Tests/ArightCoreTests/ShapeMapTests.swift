import CoreGraphics
import Testing

@testable import ArightCore

private func desk(extra: [RawWindow] = []) -> (Suite, FakeWindowSystem, Engine) {
    let suite = Suite()
    let windows = [raw(1, "claude"), raw(2, "com.google.Chrome"), raw(3, "com.apple.finder")] + extra
    let system = FakeWindowSystem(windows, focused: 1)
    return (suite, system, Engine(system: system, store: suite.store()))
}

private func map(_ outcome: Outcome) -> ShapeMap? {
    if case .arranged(let map) = outcome { return map }
    return nil
}

@Test func firstPressDescribesTheShapes() async {
    let (suite, _, engine) = desk()
    defer { withExtendedLifetime(suite) {} }
    let first = map(await engine.arrange())
    #expect(
        first?.entries.map(\.shape) == [
            .builtIn(.threeDefault), .builtIn(.threeColumns), .builtIn(.threeMirrored), .builtIn(.threeTop),
        ])
    #expect(first?.current == 0)
    #expect(first?.group == 1)
    #expect(first?.groups == 1)
    #expect(first?.windows == [id(1), id(3), id(2)])
    #expect(first?.apps == ["claude", "com.apple.finder", "com.google.Chrome"])
    #expect(first?.screen == mainScreen.id)
    #expect(
        first?.entries.first?.seats == [
            CGRect(x: 0, y: 0, width: 0.69, height: 1), CGRect(x: 0.69, y: 0, width: 0.31, height: 0.3),
            CGRect(x: 0.69, y: 0.3, width: 0.31, height: 0.7),
        ])
    #expect(map(await engine.arrange())?.current == 1)
}

@Test func waitingWindowsFormTheirOwnGroup() async {
    let (suite, _, engine) = desk(extra: [raw(4), raw(5), raw(6)])
    defer { withExtendedLifetime(suite) {} }
    let first = map(await engine.arrange())
    #expect(first?.entries.count == 4)
    #expect(first?.group == 1)
    #expect(first?.groups == 2)
    for _ in 0..<3 { _ = await engine.arrange() }
    let next = map(await engine.arrange())
    #expect(next?.group == 2)
    #expect(next?.current == 0)
    #expect(next?.windows.count == 3)
}

@Test func repeatedShapesAppearOnce() async {
    let suite = Suite()
    defer { withExtendedLifetime(suite) {} }
    let store = suite.store()
    for app in ["b", "c", "d"] { store.learnMinimum(CGSize(width: 0, height: 400), for: app) }
    let system = FakeWindowSystem([raw(1, "a"), raw(2, "b"), raw(3, "c"), raw(4, "d")], focused: 1)
    for number: UInt32 in 2...4 { system.change(number) { $0.window.frame.size.height = 400 } }
    let first = map(await Engine(system: system, store: store).arrange())
    #expect(first?.entries.map(\.shape) == [.builtIn(.threeDefault), .builtIn(.fourTop), .builtIn(.fourGrid)])
}

@Test func previewShowsWhatTheNextPressDoes() async {
    let (suite, _, engine) = desk()
    defer { withExtendedLifetime(suite) {} }
    _ = await engine.arrange()
    let preview = await engine.preview()
    #expect(preview?.map == map(await engine.arrange()))
}

@Test func restartingTheCycleStartsOver() async {
    let (suite, _, engine) = desk()
    defer { withExtendedLifetime(suite) {} }
    _ = await engine.arrange()
    await engine.restartCycle()
    #expect(await engine.preview()?.map.current == 0)
}

@Test func putBackIsOfferedOnlyWithSomethingToUndo() async {
    let (suite, _, engine) = desk()
    defer { withExtendedLifetime(suite) {} }
    #expect(await engine.canPutBack == false)
    _ = await engine.arrange()
    #expect(await engine.canPutBack)
    _ = await engine.putBack()
    #expect(await engine.canPutBack == false)
}
