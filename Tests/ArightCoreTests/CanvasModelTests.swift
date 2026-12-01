import CoreGraphics
import Testing

@testable import ArightCore

private let chrome = "com.google.Chrome"

@MainActor
private struct Canvas {
    let suite = Suite()
    let store: DefaultsStore
    let system: FakeWindowSystem
    let engine: Engine
    let model: CanvasModel

    init(_ extra: [RawWindow] = [], focused: UInt32? = 1, base: Bool = true) {
        let windows = (base ? [raw(1, "claude"), raw(2, chrome), raw(3, "com.apple.finder")] : []) + extra
        store = suite.store()
        system = FakeWindowSystem(windows, focused: focused)
        engine = Engine(system: system, store: store)
        model = CanvasModel(engine: engine, system: system, store: store)
    }

    var seated: [UInt32] { model.state?.seats.map(\.window.id.raw) ?? [] }
    var waiting: [UInt32] { model.state?.waiting.map(\.id.raw) ?? [] }
}

@MainActor @Test func showsWhatTheKeyWillDo() async {
    let canvas = Canvas()
    await canvas.model.refresh()
    let state = canvas.model.state
    #expect(canvas.seated == [1, 3, 2])
    #expect(state?.seats.map(\.preference) == [.either, .small, .tall])
    #expect(state?.seats.first?.frame == CGRect(x: 0, y: 0, width: 0.69, height: 1))
    #expect(state?.waiting.isEmpty == true)
    #expect(state?.map?.entries.count == 4)
    #expect(state?.mainShare == 0.69)
    #expect(state?.canPutBack == false)
    #expect(canvas.system.applyCalls.isEmpty)
}

@MainActor @Test func draggingSwapsSeats() async {
    let canvas = Canvas()
    await canvas.model.refresh()
    await canvas.model.swap(id(2), id(3))
    #expect(canvas.seated == [1, 2, 3])
    _ = await canvas.model.arrange()
    #expect(canvas.store.savedPreferences == [chrome: .small])
}

@MainActor @Test func twoDragsBothApply() async {
    let canvas = Canvas([raw(4, "d")])
    await canvas.model.refresh()
    await canvas.model.swap(id(2), id(3))
    await canvas.model.swap(id(4), id(1))
    #expect(canvas.seated.first == 4)
    #expect(canvas.seated.contains(1))
}

@MainActor @Test func aWaitingWindowCanTakeASeat() async {
    let canvas = Canvas([raw(4), raw(5)])
    await canvas.model.refresh()
    #expect(canvas.waiting == [5])
    let leaving = canvas.seated[3]
    await canvas.model.swap(id(5), id(leaving))
    #expect(canvas.seated.contains(5))
    #expect(canvas.waiting == [leaving])
}

@MainActor @Test func makeMainMovesAWindowToTheBigSeat() async {
    let canvas = Canvas()
    await canvas.model.refresh()
    await canvas.model.makeMain(id(2))
    #expect(canvas.seated.first == 2)
    _ = await canvas.model.arrange()
    #expect(canvas.store.savedPreferences.isEmpty)
}

@MainActor @Test func anEditExpiresWhenTheDesktopChanges() async {
    let canvas = Canvas()
    await canvas.model.refresh()
    await canvas.model.swap(id(2), id(3))
    canvas.system.setFocus(2)
    await canvas.model.refresh()
    #expect(canvas.seated.first == 2)
}

@MainActor @Test func pickingAShapeShowsAndKeepsIt() async {
    let canvas = Canvas()
    await canvas.model.refresh()
    _ = await canvas.model.arrange()
    guard let top = canvas.model.state?.map?.entries.first(where: { $0.shape == .builtIn(.threeTop) }) else {
        Issue.record("no top shape offered")
        return
    }
    await canvas.model.pick(top)
    #expect(canvas.model.state?.map?.current == 0)
    #expect(canvas.model.state?.map?.entries.first?.shape == .builtIn(.threeTop))
    #expect(canvas.store.preferredShape(count: 3, orientation: .landscape) == .builtIn(.threeTop))
    #expect(canvas.model.state?.mainShare == nil)
}

