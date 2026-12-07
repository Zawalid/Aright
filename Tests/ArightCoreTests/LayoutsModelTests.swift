import CoreGraphics
import Foundation
import Testing

@testable import ArightCore

private let chrome = "com.google.Chrome"
private let claudeApp = "claude"

private func placed(
    _ number: UInt32, _ app: String, _ frame: CGRect, screen: ScreenInfo = mainScreen
) -> RawWindow {
    var value = raw(number, app, screen: screen)
    value.window.frame = frame
    return value
}

private let leftHalf = CGRect(x: 0, y: 0, width: 500, height: 1000)
private let rightHalf = CGRect(x: 500, y: 0, width: 500, height: 1000)

@MainActor
private final class Count {
    var value = 0
}

@MainActor
private struct Page {
    let file = FileManager.default.temporaryDirectory.appendingPathComponent("aright-page-\(UUID().uuidString).json")
    let library: LayoutLibrary
    let system: FakeWindowSystem
    let changes = Count()
    let model: LayoutsModel

    init(_ layouts: [Layout] = [], windows: [RawWindow]? = nil, focused: UInt32? = 1) {
        library = LayoutLibrary(file: file)
        for layout in layouts { _ = library.save(layout) }
        system = FakeWindowSystem(
            windows ?? [placed(1, claudeApp, leftHalf), placed(2, chrome, rightHalf)], focused: focused)
        let changes = self.changes
        model = LayoutsModel(
            library: library, system: system, preference: { _ in .either }, name: { $0.uppercased() },
            changed: { changes.value += 1 })
    }

    var open: Layout? { model.screen.editing }
}

@MainActor @Test func thePageShowsWhatSavingNowWouldKeep() async {
    let page = Page([layout(seats: ["gone.app", nil])])
    await page.model.appear()
    #expect(page.model.screen.layouts.count == 1)
    #expect(page.model.screen.current?.seats == [claudeApp, chrome])
    #expect(page.model.screen.apps.map(\.bundleID) == [claudeApp, chrome, "gone.app"])
    #expect(page.model.screen.apps.last?.name == "GONE.APP")
}

@MainActor @Test func savingTheScreenKeepsItOpensItAndTellsOthers() async {
    let page = Page()
    #expect(await page.model.saveScreen(name: "Layout"))
    #expect(await page.model.saveScreen(name: "Layout"))
    #expect(page.library.layouts.map(\.name) == ["Layout", "Layout 2"])
    #expect(page.open?.name == "Layout 2" && page.changes.value == 2)
}

@MainActor @Test func windowsBehindOthersAreNotPartOfTheScreen() async {
    // The third is behind the two that cover the screen, as one left waiting after a press.
    let page = Page(windows: [
        placed(1, claudeApp, leftHalf), placed(2, chrome, rightHalf),
        placed(3, "behind", CGRect(x: 100, y: 100, width: 700, height: 600)),
    ])
    #expect(await page.model.saveScreen(name: "Layout"))
    #expect(page.library.layouts.first?.seats == [claudeApp, chrome])
}

@MainActor @Test func aScreenThatIsNotStraightCutsSaysWhy() async {
    let page = Page(windows: [
        placed(1, claudeApp, leftHalf), placed(2, chrome, CGRect(x: 400, y: 0, width: 600, height: 1000)),
    ])
    #expect(await !page.model.saveScreen(name: "Layout"))
    #expect(page.model.screen.message == .cannotSave(.notStraightCuts))
    #expect(page.library.layouts.isEmpty && page.changes.value == 0)
}

@MainActor @Test func anEmptyScreenSaysSo() async {
    let page = Page(windows: [], focused: nil)
    #expect(await !page.model.saveScreen(name: "Layout"))
    #expect(page.model.screen.message == .noWindows)
}

