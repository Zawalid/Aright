import CoreGraphics
import Foundation
import Testing

@testable import ArightCore

private let chrome = "com.google.Chrome"
private let finderApp = "com.apple.finder"

private struct Shapes: ShapeProviding {
    var shapes: [UserShape]
}

private let halves = [unit(0, 0, 0.5, 1), unit(0.5, 0, 0.5, 1)]
private let wideAndNarrow = [unit(0, 0, 0.8, 1), unit(0.8, 0, 0.2, 1)]

/// Window 1 is in use, 2 is a browser, 3 is Finder.
private struct Room {
    let suite = Suite()
    let store: DefaultsStore
    let system: FakeWindowSystem
    let engine: Engine

    init(_ shapes: [UserShape], windows: [RawWindow]? = nil) {
        store = suite.store()
        system = FakeWindowSystem(windows ?? [raw(1, "claude"), raw(2, chrome), raw(3, finderApp)], focused: 1)
        engine = Engine(system: system, store: store, shapes: Shapes(shapes: shapes))
    }

    func prefer(_ shape: UserShape, count: Int = 3) {
        store.setPreferredShape(.user(shape.id), count: count, orientation: .landscape)
    }
}

private func apart(_ frames: [CGRect]) -> Bool {
    frames.enumerated().allSatisfy { index, frame in
        frames.dropFirst(index + 1).allSatisfy {
            let shared = frame.intersection($0)
            return shared.isNull || shared.isEmpty
        }
    }
}

@Test func aPersonsShapeComesAfterTheBuiltInOnes() async throws {
    let mine = userShape([.inUse, .next], seats: halves)
    let preview = try #require(await Room([mine]).engine.preview())
    #expect(
        preview.map.entries.map(\.shape) == [
            .builtIn(.threeDefault), .builtIn(.threeColumns), .builtIn(.threeMirrored), .builtIn(.threeTop),
            .user(mine.id),
        ])
    #expect(preview.map.entries.last?.name == "Desk")
}

@Test func aShapeOutOfTheCycleOrTheWrongWayUpIsSkipped() async throws {
    let off = userShape([.inUse, .next], seats: halves, inCycle: false)
    let upright = userShape([.inUse, .next], seats: halves, orientation: .portrait)
    let preview = try #require(await Room([off, upright]).engine.preview())
    #expect(preview.map.entries.count == 4)
}

@Test func aPickedShapeStartsTheCycle() async throws {
    let mine = userShape([.inUse, .next], seats: halves)
    let room = Room([mine])
    room.prefer(mine)
    let preview = try #require(await room.engine.preview())
    #expect(preview.map.current == 0)
    #expect(preview.map.entries.first?.shape == .user(mine.id))
    #expect(preview.map.entries.count == 5)
    #expect(preview.arrangement.waiting == [id(3)])
}

@Test func aDeletedPreferredShapeIsIgnored() async throws {
    let room = Room([])
    room.store.setPreferredShape(.user(UUID()), count: 3, orientation: .landscape)
    let preview = try #require(await room.engine.preview())
    #expect(preview.map.entries.first?.shape == .builtIn(.threeDefault))
}

@Test func theWindowInUseLeadsWhateverItsSeatNumber() async throws {
    let mine = userShape([.next, .inUse], seats: halves)
    let room = Room([mine])
    room.prefer(mine)
    let preview = try #require(await room.engine.preview())
    #expect(preview.arrangement.placements.map(\.window) == [id(1), id(2)])
    #expect(preview.map.entries[0].windows == [id(1), id(2)])
    #expect(preview.map.entries[0].seats == [halves[1], halves[0]])
    _ = await room.engine.arrange()
    #expect(room.system.focus == id(1))
}

@Test func emptySeatsAreDrawnAfterTheFilledOnes() async throws {
    let mine = userShape([.empty, .inUse], seats: halves)
    let room = Room([mine])
    room.prefer(mine)
    let entry = try #require(await room.engine.preview()?.map.entries.first)
    #expect(entry.seats == [halves[1], halves[0]])
    #expect(entry.windows == [id(1)])
}

@Test func aShapeThatCannotFitIsSkippedAndNothingOverlaps() async throws {
    let mine = userShape([.inUse, .next], seats: halves)
    let room = Room([mine])
    room.prefer(mine)
    room.store.learnMinimum(CGSize(width: 600, height: 0), for: "claude")
    room.store.learnMinimum(CGSize(width: 600, height: 0), for: chrome)
    let preview = try #require(await room.engine.preview())
    #expect(!preview.map.entries.contains { $0.shape == .user(mine.id) })
    _ = await room.engine.arrange()
    #expect(apart(room.system.applyCalls.last.map { Array($0.values) } ?? []))
}

@Test func windowsRefusingDuringThePressMoveOnToTheNextShape() async throws {
    let mine = userShape([.inUse, .app(chrome, orNext: false)], seats: wideAndNarrow)
    let room = Room([mine])
    room.prefer(mine)
    room.store.learnMinimum(CGSize(width: 500, height: 0), for: "claude")
    room.system.setMinimum(CGSize(width: 600, height: 0), 2)
    let outcome = await room.engine.arrange()
    guard case .arranged(let map) = outcome else {
        Issue.record("not arranged: \(outcome)")
        return
    }
    #expect(map.entries[map.current].shape != .user(mine.id))
    #expect(room.system.applyCalls.count == 2)
    let seated = map.windows.compactMap { room.system.frame($0.raw) }
    #expect(seated.count == map.windows.count)
    #expect(apart(seated))
}

