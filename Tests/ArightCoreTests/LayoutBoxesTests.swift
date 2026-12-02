import CoreGraphics
import Foundation
import Testing

@testable import ArightCore

private let editorApp = "an.editor"
private let terminalApp = "com.apple.Terminal"
private let leftBox = CGRect(x: 4, y: 4, width: 494, height: 992)
private let rightBox = CGRect(x: 502, y: 4, width: 494, height: 992)

/// Two folders and a file that are really there.
private final class Project {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent("aright-boxes-\(UUID().uuidString)")
    var site: OpenItem { .folder(url.appendingPathComponent("site").path) }
    var api: OpenItem { .folder(url.appendingPathComponent("api").path) }
    var notes: OpenItem { .file(url.appendingPathComponent("notes.txt").path) }

    init() {
        for name in ["site", "api"] {
            try? FileManager.default.createDirectory(
                at: url.appendingPathComponent(name), withIntermediateDirectories: true)
        }
        try? Data("a".utf8).write(to: url.appendingPathComponent("notes.txt"))
    }

    deinit { try? FileManager.default.removeItem(at: url) }
}

private func titled(_ number: UInt32, _ title: String, app: String = editorApp) -> RawWindow {
    raw(number, app) {
        $0.window = ManagedWindow(id: id(number), bundleID: app, appName: app, title: title, frame: $0.window.frame)
    }
}

private func boxes(_ shows: [Int: OpenItem], seats: [String?] = [editorApp, editorApp]) -> Layout {
    var saved = layout(seats: seats)
    saved.shows = shows
    return saved
}

private struct Desk {
    let suite = Suite()
    let system: FakeWindowSystem
    let launcher: FakeLauncher
    let clock = FakeClock()
    let engine: Engine

    init(_ windows: [RawWindow]) {
        let system = FakeWindowSystem(windows, focused: windows.first?.window.id.raw)
        let launcher = FakeLauncher(system)
        let clock = self.clock
        self.system = system
        self.launcher = launcher
        engine = Engine(
            system: system, store: suite.store(), launcher: launcher, pause: { await clock.pause($0) })
    }
}

private func report(_ outcome: Outcome) -> LayoutReport? {
    if case .laidOut(let report) = outcome { report } else { nil }
}

@Test func eachWindowGoesToTheBoxThatAsksForWhatItShows() async {
    let project = Project()
    let desk = Desk([titled(1, "main.swift - api"), titled(2, "site")])
    _ = await desk.engine.apply(boxes([0: project.site, 1: project.api]))
    #expect(desk.system.frame(2) == leftBox && desk.system.frame(1) == rightBox)
    #expect(desk.launcher.shown.isEmpty && desk.launcher.opened.isEmpty)
}

@Test func whatABoxShowsIsOpenedWithItsAppAndItsWindowWaitedFor() async {
    let project = Project()
    let desk = Desk([titled(1, "api")])
    let system = desk.system
    desk.clock.at(8) { system.add(titled(3, "site")) }
    let result = report(await desk.engine.apply(boxes([0: project.site, 1: project.api])))
    #expect(desk.launcher.shown == [Shown(app: editorApp, item: project.site)])
    #expect(desk.system.frame(3) == leftBox && desk.system.frame(1) == rightBox)
    #expect(result?.missing == [])
}

@Test func anAppOpenedByItsBoxIsNotAlsoOpenedOnItsOwn() async {
    let project = Project()
    let desk = Desk([titled(2, "x", app: "other")])
    let system = desk.system
    desk.clock.at(3) { system.add(titled(1, "site")) }
    _ = await desk.engine.apply(boxes([0: project.site], seats: [editorApp, "other"]))
    #expect(desk.launcher.shown.count == 1 && desk.launcher.opened.isEmpty)
    #expect(desk.system.frame(1) == leftBox)
}