@MainActor @Test func theArrangementOnShowCanBeKept() async {
    let page = Page()
    let entry = MapEntry(
        shape: .builtIn(.twoHalves), seats: [unit(0, 0, 0.5, 1), unit(0.5, 0, 0.5, 1)], windows: [id(2)])
    #expect(await page.model.keep(entry, screen: mainScreen.id, name: "Layout"))
    #expect(page.library.layouts.first?.seats == [chrome, nil])
    #expect(page.open?.screenName == "Built-in")
}

@MainActor @Test func everyChangeIsSavedAsItIsMade() {
    let mine = layout()
    let page = Page([mine])
    page.model.edit(mine.id)
    page.model.rename("Release")
    page.model.setApp(nil, seat: 0)
    page.model.setApp(claudeApp, seat: 1)
    page.model.setApp("x", seat: 9)
    page.model.add(.folder("/tmp"))
    page.model.add(.folder("/tmp"))
    page.model.add(.command("make"))
    page.model.setHidesOthers(true)
    page.model.keep(app: "com.apple.finder", visible: true)
    page.model.keep(app: "com.apple.finder", visible: true)
    let saved = page.library.layouts[0]
    #expect(saved.name == "Release" && saved.seats == [nil, claudeApp])
    #expect(saved.items == [.folder("/tmp"), .command("make")])
    // What the person typed here is theirs to run.
    #expect(saved.waiting == [])
    #expect(saved.hidesOthers && saved.kept == ["com.apple.finder"])
    page.model.remove(at: 0)
    page.model.remove(at: 5)
    page.model.keep(app: "com.apple.finder", visible: false)
    #expect(page.library.layouts[0].items == [.command("make")] && page.library.layouts[0].kept == [])
    #expect(page.model.screen.layouts == page.library.layouts)
}

@MainActor @Test func aNameBeingRetypedIsNotSavedEmpty() {
    let mine = layout()
    let page = Page([mine])
    page.model.edit(mine.id)
    page.model.rename("")
    #expect(page.open?.name == "")
    #expect(page.library.layouts[0].name == "Shipping")
    page.model.setHidesOthers(true)
    #expect(page.library.layouts[0].name == "Shipping" && page.open?.name == "")
    page.model.edit(nil)
    #expect(page.model.screen.layouts[0].name == "Shipping")
}