@Test func windowsPerScreenDoesNotLimitAPersonsShape() async throws {
    let columns = (0..<5).map { unit(CGFloat($0) * 0.2, 0, 0.2, 1) }
    let mine = userShape([.inUse, .next, .next, .next, .next], seats: columns)
    let room = Room([mine], windows: (1...5).map { raw(UInt32($0), "app\($0)") })
    room.store.windowsPerScreen = 3
    room.prefer(mine, count: 3)
    let preview = try #require(await room.engine.preview())
    #expect(preview.arrangement.placements.count == 5)
    #expect(preview.map.groups == 2)
}

@Test @MainActor func draggingOnAPersonsShapeSavesNoPreference() async {
    let mine = userShape(
        [.inUse, .next, .next], seats: [unit(0, 0, 0.6, 1), unit(0.6, 0, 0.4, 0.2), unit(0.6, 0.2, 0.4, 0.8)])
    let room = Room([mine])
    room.prefer(mine)
    let model = CanvasModel(engine: room.engine, system: room.system, store: room.store)
    await model.refresh()
    // Finder likes small and the browser tall, so they start in the other order.
    #expect(model.state?.seats.map(\.window.id) == [id(1), id(3), id(2)])
    await model.swap(id(2), id(3))
    #expect(model.state?.seats.map(\.window.id) == [id(1), id(2), id(3)])
    #expect(model.state?.map?.entries[model.state?.map?.current ?? 0].shape == .user(mine.id))
    _ = await model.arrange()
    #expect(room.store.savedPreferences.isEmpty)
}

@Test @MainActor func theStripListsBuiltInsThenThePersonsShapes() async throws {
    let first = userShape([.inUse, .next], seats: halves)
    let second = userShape([.next, .inUse], seats: wideAndNarrow)
    let room = Room([first, second])
    room.prefer(second)
    let model = CanvasModel(engine: room.engine, system: room.system, store: room.store)
    await model.refresh()
    let state = try #require(model.state)
    let map = try #require(state.map)
    #expect(
        Desk.strip(state).map { map.entries[$0].shape } == [
            .builtIn(.threeDefault), .builtIn(.threeColumns), .builtIn(.threeMirrored), .builtIn(.threeTop),
            .user(first.id), .user(second.id),
        ])
}

@Test func arrangingWithAShapeStartsTheCycleAtIt() async {
    let mine = userShape([.inUse, .next], seats: halves, inCycle: false)
    let room = Room([mine])
    guard case .arranged(let map) = await room.engine.arrange(shape: mine.id) else {
        Issue.record("not arranged")
        return
    }
    #expect(map.entries[map.current].shape == .user(mine.id))
    #expect(room.system.applyCalls.count == 1)
    #expect(room.store.preferredShape(count: 3, orientation: .landscape) == nil)
}

@Test func aShapeThatCannotFitSaysSoAndMovesNothing() async {
    let mine = userShape([.inUse, .next], seats: halves)
    let room = Room([mine])
    // Wider than the sizes learned, or the press would take the learned sizes for wrong.
    room.system.change(1) { $0.window.frame.size.width = 700 }
    room.system.change(2) { $0.window.frame.size.width = 700 }
    room.store.learnMinimum(CGSize(width: 600, height: 0), for: "claude")
    room.store.learnMinimum(CGSize(width: 600, height: 0), for: chrome)
    let refused = await room.engine.arrange(shape: mine.id)
    guard case .doesNotFit(let reason?) = refused, case .windowTooBig(_, let needs, _) = reason else {
        Issue.record("expected a window that is too big, got \(refused)")
        return
    }
    #expect(needs.width == 600)
    // A shape that is gone has no reason to give.
    #expect(await room.engine.arrange(shape: UUID()) == .doesNotFit(nil))
    #expect(room.system.applyCalls.isEmpty)
    #expect(Messages.text(for: .doesNotFit(nil)) == "These windows do not fit this shape")
}

@Test func windowsTheShapeLeftOutAreSeatedWhenThePressMovesOn() async {
    let thirds = [unit(0, 0, 0.6, 1), unit(0.6, 0, 0.2, 1), unit(0.8, 0, 0.2, 1)]
    let mine = userShape([.inUse, .app(chrome, orNext: false), .empty], seats: thirds)
    let room = Room([mine], windows: [raw(1, "claude"), raw(3, finderApp), raw(4, "d"), raw(2, chrome)])
    // The browser is the least recent, so the built in shapes can leave it out and keep the others.
    room.prefer(mine, count: 4)
    room.store.learnMinimum(CGSize(width: 350, height: 0), for: "claude")
    room.system.change(1) { $0.window.frame.size.width = 700 }
    room.system.setMinimum(CGSize(width: 700, height: 0), 2)
    let outcome = await room.engine.arrange()
    guard case .arranged(let map) = outcome else {
        Issue.record("not arranged: \(outcome)")
        return
    }
    #expect(map.entries[map.current].shape != .user(mine.id))
    #expect(map.windows.count > 2)
    let asked = room.system.applyCalls.last ?? [:]
    #expect(map.windows.allSatisfy { asked[$0] != nil })
    #expect(apart(map.windows.compactMap { room.system.frame($0.raw) }))
}

