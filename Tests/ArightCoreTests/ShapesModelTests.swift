import CoreGraphics
import Foundation
import Testing

@testable import ArightCore

private let chrome = "com.google.Chrome"
private let halves = [unit(0, 0, 0.5, 1), unit(0.5, 0, 0.5, 1)]

private final class Counter: @unchecked Sendable {
    private let lock = NSLock()
    private var count = 0
    func add() { lock.withLock { count += 1 } }
    var value: Int { lock.withLock { count } }
}

@MainActor
private struct Studio {
    let suite = Suite()
    let file = FileManager.default.temporaryDirectory.appendingPathComponent("aright-model-\(UUID().uuidString).json")
    let library: ShapeLibrary
    let system: FakeWindowSystem
    let changes = Counter()
    let model: ShapesModel

    init(_ shapes: [UserShape] = [], windows: [RawWindow] = [], focused: UInt32? = 1, autosaves: Bool = true) {
        library = ShapeLibrary(file: file)
        for shape in shapes { _ = library.save(shape) }
        system = FakeWindowSystem(windows, focused: focused)
        let changes = self.changes
        model = ShapesModel(
            library: library, system: system, preference: { _ in .either }, choices: suite.store(),
            autosaves: autosaves, changed: { changes.add() })
    }
}

private func placed(_ number: UInt32, _ app: String, _ frame: CGRect) -> RawWindow {
    var value = raw(number, app)
    value.window.frame = frame
    return value
}

@MainActor @Test func appearingListsTheShapesAndOpensTheFirst() async {
    let first = userShape([.inUse, .next], seats: halves)
    let studio = Studio([first], windows: [raw(1, chrome), raw(2, chrome), raw(3, "claude")])
    await studio.model.appear()
    #expect(studio.model.shapes == [first])
    #expect(studio.model.editor?.shape == first)
    #expect(!studio.model.isChoosing)
    #expect(studio.model.screen?.id == mainScreen.id)
    #expect(studio.model.apps.map(\.bundleID) == [chrome, "claude"])
}

@MainActor @Test func withNoShapesThePageOffersStartingPoints() async {
    let studio = Studio()
    await studio.model.appear()
    #expect(studio.model.isChoosing && studio.model.editor == nil)
}

@MainActor @Test func aStartingPointIsSavedAtOnceUnderItsOwnName() async {
    let studio = Studio()
    await studio.model.appear()
    await studio.model.create(.side, name: "Main and side")
    await studio.model.create(.side, name: "Main and side")
    await studio.model.settled()
    #expect(studio.library.shapes.map(\.name) == ["Main and side", "Main and side 2"])
    #expect(studio.model.editor?.shape == studio.library.shapes.last)
    #expect(!studio.model.isChoosing)
    // Two changes close together are told once.
    #expect(studio.changes.value == 1)
}

@MainActor @Test func everyChangeIsSaved() async {
    let studio = Studio([userShape([.inUse, .next], seats: halves)])
    await studio.model.appear()
    studio.model.edit { $0.split(1, sideBySide: false) }
    studio.model.rename("Writing")
    studio.model.setInCycle(false)
    await studio.model.settled()
    let kept = studio.library.shapes.first
    #expect(kept?.partition.seats.count == 3 && kept?.name == "Writing" && kept?.inCycle == false)
    #expect(studio.changes.value >= 1)
}

@MainActor @Test func anEmptyNameKeepsTheOldOneOnDisk() async {
    let studio = Studio([userShape([.inUse], seats: [unit(0, 0, 1, 1)])])
    await studio.model.appear()
    studio.model.rename("")
    #expect(studio.model.editor?.shape.name == "")
    #expect(studio.library.shapes.first?.name == "Desk")
}

@MainActor @Test func aRefusedEditShowsAndTheNextGoodOneClearsIt() async {
    let studio = Studio([userShape([.inUse], seats: [unit(0, 0, 1, 1)])])
    await studio.model.appear()
    studio.model.edit { $0.remove(0) }
    #expect(studio.model.refusal == .lastSeat)
    studio.model.edit { $0.split(0, sideBySide: true) }
    #expect(studio.model.refusal == nil)
}

@MainActor @Test func openingAShapeLeavesTheStartingPoints() async {
    let first = userShape([.inUse, .next], seats: halves)
    let studio = Studio([first])
    await studio.model.appear()
    await studio.model.startChoosing()
    #expect(studio.model.isChoosing)
    await studio.model.open(first.id)
    #expect(!studio.model.isChoosing && studio.model.editor?.shape == first)
}

@MainActor @Test func duplicatingSavesACopy() async {
    let first = userShape([.inUse, .next], seats: halves)
    let studio = Studio([first])
    await studio.model.appear()
    await studio.model.duplicate()
    #expect(studio.library.shapes.map(\.name) == ["Desk", "Desk copy"])
    #expect(studio.model.editor?.shape.partition == first.partition)
}

