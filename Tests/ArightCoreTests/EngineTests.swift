import CoreGraphics
import Testing

@testable import ArightCore

private let chrome = "com.google.Chrome"
private let finderApp = "com.apple.finder"

/// Window 1 is in use, 2 is a browser, 3 is Finder, as in the reference case.
private struct Desk {
    let suite = Suite()
    let store: DefaultsStore
    let system: FakeWindowSystem
    let engine: Engine

    init(extra: [RawWindow] = [], focused: UInt32? = 1) {
        let windows = [raw(1, "claude"), raw(2, chrome), raw(3, finderApp)] + extra
        store = suite.store()
        system = FakeWindowSystem(windows, focused: focused)
        engine = Engine(system: system, store: store)
    }

    /// The preview with two windows swapped, as the canvas would make it.
    func edit(swapping a: UInt32, _ b: UInt32, focused: UInt32 = 1) async -> PendingEdit? {
        guard let preview = await engine.preview() else { return nil }
        let candidates = preview.candidates
        let arrangement = preview.arrangement
        var edited = arrangement
        edited.placements = arrangement.placements.map { placement in
            var placement = placement
            if placement.window == id(a) {
                placement.window = id(b)
            } else if placement.window == id(b) {
                placement.window = id(a)
            }
            return placement
        }
        return PendingEdit(
            arrangement: edited, dragged: [id(a)], screen: candidates.screen.id,
            candidates: Set(candidates.ordered.map(\.id)), focused: id(focused))
    }
}

private let start = CGRect(x: 10, y: 10, width: 400, height: 300)
private let big = CGRect(x: 4, y: 4, width: 684, height: 992)
private let top = CGRect(x: 692, y: 4, width: 304, height: 294)
private let bottom = CGRect(x: 692, y: 302, width: 304, height: 694)

@Test func needsPermission() async {
    let desk = Desk()
    desk.system.distrust()
    #expect(await desk.engine.arrange() == .needsPermission)
    #expect(await desk.engine.putBack() == .needsPermission)
    #expect(await desk.engine.preview() == nil)
    #expect(desk.system.applyCalls.isEmpty)
}

@Test func nothing() async {
    let suite = Suite()
    let system = FakeWindowSystem([], focused: nil)
    let engine = Engine(system: system, store: suite.store())
    #expect(await engine.arrange() == .nothingToArrange)
    #expect(system.applyCalls.isEmpty)
}

@Test func firstPressReference() async {
    let desk = Desk()
    #expect(await desk.engine.arrange().position == Position(step: 1, count: 4))
    #expect(desk.system.frame(1) == big)
    #expect(desk.system.frame(3) == top)
    #expect(desk.system.frame(2) == bottom)
    #expect(desk.system.focus == id(1))
    #expect(desk.system.order.first == id(1))
}

@Test func secondPressNextShape() async {
    let desk = Desk()
    _ = await desk.engine.arrange()
    #expect(await desk.engine.arrange().position == Position(step: 2, count: 4))
    desk.system.change(2) { $0.window.frame.origin.x += 50 }
    #expect(await desk.engine.arrange().position == Position(step: 1, count: 4))
}

@Test func waitingUntouched() async {
    let desk = Desk(extra: [raw(4), raw(5), raw(6)])
    #expect(await desk.engine.arrange().position == Position(step: 1, count: 4))
    #expect(Set(desk.system.applyCalls.flatMap(\.keys)) == [id(1), id(2), id(3), id(4)])
    #expect(desk.system.frame(5) == start)
}