@Test func aPageThatOpensInTheSameWindowIsNotWaitedForLong() async throws {
    let desk = Desk([titled(1, "Inbox"), titled(2, "x", app: "other")])
    let page = OpenItem.web(try #require(URL(string: "https://example.com")))
    let result = report(await desk.engine.apply(boxes([0: page], seats: [editorApp, "other"])))
    #expect(desk.clock.elapsed < .seconds(10) && desk.system.frame(1) == leftBox)
    #expect(result?.missing == [])
}

@Test func aNameInsideALongerOneIsNotAMatch() {
    let project = Project()
    #expect(LayoutRunner.isShowing(window(1), project.api) == false)
    #expect(LayoutRunner.isShowing(titled(1, "api-old").window, project.api) == false)
    #expect(LayoutRunner.isShowing(titled(1, "apis").window, project.api) == false)
    #expect(LayoutRunner.isShowing(titled(1, "main.go - API").window, project.api))
    #expect(LayoutRunner.isShowing(titled(1, "notes.txt").window, project.notes))
}

@Test func aFileInABoxWaitsToBeAllowedAndTheAppStillOpens() async {
    let project = Project()
    let desk = Desk([titled(2, "x", app: "other")])
    let system = desk.system
    desk.clock.at(2) { system.add(titled(1, "welcome")) }
    let result = report(await desk.engine.apply(boxes([0: project.notes], seats: [editorApp, "other"])))
    #expect(desk.launcher.shown.isEmpty && desk.launcher.opened == [.app(editorApp)])
    #expect(result?.waiting == [project.notes])
}

@Test func onlyThingsToShowGoInABoxAndNoFileGoesToAnAppThatRunsIt() {
    let project = Project()
    #expect(ItemCheck.mayShow(project.site, in: terminalApp))
    #expect(ItemCheck.mayShow(project.notes, in: editorApp))
    #expect(!ItemCheck.mayShow(project.notes, in: terminalApp))
    #expect(!ItemCheck.mayShow(.command("ls"), in: terminalApp))
    #expect(!ItemCheck.mayShow(.app("a"), in: editorApp))
    var wrong = boxes([0: .command("ls")])
    #expect(!wrong.isValid)
    wrong.shows = [5: project.site]
    #expect(!wrong.isValid)
    wrong = boxes([1: project.site], seats: [editorApp, nil])
    #expect(!wrong.isValid)
}

@Test func whatBoxesShowIsSavedSharedAndAskedForAgain() throws {
    let project = Project()
    var saved = boxes([0: project.notes, 1: project.site])
    saved.approved = [project.notes]
    let file = project.url.appendingPathComponent("layouts.json")
    let shared = project.url.appendingPathComponent("shared.json")
    let library = LayoutLibrary(file: file)
    #expect(library.save(saved))
    #expect(LayoutLibrary(file: file).layouts.first?.shows == saved.shows)
    #expect(library.export(to: shared))
    let plan = try library.reading(shared).get()
    #expect(plan.asking == [project.notes])
    #expect(plan.layouts.first?.waiting == [project.notes])
    #expect(library.accept(plan, allowing: true))
    #expect(library.layouts.last?.waiting == [])
}

@Test func theForecastCountsWhatBoxesWouldOpen() {
    let project = Project()
    let saved = boxes([0: project.site, 1: project.api])
    let forecast = LayoutForecast(saved, open: [editorApp], windows: [titled(1, "api").window]) { _ in nil }
    #expect(forecast.opens == [project.site] && forecast.places == [editorApp])
}

private func placed(_ number: UInt32, _ app: String, _ frame: CGRect) -> RawWindow {
    raw(number, app) {
        $0.window = ManagedWindow(id: id(number), bundleID: app, appName: app, title: "site", frame: frame)
    }
}

private let leftHalf = CGRect(x: 0, y: 0, width: 500, height: 1000)
private let rightHalf = CGRect(x: 500, y: 0, width: 500, height: 1000)

@MainActor
private struct Page {
    let file = FileManager.default.temporaryDirectory.appendingPathComponent("aright-boxpage-\(UUID().uuidString).json")
    let library: LayoutLibrary
    let model: LayoutsModel

    init(_ saved: Layout, windows: [RawWindow] = []) {
        library = LayoutLibrary(file: file)
        _ = library.save(saved)
        model = LayoutsModel(
            library: library, system: FakeWindowSystem(windows, focused: windows.first?.window.id.raw),
            preference: { _ in .either }, name: { $0 })
    }

    var open: Layout? { model.screen.editing }
}

@MainActor @Test func aBoxIsGivenSomethingToShowAndItGoesWithItsApp() async {
    let project = Project()
    let page = Page(layout(seats: [editorApp, "other"]))
    await page.model.appear()
    page.model.setShows(project.notes, seat: 0)
    #expect(page.open?.shows == [0: project.notes])
    #expect(page.open?.waiting == [])
    page.model.setApp(editorApp, seat: 0)
    #expect(page.open?.shows == [0: project.notes])
    page.model.reshape {
        $0.swapContents(0, 1)
        return nil
    }
    #expect(page.open?.shows == [1: project.notes])
    page.model.setApp("third", seat: 1)
    #expect(page.open?.shows == [:])
    page.model.reshape {
        $0.undo()
        return nil
    }
    #expect(page.open?.shows == [1: project.notes])
    page.model.setShows(nil, seat: 1)
    #expect(page.open?.shows == [:] && page.open?.seats == ["other", editorApp])
}

@MainActor @Test func changingAnItemLeavesWhatABoxShowsAllowed() async {
    let project = Project()
    var saved = layout(seats: [editorApp, "other"], items: [project.notes])
    saved.shows = [0: project.notes]
    saved.approved = [project.notes]
    let page = Page(saved)
    await page.model.appear()
    page.model.replaceItem(at: 0, with: project.site)
    #expect(page.open?.items == [project.site] && page.open?.waiting == [])
}

@MainActor @Test func aBoxRefusesWhatItsAppWouldRun() async {
    let project = Project()
    let page = Page(layout(seats: [terminalApp, "other"]))
    await page.model.appear()
    page.model.setShows(project.notes, seat: 0)
    #expect(page.open?.shows == [:] && page.model.screen.message == .refusedItem)
}

@MainActor @Test func updatingFromTheScreenKeepsWhatAnAppWasShowing() async {
    let project = Project()
    var saved = layout(seats: ["other", editorApp])
    saved.shows = [1: project.site]
    saved.screenName = ""
    let page = Page(
        saved,
        windows: [placed(1, editorApp, leftHalf), placed(2, "other", rightHalf)])
    await page.model.appear()
    await page.model.updateFromScreen()
    #expect(page.open?.seats == [editorApp, "other"])
    #expect(page.open?.shows == [0: project.site])
    // Chosen to open wherever the person is, it stays so.
    #expect(page.open?.screenName == "")
}

@MainActor @Test func aLayoutIsToldWhichScreenToOpenOn() async {
    let page = Page(layout(), windows: [raw(1, editorApp)])
    await page.model.appear()
    #expect(page.model.screen.screens == [mainScreen.name, sideScreen.name])
    page.model.setScreen("")
    #expect(page.open?.screenName == "")
    page.model.setScreen(mainScreen.name)
    #expect(page.open?.screenName == mainScreen.name)
}