@MainActor @Test func aBuiltInShapeCanBeDuplicatedAsItIsDrawn() async {
    let studio = Studio()
    await studio.model.appear()
    let entry = MapEntry(
        shape: .builtIn(.threeDefault),
        seats: [unit(0, 0, 0.69, 1), unit(0.69, 0, 0.31, 0.3), unit(0.69, 0.3, 0.31, 0.7)])
    await studio.model.duplicate(entry, name: "Main and two")
    #expect(studio.library.shapes.first?.partition.seats == entry.seats)
    #expect(studio.library.shapes.first?.rules == [.inUse, .next, .next])
}

@MainActor @Test func theWindowsNowAreAStartingPoint() async {
    let studio = Studio(windows: [
        placed(1, "claude", CGRect(x: 0, y: 0, width: 600, height: 1000)),
        placed(2, chrome, CGRect(x: 605, y: 0, width: 395, height: 1000)),
    ])
    await studio.model.appear()
    #expect(studio.model.captured?.rules == [.inUse, .app(chrome, orNext: true)])
    await studio.model.createFromWindows(name: "My desk")
    #expect(studio.library.shapes.first?.name == "My desk")
    #expect(studio.library.shapes.first?.partition.seats.count == 2)
}

@MainActor @Test func overlappingWindowsCannotBeAStartingPoint() async {
    let studio = Studio(windows: [
        placed(1, "claude", CGRect(x: 0, y: 0, width: 700, height: 1000)),
        placed(2, chrome, CGRect(x: 300, y: 0, width: 700, height: 1000)),
    ])
    await studio.model.appear()
    #expect(studio.model.captured == nil)
    #expect(studio.model.captureProblem == .notStraightCuts)
    await studio.model.createFromWindows(name: "My desk")
    #expect(studio.library.shapes.isEmpty)
    #expect(studio.model.message == .cannotCapture(.notStraightCuts))
}

@MainActor @Test func deletingCanBeUndone() async {
    let first = userShape([.inUse, .next], seats: halves)
    let second = userShape([.inUse], seats: [unit(0, 0, 1, 1)])
    let studio = Studio([first, second])
    await studio.model.appear()
    await studio.model.delete()
    #expect(studio.library.shapes == [second])
    #expect(studio.model.editor?.shape == second)
    #expect(studio.model.deleted == first)
    await studio.model.undoDelete()
    #expect(studio.library.shapes.contains(first))
    #expect(studio.model.editor?.shape == first)
    #expect(studio.model.deleted == nil)
}

@MainActor @Test func deletingTheLastShapeOffersStartingPoints() async {
    let studio = Studio([userShape([.inUse], seats: [unit(0, 0, 1, 1)])])
    await studio.model.appear()
    await studio.model.delete()
    #expect(studio.model.isChoosing && studio.model.editor == nil)
}

@MainActor @Test func thePageFollowsTheScreenBeingWorkedOn() async {
    let windows = [raw(1, "claude"), raw(2, chrome, screen: sideScreen)]
    let studio = Studio(windows: windows)
    await studio.model.appear()
    #expect(studio.model.screen?.id == mainScreen.id)
    studio.system.setFocus(2)
    await studio.model.startChoosing()
    #expect(studio.model.screen?.id == sideScreen.id)
    #expect(studio.model.apps.map(\.bundleID) == [chrome])
}

@MainActor @Test func shapesSavedElsewhereAreListed() async {
    let studio = Studio()
    await studio.model.appear()
    let other = userShape([.inUse], seats: [unit(0, 0, 1, 1)])
    _ = studio.library.save(other)
    studio.model.reload()
    #expect(studio.model.shapes == [other])
}

@MainActor @Test func aDrawingIsKeptOnlyWhenSaved() async {
    let studio = Studio(autosaves: false)
    await studio.model.drawNew(screen: sideScreen.id)
    #expect(studio.model.screen?.id == sideScreen.id)
    #expect(studio.model.editor?.shape.partition == .whole)
    #expect(!studio.model.hasDrawn)
    studio.model.edit { $0.split(0, sideBySide: true) }
    #expect(studio.model.hasDrawn)
    #expect(studio.library.shapes.isEmpty)
    #expect(await studio.model.save())
    #expect(studio.library.shapes.first?.name == "Shape 1")
}

@MainActor @Test func typingANameTellsTheRestOnce() async {
    let studio = Studio([userShape([.inUse], seats: [unit(0, 0, 1, 1)])])
    await studio.model.appear()
    for name in ["W", "Wr", "Wri", "Writ", "Write"] { studio.model.rename(name) }
    await studio.model.settled()
    #expect(studio.library.shapes.first?.name == "Write")
    #expect(studio.changes.value == 1)
}