@MainActor @Test func mainWidthAndGapShowAtOnce() async {
    let canvas = Canvas()
    await canvas.model.refresh()
    _ = await canvas.model.arrange()
    await canvas.model.setMainShare(0.55)
    #expect(canvas.model.state?.seats.first?.frame.width == 0.55)
    #expect(canvas.model.state?.mainShare == 0.55)
    await canvas.model.setGap(99)
    #expect(canvas.model.state?.gap == 24)
}

@MainActor @Test func changingAPreferenceShows() async {
    let canvas = Canvas()
    await canvas.model.refresh()
    await canvas.model.setPreference(.small, of: id(2))
    #expect(canvas.model.state?.seats.first { $0.window.id == id(2) }?.preference == .small)
    #expect(canvas.store.savedPreferences == [chrome: .small])
}

@MainActor @Test func theChosenScreenIsArranged() async {
    let canvas = Canvas([raw(4, "d", screen: sideScreen)])
    await canvas.model.choose(screen: sideScreen.id)
    #expect(canvas.seated == [4])
    _ = await canvas.model.arrange()
    #expect(canvas.system.applyCalls.last?.keys.map(\.raw) == [4])
}

@MainActor @Test func aRemovedScreenFallsBackToTheFocusedOne() async {
    let canvas = Canvas([raw(4, "d", screen: sideScreen)])
    await canvas.model.choose(screen: sideScreen.id)
    canvas.system.setScreens([mainScreen])
    await canvas.model.refresh()
    #expect(canvas.model.state?.screen == mainScreen)
    #expect(canvas.seated.first == 1)
}

@MainActor @Test func withoutPermissionThereAreNoSeats() async {
    let canvas = Canvas()
    canvas.system.distrust()
    await canvas.model.refresh()
    #expect(canvas.model.state?.trusted == false)
    #expect(canvas.seated.isEmpty)
}

@MainActor @Test func anEmptyDesktopStillHasAScreen() async {
    let canvas = Canvas(focused: nil, base: false)
    await canvas.model.refresh()
    #expect(canvas.model.state?.screen == mainScreen)
    #expect(canvas.seated.isEmpty)
    #expect(canvas.model.state?.map == nil)
}

@MainActor @Test func draggingAClosedWindowChangesNothing() async {
    let canvas = Canvas()
    await canvas.model.refresh()
    await canvas.model.swap(id(9), id(2))
    #expect(canvas.seated == [1, 3, 2])
}

@MainActor @Test func ownWindowInFrontStillShowsThePreviousLeader() async {
    let canvas = Canvas([raw(9) { $0.isOwn = true }], focused: 9)
    canvas.system.setPrevious(2)
    await canvas.model.refresh()
    #expect(canvas.seated.first == 2)
}

@MainActor @Test func afterArrangingItShowsTheNextShape() async {
    let canvas = Canvas()
    await canvas.model.refresh()
    #expect(await canvas.model.arrange().position == Position(step: 1, count: 4))
    #expect(canvas.model.state?.map?.current == 1)
    #expect(canvas.model.state?.canPutBack == true)
    _ = await canvas.model.putBack()
    #expect(canvas.model.state?.canPutBack == false)
}

@MainActor @Test func ignoredAppsAreListedAndCanComeBack() async {
    let canvas = Canvas()
    canvas.store.setPreference(.ignore, for: chrome)
    await canvas.model.refresh()
    #expect(canvas.model.state?.ignored.map(\.id.raw) == [2])
    #expect(canvas.seated == [1, 3])
    await canvas.model.setPreference(.either, of: id(2))
    #expect(canvas.model.state?.ignored.isEmpty == true)
    #expect(canvas.seated.contains(2))
}

@MainActor @Test func ignoringAWindowSendsItToTheList() async {
    let canvas = Canvas()
    await canvas.model.refresh()
    await canvas.model.setPreference(.ignore, of: id(2))
    #expect(canvas.model.state?.ignored.map(\.id.raw) == [2])
    #expect(canvas.seated.contains(2) == false)
}

@MainActor @Test func windowsThatCannotBeArrangedAreNotListedAsIgnored() async {
    let canvas = Canvas([raw(4, chrome) { $0.isMinimized = true }])
    canvas.store.setPreference(.ignore, for: chrome)
    await canvas.model.refresh()
    #expect(canvas.model.state?.ignored.map(\.id.raw) == [2])
}
