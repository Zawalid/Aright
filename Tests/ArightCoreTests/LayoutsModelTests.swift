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