@Test func putBackAfterCycling() async {
    let desk = Desk(extra: [raw(4), raw(5)])
    for _ in 0..<5 { _ = await desk.engine.arrange() }
    #expect(desk.system.frame(5) != start)
    #expect(await desk.engine.putBack() == .restored)
    for number: UInt32 in 1...5 { #expect(desk.system.frame(number) == start, "window \(number)") }
    #expect(desk.system.order == [id(1), id(2), id(3), id(4), id(5)])
    #expect(await desk.engine.putBack() == .nothingToPutBack)
}

@Test func putBackSkipsMinimized() async {
    let desk = Desk()
    _ = await desk.engine.arrange()
    desk.system.change(2) { $0.isMinimized = true }
    #expect(await desk.engine.putBack() == .restored)
    #expect(desk.system.frame(2) == bottom)
    #expect(desk.system.frame(3) == start)
}

@Test func refusalReplansOnce() async {
    let desk = Desk()
    desk.system.setMinimum(CGSize(width: 0, height: 500), 3)
    _ = await desk.engine.arrange()
    #expect(desk.system.applyCalls.count == 2)
    #expect(desk.store.minimumSize(for: finderApp) == CGSize(width: 0, height: 500))
    #expect(desk.system.frame(3) == CGRect(x: 692, y: 4, width: 304, height: 500))
    #expect(desk.system.frame(2) == CGRect(x: 692, y: 508, width: 304, height: 488))
}

@Test func refusalSecondPressNoJump() async {
    let desk = Desk()
    desk.system.setMinimum(CGSize(width: 0, height: 500), 3)
    _ = await desk.engine.arrange()
    #expect(await desk.engine.arrange().position == Position(step: 2, count: 4))
    #expect(desk.system.applyCalls.count == 3)
    desk.system.change(2) { $0.window.frame.origin.x += 50 }
    _ = await desk.engine.arrange()
    #expect(desk.system.applyCalls.count == 4)
}

@Test func droppedWindowReturnsToItsOldPlace() async {
    let desk = Desk()
    desk.system.setMinimum(CGSize(width: 800, height: 0), 3)
    _ = await desk.engine.arrange()
    #expect(desk.system.frame(3)?.origin == start.origin)
    #expect(desk.system.frame(2)?.width == 304)
}

@Test func windowGoneMidApply() async {
    let desk = Desk()
    desk.system.vanishOnMove(2)
    #expect(await desk.engine.arrange().position == Position(step: 1, count: 4))
    #expect(desk.system.frame(1) == big)
    #expect(await desk.engine.putBack() == .restored)
    #expect(Set(desk.system.applyCalls.last?.keys.map { $0 } ?? []) == [id(1), id(3)])
}

@Test func rapidPresses() async {
    let desk = Desk()
    desk.system.slow(.milliseconds(30))
    let engine = desk.engine
    async let first = engine.arrange()
    async let second = engine.arrange()
    async let third = engine.arrange()
    let outcomes = await [first, second, third]
    for step in 1...3 { #expect(outcomes.map(\.position).contains(Position(step: step, count: 4))) }
    #expect(await desk.engine.putBack() == .restored)
    for number: UInt32 in 1...3 { #expect(desk.system.frame(number) == start) }
}

@Test func previewMatchesApply() async {
    let desk = Desk()
    let first = await desk.engine.preview()
    #expect(desk.system.applyCalls.isEmpty)
    _ = await desk.engine.arrange()
    let planned = Dictionary(uniqueKeysWithValues: first?.arrangement.placements.map { ($0.window, $0.frame) } ?? [])
    #expect(desk.system.applyCalls.first == planned)
    let next = await desk.engine.preview()
    _ = await desk.engine.arrange()
    let after = Dictionary(uniqueKeysWithValues: next?.arrangement.placements.map { ($0.window, $0.frame) } ?? [])
    #expect(desk.system.applyCalls.last == after)
}

@Test func pendingEditApplied() async {
    let desk = Desk()
    await desk.engine.setPending(await desk.edit(swapping: 2, 3))
    #expect(await desk.engine.arrange().position == Position(step: 1, count: 4))
    #expect(desk.system.frame(2) == top)
    #expect(desk.system.frame(3) == bottom)
    #expect(desk.store.savedPreferences == [chrome: .small])
    #expect(await desk.engine.arrange().position == Position(step: 2, count: 4))
}

@Test func pendingEditIntoTheBigSeat() async {
    let desk = Desk()
    await desk.engine.setPending(await desk.edit(swapping: 2, 1))
    _ = await desk.engine.arrange()
    #expect(desk.system.frame(2) == big)
    #expect(desk.system.focus == id(2))
    #expect(desk.store.savedPreferences.isEmpty)
    #expect(await desk.engine.arrange().position == Position(step: 2, count: 4))
    #expect(desk.system.frame(2)?.width == 494)
}

@Test func pendingEditKeepsItsSeatsWhenAWindowRefuses() async {
    let desk = Desk()
    desk.system.setMinimum(CGSize(width: 0, height: 400), 2)
    await desk.engine.setPending(await desk.edit(swapping: 2, 3))
    _ = await desk.engine.arrange()
    #expect(desk.system.frame(2) == CGRect(x: 692, y: 4, width: 304, height: 400))
    #expect(desk.system.frame(3)?.minY == 408)
}

@Test func pendingTiedSeats() async {
    let desk = Desk()
    desk.store.setPreferredShape(.builtIn(.threeTop), count: 3, orientation: .landscape)
    await desk.engine.setPending(await desk.edit(swapping: 2, 3))
    _ = await desk.engine.arrange()
    #expect(desk.store.savedPreferences.isEmpty)
}

@Test func pendingStale() async {
    let desk = Desk()
    await desk.engine.setPending(await desk.edit(swapping: 2, 3))
    desk.system.setFocus(2)
    _ = await desk.engine.arrange()
    #expect(desk.system.frame(2) == big)
    #expect(desk.store.savedPreferences.isEmpty)
    desk.system.setFocus(1)
    _ = await desk.engine.arrange()
    #expect(desk.system.frame(3) == top)
}

@Test func shapeChoiceLeads() async {
    let desk = Desk()
    desk.store.setPreferredShape(.builtIn(.threeTop), count: 3, orientation: .landscape)
    _ = await desk.engine.arrange()
    #expect(desk.system.frame(1)?.width == 992)
}

@Test func uncountedFocusIsNotStolen() async {
    let dialog = raw(9) { $0.isStandard = false }
    let desk = Desk(extra: [dialog], focused: 9)
    _ = await desk.engine.arrange()
    #expect(desk.system.focus == id(9))
    #expect(desk.system.frame(9) == start)
}

@Test func sixPerScreenSeatsSixWindows() async {
    let suite = Suite()
    let store = suite.store()
    store.windowsPerScreen = 6
    let system = FakeWindowSystem((1...6).map { raw(UInt32($0), "app\($0)") }, focused: 1)
    let engine = Engine(system: system, store: store)
    let preview = await engine.preview()
    #expect(preview?.arrangement.placements.count == 6)
    #expect(preview?.arrangement.waiting.isEmpty == true)
}

@Test func aPressSaysHowLongItsPartsTook() async {
    let desk = Desk()
    _ = await desk.engine.arrange()
    let plain = await desk.engine.lastTiming.map(\.part)
    #expect(plain == [.read, .move, .raise])
    desk.system.setMinimum(CGSize(width: 600, height: 100), 3)
    _ = await desk.engine.arrange()
    #expect(await desk.engine.lastTiming.map(\.part) == [.read, .move, .check, .correct, .raise])
}

@Test func aCorrectingMoveDoesNotGlide() async {
    let desk = Desk()
    desk.system.setMinimum(CGSize(width: 600, height: 100), 3)
    _ = await desk.engine.arrange()
    #expect(desk.system.glides == [true, false])
}

/// An app may still be applying a correction when it answers. What it says then must not be taken for where it is.
@Test func aStaleAnswerToACorrectionDoesNotSpoilPutBack() async {
    let desk = Desk()
    desk.system.setMinimum(CGSize(width: 600, height: 100), 3)
    desk.system.answerStale(1, onMove: 2)
    _ = await desk.engine.arrange()
    _ = await desk.engine.arrange()
    _ = await desk.engine.putBack()
    #expect(desk.system.frame(1) == start)
}

@Test func arrangingSendsAnAppToItsScreenAndPutBackReturnsIt() async {
    let desk = Desk(extra: [raw(4, "chat", screen: sideScreen)])
    desk.store.setHomeScreen("Built-in", for: "chat")
    _ = await desk.engine.arrange()
    let moved = await desk.system.frames(of: [id(4)])[id(4)]
    #expect(moved.map { mainScreen.frame.contains($0) } == true)
    #expect(await desk.engine.putBack() == .restored)
    #expect(await desk.system.frames(of: [id(4)])[id(4)] == start)
}
