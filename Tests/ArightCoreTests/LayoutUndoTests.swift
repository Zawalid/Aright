import CoreGraphics
import Foundation
import Testing

@testable import ArightCore

private let editorApp = "an.editor"
private let start = CGRect(x: 10, y: 10, width: 400, height: 300)

private struct Desk {
    let suite = Suite()
    let system: FakeWindowSystem
    let launcher: FakeLauncher
    let engine: Engine

    init() {
        let system = FakeWindowSystem([raw(1, editorApp), raw(2, "other"), raw(3, "mail")], focused: 1)
        let launcher = FakeLauncher(system)
        let clock = FakeClock()
        self.system = system
        self.launcher = launcher
        engine = Engine(
            system: system, store: suite.store(), launcher: launcher, pause: { await clock.pause($0) })
    }
}

private let saved = layout(seats: [editorApp, "other"], hidesOthers: true)

@Test func undoingAnOpenPutsWindowsBackAndShowsWhatWasHidden() async {
    let desk = Desk()
    _ = await desk.engine.apply(saved)
    #expect(desk.launcher.hidden == ["mail"] && desk.system.frame(1) != start)
    #expect(await desk.engine.undoOpen() == .restored)
    #expect(desk.launcher.hidden == [] && desk.system.frame(1) == start && desk.system.frame(2) == start)
    #expect(await desk.engine.undoOpen() == .nothingToPutBack)
}

@Test func undoingAnOpenLeavesAWindowMovedByHandSince() async {
    let desk = Desk()
    _ = await desk.engine.apply(saved)
    let moved = CGRect(x: 100, y: 100, width: 300, height: 300)
    desk.system.change(1) { $0.window.frame = moved }
    _ = await desk.engine.undoOpen()
    #expect(desk.system.frame(1) == moved && desk.system.frame(2) == start && desk.launcher.hidden == [])
}

@Test func onceEverythingIsPutBackThereIsNoOpenToUndo() async {
    let desk = Desk()
    _ = await desk.engine.apply(saved)
    _ = await desk.engine.putBack()
    #expect(await desk.engine.undoOpen() == .nothingToPutBack)
}

@Test func anAutomationsOpeningIsNotThePersonsToUndo() async {
    let desk = Desk()
    _ = await desk.engine.apply(saved, record: UUID())
    #expect(await desk.engine.undoOpen() == .nothingToPutBack)
}

@Test func anAutomationEndingStillShowsWhatItHidAfterThePersonOpenedALayout() async {
    let desk = Desk()
    let automation = UUID()
    _ = await desk.engine.apply(saved, record: automation)
    _ = await desk.engine.apply(layout(seats: ["other", editorApp], hidesOthers: true))
    _ = await desk.engine.end(automation)
    #expect(desk.launcher.hidden == [])
}

@Test func boxesKeptAsAShapeAskForTheirAppsWithTheLargestForTheWindowInUse() {
    var kept = layout(
        seats: ["small", "large", nil],
        rects: [unit(0, 0, 0.25, 1), unit(0.25, 0, 0.5, 1), unit(0.75, 0, 0.25, 1)])
    kept.shows = [0: .folder("~")]
    let shape = kept.keptShape(name: "Mine", orientation: .landscape)
    #expect(shape.isValid && shape.id != kept.id && shape.name == "Mine")
    #expect(shape.rules == [.app("small", orNext: true), .inUse, .next])
    #expect(shape.partition == kept.partition)
}

@MainActor
private struct Page {
    let file = FileManager.default.temporaryDirectory.appendingPathComponent("aright-undopage-\(UUID().uuidString)")
    let model: LayoutsModel

    init(_ layouts: [Layout] = []) {
        let library = LayoutLibrary(file: file)
        for layout in layouts { _ = library.save(layout) }
        model = LayoutsModel(
            library: library, system: FakeWindowSystem([raw(1, editorApp)], focused: 1),
            preference: { _ in .either }, name: { $0 })
    }
}

@MainActor @Test func aShapeBecomesALayoutAskingForTheAppsItNames() async {
    let page = Page()
    let shape = UserShape(
        id: UUID(), name: "Coding", partition: Partition(seats: [unit(0, 0, 0.5, 1), unit(0.5, 0, 0.5, 1)]) ?? .whole,
        rules: [.inUse, .app("a.terminal", orNext: true)], inCycle: true, orientation: .landscape)
    await page.model.create(from: shape)
    let made = page.model.screen.editing
    #expect(made?.name == "Coding" && made?.seats == [nil, "a.terminal"] && made?.partition == shape.partition)
    #expect(made?.screenName == mainScreen.name && made?.id != shape.id)
    await page.model.create(from: shape)
    #expect(page.model.screen.editing?.name == "Coding 2")
}

@MainActor @Test func onlyAnOpenThatPlacedSomethingCanBeUndoneAndOnlyOnce() async {
    let saved = layout()
    let page = Page([saved])
    await page.model.noteOpened(saved.id, LayoutReport(map: nil, missing: [], tooLarge: []))
    #expect(page.model.screen.undoable == nil)
    let map = ShapeMap(entries: [], current: 0, group: 1, groups: 1, windows: [], apps: [], screen: mainScreen.id)
    await page.model.noteOpened(saved.id, LayoutReport(map: map, missing: [], tooLarge: []))
    #expect(page.model.screen.undoable == saved.id)
    await page.model.noteUndone()
    #expect(page.model.screen.undoable == nil && page.model.screen.opened[saved.id] == nil)
}