@Test func aShapeKeptToOneScreenIsOfferedOnlyThere() async throws {
    var here = userShape([.inUse, .next], seats: halves)
    here.screenName = mainScreen.name
    var elsewhere = userShape([.inUse, .next], seats: wideAndNarrow)
    elsewhere.screenName = "Studio Display"
    let preview = try #require(await Room([here, elsewhere]).engine.preview())
    #expect(preview.map.entries.compactMap(\.shape.userID) == [here.id])
}

// MARK: The person's shapes that cannot be used now

private let thirds = [unit(0, 0, 1.0 / 3, 1), unit(1.0 / 3, 0, 1.0 / 3, 1), unit(2.0 / 3, 0, 1.0 / 3, 1)]
private let quarters = [unit(0, 0, 0.5, 0.5), unit(0.5, 0, 0.5, 0.5), unit(0, 0.5, 0.5, 0.5), unit(0.5, 0.5, 0.5, 0.5)]

@Test func aShapeNeedingMoreWindowsThanAreOpenSaysSo() async throws {
    let mine = userShape([.inUse, .next, .next, .next], seats: quarters)
    let preview = try #require(await Room([mine]).engine.preview())
    #expect(preview.map.entries.allSatisfy { $0.shape != .user(mine.id) })
    #expect(preview.map.unavailable.map(\.id) == [mine.id])
    #expect(preview.map.unavailable.first?.reason == .needsWindows(needed: 4, open: 3))
    #expect(preview.map.unavailable.first?.seats == quarters)
}

@Test func aShapeThatTheWindowsCannotFitNamesTheWindowThatIsTooBig() async throws {
    let mine = userShape([.inUse, .next, .next], seats: thirds)
    let room = Room([mine])
    room.store.learnMinimum(CGSize(width: 700, height: 400), for: chrome)
    room.store.learnMinimum(CGSize(width: 600, height: 400), for: finderApp)
    let preview = try #require(await room.engine.preview())
    #expect(preview.map.entries.allSatisfy { $0.shape != .user(mine.id) })
    guard case .windowTooBig(let app, let needs, let has)? = preview.map.unavailable.first?.reason else {
        Issue.record("expected a window too big, got \(String(describing: preview.map.unavailable.first?.reason))")
        return
    }
    #expect(app == chrome)
    #expect(needs == CGSize(width: 700, height: 400))
    #expect(abs(has.width - 333) < 20 && has.height > 900)
}

@Test func aShapeForTheOtherKindOfScreenOrAnotherScreenSaysSo() async throws {
    let upright = userShape([.inUse, .next], seats: halves, orientation: .portrait)
    var elsewhere = userShape([.inUse, .next], seats: halves)
    elsewhere.screenName = "Side"
    let preview = try #require(await Room([upright, elsewhere]).engine.preview())
    #expect(preview.map.unavailable.map(\.reason) == [.otherOrientation(.portrait), .onlyOnScreen("Side")])
}

@Test func aShapeLeftOutOfThePressesIsListedAsLeftOut() async throws {
    let off = userShape([.inUse, .next], seats: halves, inCycle: false)
    let preview = try #require(await Room([off]).engine.preview())
    #expect(preview.map.unavailable.map(\.reason) == [.leftOut])
}

@Test func aShapeThatComesOutLikeAnEarlierOneSaysSo() async throws {
    let first = userShape([.inUse, .next], seats: halves)
    let second = userShape([.inUse, .next], seats: halves)
    let preview = try #require(await Room([first, second]).engine.preview())
    #expect(preview.map.entries.filter { $0.shape == .user(first.id) }.count == 1)
    #expect(preview.map.unavailable.map(\.id) == [second.id])
    #expect(preview.map.unavailable.first?.reason == .sameAsAnother)
}

@Test func aShapeThatIsShownIsNotAlsoListedAsUnavailable() async throws {
    let mine = userShape([.inUse, .next], seats: halves)
    let preview = try #require(await Room([mine]).engine.preview())
    #expect(preview.map.entries.contains { $0.shape == .user(mine.id) })
    #expect(preview.map.unavailable.isEmpty)
}

@Test func theUnavailableShapesKeepTheOrderTheyWereMade() async throws {
    let a = userShape([.inUse, .next, .next, .next], seats: quarters)
    let b = userShape([.inUse, .next], seats: halves, orientation: .portrait)
    let c = userShape([.inUse, .next], seats: halves, inCycle: false)
    let preview = try #require(await Room([a, b, c]).engine.preview())
    #expect(preview.map.unavailable.map(\.id) == [a.id, b.id, c.id])
    #expect(preview.map.unavailable.map(\.made) == [0, 1, 2])
}
