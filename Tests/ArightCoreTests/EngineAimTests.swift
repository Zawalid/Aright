import CoreGraphics
import Testing

@testable import ArightCore

private let chrome = "com.google.Chrome"
private let finderApp = "com.apple.finder"

/// Window 1 is in use, 2 is a browser, 3 is Finder.
private struct Sight {
    let suite = Suite()
    let store: DefaultsStore
    let system: FakeWindowSystem
    let engine: Engine

    init(_ extra: [RawWindow] = [], focused: UInt32? = 1, base: Bool = true) {
        let windows = (base ? [raw(1, "claude"), raw(2, chrome), raw(3, finderApp)] : []) + extra
        store = suite.store()
        system = FakeWindowSystem(windows, focused: focused)
        engine = Engine(system: system, store: store)
    }

    func shape(_ view: AimView?) -> ShapeRef? {
        view.flatMap { $0.map.entries.indices.contains($0.map.current) ? $0.map.entries[$0.map.current].shape : nil }
    }
}

private func numbered(_ view: AimView?) -> [UInt32] { view?.ghosts.map(\.window.id.raw) ?? [] }

@Test func aimStartsWithWhatATapWouldDo() async throws {
    let sight = Sight()
    let first = try await sight.engine.beginAim().get()
    #expect(sight.shape(first) == .builtIn(.threeDefault))
    #expect(first.ghosts.map(\.number) == [1, 2, 3])
    #expect(first.ghosts.map(\.isLead) == [true, false, false])
    #expect(first.screen.id == mainScreen.id)
    await sight.engine.cancelAim()
    _ = await sight.engine.arrange()
    let again = try await sight.engine.beginAim().get()
    #expect(sight.shape(again) == .builtIn(.threeColumns))
}

@Test func steppingChangesTheShapeAndMovesNothing() async throws {
    let sight = Sight()
    let first = try await sight.engine.beginAim().get()
    let next = await sight.engine.stepAim(1)
    #expect(sight.shape(next) == .builtIn(.threeColumns))
    #expect(next?.ghosts.first?.frame != nil && next?.ghosts.map(\.frame) != first.ghosts.map(\.frame))
    #expect(sight.system.applyCalls.isEmpty)
}

@Test func steppingWrapsAndReachesLaterGroups() async throws {
    let sight = Sight([raw(4, "d"), raw(5, "e")])
    _ = try await sight.engine.beginAim().get()
    let back = await sight.engine.stepAim(-1)
    #expect(back?.map.group == 2)
    #expect(numbered(back).contains(5))
    let around = await sight.engine.stepAim(1)
    #expect(around?.map.group == 1 && around?.map.current == 0)
}

@Test func aNumberGivesThatWindowTheBigSeat() async throws {
    let sight = Sight()
    _ = try await sight.engine.beginAim().get()
    // In three columns the browser is second and Finder third.
    let columns = await sight.engine.stepAim(1)
    #expect(numbered(columns) == [1, 2, 3])
    let led = await sight.engine.leadAim(2)
    #expect(numbered(led).first == 2)
    #expect(sight.shape(led) == .builtIn(.threeColumns))
    guard case .arranged(let map)? = await sight.engine.applyAim() else {
        Issue.record("not arranged")
        return
    }
    #expect(map.windows.first == id(2))
    #expect(sight.system.focus == id(2))
    #expect(sight.system.order.first == id(2))
}

@Test func anUnknownNumberChangesNothing() async throws {
    let sight = Sight()
    let first = try await sight.engine.beginAim().get()
    let same = await sight.engine.leadAim(9)
    #expect(numbered(same) == numbered(first))
}

@Test func applyingUsesWhatIsShownAndPressAgainGoesOnFromThere() async throws {
    let sight = Sight()
    _ = try await sight.engine.beginAim().get()
    let shown = await sight.engine.stepAim(1)
    _ = await sight.engine.applyAim()
    #expect(sight.system.applyCalls.count == 1)
    #expect(shown?.ghosts.allSatisfy { sight.system.frame($0.window.id.raw) == $0.frame } == true)
    guard case .arranged(let map) = await sight.engine.arrange() else {
        Issue.record("not arranged")
        return
    }
    #expect(map.entries[map.current].shape == .builtIn(.threeMirrored))
}