@MainActor @Test func theNextChangeClosesTheOfferToUndoADelete() async {
    let studio = Studio([
        userShape([.inUse, .next], seats: halves), userShape([.inUse], seats: [unit(0, 0, 1, 1)]),
    ])
    await studio.model.appear()
    await studio.model.delete()
    #expect(studio.model.deleted != nil)
    studio.model.edit { $0.split(0, sideBySide: true) }
    #expect(studio.model.deleted == nil)
}

@MainActor @Test func aFailedSaveStaysOnShowUntilOneWorks() async throws {
    let studio = Studio([userShape([.inUse], seats: [unit(0, 0, 1, 1)])])
    await studio.model.appear()
    // A folder in the file's place makes the write fail.
    try FileManager.default.removeItem(at: studio.file)
    try FileManager.default.createDirectory(
        at: studio.file.appendingPathComponent("in-the-way"), withIntermediateDirectories: true)
    studio.model.edit { $0.split(0, sideBySide: true) }
    #expect(studio.model.message == .library(.cannotSave))
    studio.model.edit { $0.remove(9) }
    #expect(studio.model.message == .library(.cannotSave))
    try FileManager.default.removeItem(at: studio.file)
    studio.model.edit { $0.split(0, sideBySide: false) }
    #expect(studio.model.message == nil)
}

@MainActor @Test func undoingADeletedShapePutsItBackWhereItWas() async {
    let shapes = ["a", "b", "c"].map { name in
        var shape = userShape([.inUse], seats: [unit(0, 0, 1, 1)])
        shape.name = name
        return shape
    }
    let studio = Studio(shapes)
    await studio.model.open(shapes[0].id)
    await studio.model.delete()
    await studio.model.undoDelete()
    #expect(studio.library.shapes.map(\.name) == ["a", "b", "c"])
}

@MainActor @Test func aShapeCanBeLeftOutOfArrangeWithoutOpeningIt() async {
    let first = userShape([.inUse, .next], seats: halves)
    let second = userShape([.inUse, .next], seats: halves)
    let studio = Studio([first, second], windows: [raw(1, chrome)])
    await studio.model.appear()
    await studio.model.leaveOut(second.id)
    #expect(studio.library.shapes.map(\.inCycle) == [true, false])
    #expect(studio.model.shapes.map(\.inCycle) == [true, false])
    #expect(studio.model.editor?.shape.id == first.id)
    #expect(studio.changes.value == 1)
    // Already out: nothing more to tell.
    await studio.model.leaveOut(second.id)
    #expect(studio.changes.value == 1)
}

@MainActor @Test func theOpenShapeLeftOutShowsItAsOut() async {
    let first = userShape([.inUse, .next], seats: halves)
    let studio = Studio([first], windows: [raw(1, chrome)])
    await studio.model.appear()
    await studio.model.leaveOut(first.id)
    #expect(studio.model.editor?.shape.inCycle == false)
}

@MainActor @Test func aShapeMovesEarlierOrLaterInTheList() async {
    let (a, b, c) = (
        userShape([.inUse], seats: [unit(0, 0, 1, 1)]), userShape([.inUse], seats: [unit(0, 0, 1, 1)]),
        userShape([.inUse], seats: [unit(0, 0, 1, 1)])
    )
    let studio = Studio([a, b, c], windows: [raw(1, chrome)])
    await studio.model.appear()
    await studio.model.move(c.id, by: -1)
    #expect(studio.library.shapes.map(\.id) == [a.id, c.id, b.id])
    await studio.model.move(a.id, by: 1)
    #expect(studio.model.shapes.map(\.id) == [c.id, a.id, b.id])
    // At the end of the list there is nowhere further to go.
    await studio.model.move(b.id, by: 1)
    await studio.model.move(c.id, by: -1)
    #expect(studio.library.shapes.map(\.id) == [c.id, a.id, b.id])
    #expect(studio.changes.value == 2)
}

@MainActor @Test func aShapeCanBeDuplicatedFromTheListWithoutOpeningItFirst() async {
    let first = userShape([.inUse, .next], seats: halves)
    let second = userShape([.inUse], seats: [unit(0, 0, 1, 1)])
    let studio = Studio([first, second], windows: [raw(1, chrome)])
    await studio.model.appear()
    await studio.model.duplicate(id: second.id)
    #expect(studio.library.shapes.count == 3)
    #expect(studio.model.editor?.shape.partition == second.partition)
    #expect(studio.model.editor?.shape.id != second.id)
    #expect(studio.model.editor?.shape.name.hasSuffix("copy") == true)
}