@MainActor @Test func somethingThatWouldRunIsNotAdded() throws {
    let mine = layout()
    let page = Page([mine])
    page.model.edit(mine.id)
    page.model.add(.file("/usr/bin/true"))
    #expect(page.model.screen.message == .refusedItem && page.library.layouts[0].items.isEmpty)
    page.model.add(.web(try #require(URL(string: "https://example.com"))))
    #expect(page.model.screen.message == nil && page.library.layouts[0].items.count == 1)
}

@MainActor @Test func aCommandThatCameFromAFileIsAllowedByThePerson() {
    let mine = layout(items: [.command("make")])
    let page = Page([mine])
    page.model.edit(mine.id)
    page.model.allow(.command("make"))
    #expect(page.library.layouts[0].waiting == [] && page.open?.waiting == [])
}

@MainActor @Test func aDeletedLayoutCanBeBroughtBackWhereItWas() {
    let (first, second) = (layout("A"), layout("B"))
    let page = Page([first, second])
    page.model.edit(first.id)
    page.model.delete()
    #expect(page.library.layouts == [second] && page.open == second && page.model.screen.deleted == first)
    page.model.undoDelete()
    #expect(page.library.layouts == [first, second] && page.model.screen.deleted == nil)
    #expect(page.open == first && page.changes.value == 2)
}

@MainActor @Test func importingShowsTheFileFirstAndAddsOnlyWhenAccepted() {
    let page = Page([layout(items: [.command("make")], approved: ["make"])])
    let other = page.file.appendingPathExtension("export")
    page.model.export(to: other)
    page.model.read(other)
    #expect(page.model.screen.importing?.asking == [.command("make")] && page.library.layouts.count == 1)
    page.model.cancelImport()
    #expect(page.model.screen.importing == nil && page.library.layouts.count == 1)
    page.model.read(other)
    page.model.accept(allowing: false)
    #expect(page.model.screen.layouts.count == 2 && page.model.screen.layouts[1].waiting == [.command("make")])
    #expect(page.model.screen.importing == nil && page.changes.value == 1)
}

@MainActor @Test func aFileThatCannotBeImportedSaysWhy() {
    let page = Page()
    page.model.read(page.file.appendingPathExtension("absent"))
    #expect(page.model.screen.message == .cannotImport(.unreadable) && page.model.screen.importing == nil)
}

@MainActor @Test func lookingAgainDoesNotUndoANameBeingRetyped() async {
    let mine = layout()
    let page = Page([mine])
    page.model.edit(mine.id)
    page.model.rename("")
    await page.model.appear()
    #expect(page.open?.name == "")
}

@MainActor @Test func aProblemReadingIsToldOnceAndCanBeDismissed() async throws {
    let file = FileManager.default.temporaryDirectory.appendingPathComponent("aright-bad-\(UUID().uuidString).json")
    try Data("nonsense".utf8).write(to: file)
    let model = LayoutsModel(
        library: LayoutLibrary(file: file), system: FakeWindowSystem([], focused: nil), preference: { _ in .either },
        name: { _ in nil })
    await model.appear()
    guard case .library(.unreadable) = model.screen.message else {
        Issue.record("not told")
        return
    }
    model.dismiss()
    await model.appear()
    #expect(model.screen.message == nil)
}

@MainActor @Test func oneCentredWindowCanBeKept() async throws {
    let page = Page()
    let entry = MapEntry(shape: .builtIn(.oneCentered), seats: [unit(0.1, 0.05, 0.8, 0.9)], windows: [id(2)])
    #expect(await page.model.keep(entry, screen: mainScreen.id, name: "Layout"))
    let kept = try #require(page.library.layouts.first)
    #expect(kept.seats == [nil, chrome, nil])
    let columns = kept.partition.seats.map { [($0.minX * 100).rounded(), ($0.width * 100).rounded(), $0.height] }
    #expect(columns == [[0, 10, 1], [10, 80, 1], [90, 10, 1]])
}

@MainActor @Test func thePageOpensTheFirstLayout() {
    let (a, b) = (layout("A"), layout("B"))
    let page = Page([a, b])
    #expect(page.open == a)
    page.model.edit(b.id)
    #expect(page.open == b)
    page.model.edit(nil)
    #expect(page.open == a)
}

@MainActor @Test func deletingTheOpenLayoutShowsItsNeighbour() {
    let (a, b, c) = (layout("A"), layout("B"), layout("C"))
    let page = Page([a, b, c])
    page.model.edit(b.id)
    page.model.delete()
    #expect(page.open == c)
    page.model.delete()
    #expect(page.open == a)
    page.model.delete()
    #expect(page.open == nil && page.model.screen.open == nil)
}

@MainActor @Test func aLayoutsBoxesCanBeCutAndTakenBack() async {
    let page = Page([layout(seats: [claudeApp, chrome])])
    await page.model.appear()
    page.model.reshape { $0.split(1, sideBySide: false) }
    #expect(page.library.layouts.first?.seats == [claudeApp, chrome, nil])
    #expect(page.library.layouts.first?.partition.seats.count == 3)
    page.model.reshape { editor in
        editor.undo()
        return nil
    }
    #expect(page.library.layouts.first?.seats == [claudeApp, chrome])
    #expect(page.model.screen.editor?.canRedo == true)
}

@MainActor @Test func anEditThatCannotBeMadeSaysWhy() async {
    let page = Page([layout(seats: [claudeApp], rects: [unit(0, 0, 1, 1)])])
    await page.model.appear()
    page.model.reshape { $0.remove(0) }
    #expect(page.model.screen.refusal == .lastSeat)
    #expect(page.changes.value == 0)
}

@MainActor @Test func choosingAnAppForABoxCanBeUndone() async {
    let page = Page([layout(seats: [claudeApp, chrome])])
    await page.model.appear()
    page.model.setApp("notes", seat: 1)
    page.model.setApp(nil, seat: 0)
    #expect(page.library.layouts.first?.seats == [nil, "notes"])
    page.model.reshape { editor in
        editor.undo()
        return nil
    }
    #expect(page.library.layouts.first?.seats == [claudeApp, "notes"])
}

@MainActor @Test func openingAnotherLayoutStartsAFreshHistory() async {
    let first = layout("a", seats: [claudeApp, chrome])
    let second = layout("b", seats: [claudeApp, chrome])
    let page = Page([first, second])
    await page.model.appear()
    page.model.setApp("notes", seat: 1)
    page.model.edit(second.id)
    #expect(page.model.screen.editor?.canUndo == false)
}

@MainActor @Test func updatingFromTheScreenReplacesTheBoxesAndKeepsTheRest() async {
    let saved = layout(
        seats: ["old"], items: [.folder("~/site")], hidesOthers: true, screen: "Elsewhere", rects: [unit(0, 0, 1, 1)])
    let page = Page([saved])
    await page.model.appear()
    await page.model.updateFromScreen()
    let kept = page.library.layouts.first
    #expect(kept?.seats == [claudeApp, chrome] && kept?.screenName == mainScreen.name)
    #expect(kept?.items == [.folder("~/site")] && kept?.hidesOthers == true && kept?.name == saved.name)
    page.model.reshape { editor in
        editor.undo()
        return nil
    }
    #expect(page.library.layouts.first?.seats == ["old"])
}

@MainActor @Test func updatingFromAnEmptyScreenChangesNothing() async {
    let page = Page([layout(seats: [claudeApp, chrome])], windows: [], focused: nil)
    await page.model.appear()
    await page.model.updateFromScreen()
    #expect(page.model.screen.message == .noWindows)
    #expect(page.library.layouts.first?.seats == [claudeApp, chrome])
}

@MainActor @Test func aLayoutCanBeCopiedAndOpened() async {
    let saved = layout("Shipping", seats: [claudeApp, chrome], items: [.command("ls")], approved: ["ls"])
    let page = Page([saved])
    await page.model.appear()
    page.model.duplicate(saved.id, name: "Shipping copy")
    #expect(page.library.layouts.map(\.name) == ["Shipping", "Shipping copy"])
    #expect(page.open?.name == "Shipping copy" && page.open?.id != saved.id)
    // The person's own copy of what they had already allowed.
    #expect(page.open?.waiting.isEmpty == true)
}

@MainActor @Test func layoutsCanBeReordered() async {
    let all = ["a", "b", "c"].map { layout($0, seats: [claudeApp, chrome]) }
    let page = Page(all)
    await page.model.appear()
    page.model.move(all[0].id, onto: all[2].id)
    #expect(page.model.screen.layouts.map(\.name) == ["b", "c", "a"])
    page.model.move(all[0].id, by: -1)
    #expect(page.model.screen.layouts.map(\.name) == ["b", "a", "c"])
    #expect(page.changes.value == 2)
}

@MainActor @Test func aLayoutOfTheListCanBeDeletedWithoutOpeningItFirst() async {
    let all = ["a", "b"].map { layout($0, seats: [claudeApp, chrome]) }
    let page = Page(all)
    await page.model.appear()
    page.model.delete(all[1].id)
    #expect(page.library.layouts.map(\.name) == ["a"])
    #expect(page.model.screen.deleted?.name == "b")
}

@MainActor @Test func thePageKnowsWhichAppsAreOpen() async {
    let page = Page([layout(seats: [claudeApp, "closed.app"])])
    await page.model.appear()
    #expect(page.model.screen.present == [claudeApp, chrome])
}

@MainActor @Test func oneLayoutCanBeWrittenOutAlone() async {
    let all = ["a", "b"].map { layout($0, seats: [claudeApp, chrome]) }
    let page = Page(all)
    await page.model.appear()
    let place = FileManager.default.temporaryDirectory.appendingPathComponent("aright-one-\(UUID().uuidString).json")
    page.model.export([all[1].id], to: place)
    guard case .success(let plan) = page.library.reading(place) else {
        Issue.record("Nothing was written")
        return
    }
    #expect(plan.layouts.map(\.name) == ["b"])
}

@MainActor @Test func anItemCanBeChangedWhereItIs() async {
    let page = Page([layout(seats: [claudeApp, chrome], items: [.command("a"), .folder("~")], approved: ["a"])])
    await page.model.appear()
    page.model.replaceItem(at: 0, with: .command("b"))
    #expect(page.open?.items == [.command("b"), .folder("~")])
    #expect(page.open?.waiting.isEmpty == true)
}

@MainActor @Test func keepingAnImportedCommandAsItWasAllowsNothing() async {
    let page = Page([layout(seats: [claudeApp, chrome], items: [.command("from a file")])])
    await page.model.appear()
    page.model.replaceItem(at: 0, with: .command("from a file"))
    #expect(page.open?.waiting == [.command("from a file")])
    #expect(page.changes.value == 0)
}

@MainActor @Test func changingAnItemIntoOneAlreadyThereLeavesOne() async {
    let page = Page([layout(seats: [claudeApp, chrome], items: [.app("a"), .app("b")])])
    await page.model.appear()
    page.model.replaceItem(at: 1, with: .app("a"))
    #expect(page.open?.items == [.app("a")])
}

@MainActor @Test func itemsCanBePutInAnotherOrder() async {
    let page = Page([layout(seats: [claudeApp, chrome], items: [.app("a"), .app("b"), .app("c")])])
    await page.model.appear()
    page.model.moveItem(from: 0, to: 2)
    #expect(page.open?.items == [.app("b"), .app("c"), .app("a")])
    page.model.moveItem(from: 2, to: 0)
    #expect(page.open?.items == [.app("a"), .app("b"), .app("c")])
}

@MainActor @Test func droppingThingsOnALayoutAddsThem() async throws {
    let page = Page([layout(seats: [claudeApp, chrome])])
    await page.model.appear()
    let address = try #require(URL(string: "https://example.com"))
    page.model.drop([address, FileManager.default.homeDirectoryForCurrentUser])
    #expect(page.open?.items == [.web(address), .folder("~")])
    page.model.drop([try #require(URL(string: "ftp://example.com"))])
    #expect(page.model.screen.message == .refusedItem)
}

@MainActor @Test func thePageForeseesWhatOpeningWouldDo() async {
    let page = Page([layout(seats: [claudeApp, "closed.app"], hidesOthers: true)])
    await page.model.appear()
    #expect(page.model.screen.forecast?.launches == ["closed.app"])
    #expect(page.model.screen.forecast?.places == [claudeApp])
    #expect(page.model.screen.forecast?.hides == [chrome])
    page.model.setHidesOthers(false)
    #expect(page.model.screen.forecast?.hides == [])
}

@MainActor @Test func whatHappenedAtTheLastOpeningIsKeptUntilTheLayoutChanges() async {
    let saved = layout(seats: [claudeApp, chrome])
    let page = Page([saved])
    await page.model.appear()
    let report = LayoutReport(map: nil, missing: [.app("closed.app")], tooLarge: [])
    await page.model.noteOpened(saved.id, report)
    #expect(page.model.screen.opened[saved.id] == report)
    page.model.setApp("notes", seat: 1)
    #expect(page.model.screen.opened[saved.id] == nil)
}

@MainActor @Test func keepingWithKnownAppsOutlivesTheirWindowsAndScreen() async {
    let page = Page()
    let entry = MapEntry(
        shape: .builtIn(.twoHalves), seats: [unit(0, 0, 0.5, 1), unit(0.5, 0, 0.5, 1)], windows: [id(70), id(71)])
    #expect(await page.model.keep(entry, screen: ScreenID(raw: 99), name: "Layout", apps: [chrome, claudeApp]))
    #expect(page.library.layouts.first?.seats == [chrome, claudeApp])
    #expect(page.library.layouts.first?.screenName == "")
}