@Test func cancellingLeavesTheCycleAsItWas() async throws {
    let sight = Sight()
    _ = await sight.engine.arrange()
    _ = try await sight.engine.beginAim().get()
    _ = await sight.engine.stepAim(2)
    await sight.engine.cancelAim()
    #expect(await sight.engine.applyAim() == nil)
    guard case .arranged(let map) = await sight.engine.arrange() else {
        Issue.record("not arranged")
        return
    }
    #expect(map.entries[map.current].shape == .builtIn(.threeColumns))
}

@Test func aWindowClosedWhileAimingStillAppliesTheShapeIfItCan() async throws {
    let sight = Sight([raw(4, "d")])
    _ = try await sight.engine.beginAim().get()
    _ = await sight.engine.stepAim(1)
    sight.system.setScreens([mainScreen, sideScreen])
    sight.system.change(4) { $0.isMinimized = true }
    guard case .arranged(let map)? = await sight.engine.applyAim() else {
        Issue.record("not arranged")
        return
    }
    #expect(map.windows.count == 3 && !map.windows.contains(id(4)))
}

@Test func aScreenGoneWhileAimingArrangesWhereTheWindowsNowAre() async throws {
    let sight = Sight(
        [raw(7, "d", screen: sideScreen), raw(8, "e", screen: sideScreen)], focused: 7, base: false)
    _ = try await sight.engine.beginAim().get()
    _ = await sight.engine.stepAim(1)
    sight.system.change(7) { $0.screen = mainScreen.id }
    sight.system.change(8) { $0.screen = mainScreen.id }
    sight.system.setScreens([mainScreen])
    guard case .arranged(let map)? = await sight.engine.applyAim() else {
        Issue.record("not arranged")
        return
    }
    #expect(map.screen == mainScreen.id && map.windows.count == 2)
}

@Test func aPressDuringAimEndsTheAim() async throws {
    let sight = Sight()
    _ = try await sight.engine.beginAim().get()
    _ = await sight.engine.arrange()
    #expect(await sight.engine.applyAim() == nil)
    #expect(await sight.engine.stepAim(1) == nil)
    #expect(sight.system.applyCalls.count == 1)
}

@Test func aimingSavesNoPreference() async throws {
    let sight = Sight()
    _ = try await sight.engine.beginAim().get()
    _ = await sight.engine.leadAim(2)
    _ = await sight.engine.applyAim()
    #expect(sight.store.savedPreferences.isEmpty)
}

@Test func aimSaysWhyItCannotOpen() async {
    let empty = Sight([], focused: nil, base: false)
    #expect(await empty.engine.beginAim() == .failure(.nothingToArrange))
    let locked = Sight()
    locked.system.distrust()
    #expect(await locked.engine.beginAim() == .failure(.needsPermission))
}

private func seen(_ frames: [CGRect]) -> AimView {
    let ghosts = frames.enumerated().map { index, frame in
        AimGhost(window: window(UInt32(index + 1)), frame: frame, number: index + 1, isLead: index == 0)
    }
    let map = ShapeMap(entries: [], current: 0, group: 1, groups: 1, windows: [], screen: mainScreen.id)
    return AimView(screen: mainScreen, ghosts: ghosts, map: map)
}

@Test func theKeyBarSitsAtTheBottomUnlessANameIsThere() {
    let columns = seen([CGRect(x: 0, y: 0, width: 500, height: 1000), CGRect(x: 500, y: 0, width: 500, height: 1000)])
    #expect(columns.barCentre(height: 150, width: 600) == 901)
    let rows = seen([CGRect(x: 0, y: 0, width: 1000, height: 650), CGRect(x: 0, y: 650, width: 1000, height: 350)])
    // The lower name is at 825 and the upper at 325, so the middle of the screen is free.
    #expect(rows.barCentre(height: 150, width: 600) == 500)
}

@Test func aimForgetsLearnedSizesAWindowNowGoesUnder() async throws {
    let sight = Sight()
    // Learned once, and since disproved: Finder is 400 wide now.
    sight.store.learnMinimum(CGSize(width: 600, height: 0), for: finderApp)
    let view = try await sight.engine.beginAim().get()
    #expect(sight.store.minimumSize(for: finderApp)?.width == 400)
    _ = await sight.engine.applyAim()
    #expect(view.ghosts.allSatisfy { sight.system.frame($0.window.id.raw) == $0.frame })
}
