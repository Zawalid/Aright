import CoreGraphics
import Testing

@testable import ArightCore

private let start = CGRect(x: 10, y: 10, width: 400, height: 300)

private func desk() -> (Suite, DefaultsStore, FakeWindowSystem, Engine) {
    let suite = Suite()
    let store = suite.store()
    let windows = [raw(1, "claude"), raw(2, "com.google.Chrome"), raw(3, "com.apple.finder")]
    let system = FakeWindowSystem(windows, focused: 1)
    return (suite, store, system, Engine(system: system, store: store))
}

// A window that ignored the request is not telling us its smallest size.
@Test func anIgnoredResizeTeachesNothing() async {
    let (suite, store, system, engine) = desk()
    defer { withExtendedLifetime(suite) {} }
    system.ignoreResizes(3)
    _ = await engine.arrange()
    #expect(store.minimumSize(for: "com.apple.finder") == nil)
}

// An app that applies its new size a moment late is read again before anything is learned.
@Test func aLateResizeTeachesNothing() async {
    let (suite, store, system, engine) = desk()
    defer { withExtendedLifetime(suite) {} }
    system.answerLate(3, with: CGSize(width: 600, height: 600))
    _ = await engine.arrange()
    #expect(store.minimumSize(for: "com.apple.finder") == nil)
}

@Test func nearlyTheWholeScreenIsNotLearned() async {
    let (suite, store, system, engine) = desk()
    defer { withExtendedLifetime(suite) {} }
    system.setMinimum(CGSize(width: 900, height: 500), 3)
    _ = await engine.arrange()
    #expect(store.minimumSize(for: "com.apple.finder") == CGSize(width: 0, height: 500))
}

@Test func aSmallerWindowSeenLaterLowersTheLearnedSize() async {
    let (suite, store, system, engine) = desk()
    defer { withExtendedLifetime(suite) {} }
    store.learnMinimum(CGSize(width: 700, height: 600), for: "com.apple.finder")
    system.change(3) { $0.window.frame.size = CGSize(width: 320, height: 800) }
    _ = await engine.arrange()
    #expect(store.minimumSize(for: "com.apple.finder") == CGSize(width: 320, height: 600))
}

@Test func aSlowWindowKeepsItsPutBack() async {
    let (suite, _, system, engine) = desk()
    defer { withExtendedLifetime(suite) {} }
    _ = await engine.arrange()
    system.staySilentOnce(2)
    _ = await engine.arrange()
    _ = await engine.arrange()
    #expect(await engine.putBack() == .restored)
    #expect(system.frame(2) == start)
}

@Test func aWindowSilentOnTheFirstPressCanStillBePutBack() async {
    let (suite, _, system, engine) = desk()
    defer { withExtendedLifetime(suite) {} }
    system.staySilentOnce(2, afterMoving: true)
    _ = await engine.arrange()
    _ = await engine.putBack()
    #expect(system.frame(2) == start)
}

// A change made while windows are moving must not be overwritten by the press that is under way.
@Test func restartingDuringAPressIsNotLost() async {
    let (suite, _, system, engine) = desk()
    defer { withExtendedLifetime(suite) {} }
    system.slow(.milliseconds(40))
    async let press = engine.arrange()
    try? await Task.sleep(for: .milliseconds(10))
    await engine.restartCycle()
    _ = await press
    #expect(await engine.preview()?.map.current == 0)
}

@MainActor @Test func arrangingAfterTheShownScreenLeftActsOnTheFocusedOne() async {
    let suite = Suite()
    defer { withExtendedLifetime(suite) {} }
    let store = suite.store()
    let system = FakeWindowSystem([raw(1, "a"), raw(4, "d", screen: sideScreen)], focused: 1)
    let engine = Engine(system: system, store: store)
    let model = CanvasModel(engine: engine, system: system, store: store)
    await model.choose(screen: sideScreen.id)
    system.setScreens([mainScreen])
    #expect(await model.arrange().position != nil)
}