@MainActor @Test func aShapeCanBeDeletedFromTheListAndBroughtBack() async {
    let first = userShape([.inUse, .next], seats: halves)
    let second = userShape([.inUse], seats: [unit(0, 0, 1, 1)])
    let studio = Studio([first, second], windows: [raw(1, chrome)])
    await studio.model.appear()
    await studio.model.delete(id: second.id)
    #expect(studio.library.shapes.map(\.id) == [first.id])
    #expect(studio.model.deleted?.id == second.id)
    await studio.model.undoDelete()
    #expect(studio.library.shapes.map(\.id) == [first.id, second.id])
}

@MainActor @Test func aGridOrARecipeStartsAShape() async {
    let studio = Studio()
    await studio.model.appear()
    await studio.model.createGrid(columns: 3, rows: 2, name: "Grid")
    await studio.model.create(.coding, name: "Coding")
    #expect(studio.library.shapes.map(\.partition.seats.count) == [6, 3])
    #expect(studio.model.editor?.shape.name == "Coding")
}

@MainActor @Test func anUprightCopyIsMadeAndOpened() async {
    let shape = userShape([.inUse, .next], seats: halves)
    let studio = Studio([shape])
    await studio.model.appear()
    await studio.model.turnedCopy(of: shape.id, name: "Desk upright")
    #expect(studio.library.shapes.map(\.orientation) == [.landscape, .portrait])
    #expect(studio.model.editor?.shape.name == "Desk upright")
}

@MainActor @Test func aShapeDroppedOnAnotherTakesItsPlace() async {
    let shapes = ["a", "b", "c"].map { name -> UserShape in
        var shape = userShape([.inUse], seats: [unit(0, 0, 1, 1)])
        shape.name = name
        return shape
    }
    let studio = Studio(shapes)
    await studio.model.appear()
    await studio.model.move(shapes[0].id, onto: shapes[2].id)
    #expect(studio.model.shapes.map(\.name) == ["b", "c", "a"])
    await studio.model.move(shapes[0].id, onto: shapes[1].id)
    #expect(studio.model.shapes.map(\.name) == ["a", "b", "c"])
    #expect(studio.changes.value == 2)
}

@MainActor @Test func importingOpensWhatCameAndSaysSo() async {
    let shape = userShape([.inUse, .next], seats: halves)
    let studio = Studio([shape])
    await studio.model.appear()
    let place = FileManager.default.temporaryDirectory.appendingPathComponent("aright-in-\(UUID().uuidString).json")
    studio.model.export([shape.id], to: place)
    #expect(studio.model.message == nil)
    await studio.model.importShapes(from: place)
    #expect(studio.model.shapes.count == 2)
    #expect(studio.model.editor?.shape == studio.model.shapes.last)
    #expect(studio.model.message == .imported(1, leftOut: 0))
    await studio.model.importShapes(from: place.appendingPathExtension("gone"))
    #expect(studio.model.message == .cannotImport(.unreadable))
}

@MainActor @Test func aShapeCanBeTheFirstOneForANumberOfWindows() async {
    let shape = userShape([.inUse, .next], seats: halves, inCycle: false)
    let studio = Studio([shape])
    await studio.model.appear()
    #expect(studio.model.startsFirst.isEmpty)
    await studio.model.setStartsFirst(true, windows: 3)
    #expect(studio.model.startsFirst == [3])
    #expect(studio.suite.store().preferredShape(count: 3, orientation: .landscape) == .user(shape.id))
    // Choosing it first is no use if a press never offers it.
    #expect(studio.library.shapes.first?.inCycle == true)
    await studio.model.setStartsFirst(false, windows: 3)
    #expect(studio.model.startsFirst.isEmpty)
    #expect(studio.suite.store().preferredShape(count: 3, orientation: .landscape) == nil)
    #expect(studio.changes.value >= 2)
}

@MainActor @Test func aShapeCanBeKeptToTheScreenBeingWorkedOn() async {
    let studio = Studio([userShape([.inUse, .next], seats: halves)])
    await studio.model.appear()
    studio.model.setOnlyThisScreen(true)
    #expect(studio.library.shapes.first?.screenName == mainScreen.name)
    studio.model.edit { $0.split(1, sideBySide: false) }
    #expect(studio.library.shapes.first?.screenName == mainScreen.name)
    studio.model.setOnlyThisScreen(false)
    #expect(studio.library.shapes.first?.screenName == nil)
}

@MainActor @Test func aCopyStaysOnTheSameScreen() async {
    var shape = userShape([.inUse], seats: [unit(0, 0, 1, 1)])
    shape.screenName = "Side"
    let studio = Studio([shape])
    await studio.model.appear()
    await studio.model.duplicate()
    #expect(studio.library.shapes.map(\.screenName) == ["Side", "Side"])
}
