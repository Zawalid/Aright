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

    init(_ shapes: [UserShape] = [], windows: [RawWindow] = [], focused: UInt32? = 1) {
        library = ShapeLibrary(file: file)
        for shape in shapes { _ = library.save(shape) }
        system = FakeWindowSystem(windows, focused: focused)
        let changes = self.changes
        model = ShapesModel(
            library: library, system: system, preference: { _ in .either }, changed: { changes.add() })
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
    #expect(!studio.model.hasUnsavedChanges)
    #expect(studio.model.screen?.id == mainScreen.id)
    #expect(studio.model.apps.map(\.bundleID) == [chrome, "claude"])
}

@MainActor @Test func aNewShapeIsUnsavedUntilItIsSaved() async {
    let studio = Studio()
    await studio.model.appear()
    #expect(studio.model.editor == nil)
    await studio.model.new()
    #expect(studio.model.hasUnsavedChanges)
    #expect(await studio.model.save())
    #expect(!studio.model.hasUnsavedChanges)
    #expect(studio.library.shapes.first?.name == "Shape 1")
    #expect(studio.model.shapes.count == 1)
    #expect(studio.changes.value == 1)
}

@MainActor @Test func aRefusedEditShowsAndTheNextGoodOneClearsIt() async {
    let studio = Studio()
    await studio.model.appear()
    await studio.model.new()
    studio.model.edit { $0.grid(0, rows: 4, columns: 4) }
    #expect(studio.model.refusal == .tooMany)
    studio.model.edit { $0.grid(0, rows: 1, columns: 2) }
    #expect(studio.model.refusal == nil)
    #expect(studio.model.editor?.shape.partition.seats.count == 2)
}

@MainActor @Test func leavingWithChangesAsksFirst() async {
    let first = userShape([.inUse, .next], seats: halves)
    let studio = Studio([first])
    await studio.model.appear()
    studio.model.edit { $0.join(0, 1) }
    await studio.model.new()
    #expect(studio.model.isAskingToDiscard)
    #expect(studio.model.editor?.shape.partition == .whole)
    #expect(studio.model.editor?.shape.id == first.id)
    studio.model.keepEditing()
    #expect(!studio.model.isAskingToDiscard)
    await studio.model.new()
    studio.model.discard()
    #expect(studio.model.editor?.shape.id != first.id)
    #expect(studio.library.shapes == [first])
}

@MainActor @Test func openingTheSameShapeKeepsItsChanges() async {
    let first = userShape([.inUse, .next], seats: halves)
    let studio = Studio([first])
    await studio.model.appear()
    studio.model.edit { $0.join(0, 1) }
    await studio.model.open(first.id)
    await studio.model.appear()
    #expect(!studio.model.isAskingToDiscard)
    #expect(studio.model.editor?.shape.partition == .whole)
}

@MainActor @Test func duplicatingMakesAnUnsavedCopy() async {
    let first = userShape([.inUse, .next], seats: halves)
    let studio = Studio([first])
    await studio.model.appear()
    await studio.model.duplicate()
    #expect(studio.model.editor?.shape.id != first.id)
    #expect(studio.model.editor?.shape.name == "Desk copy")
    #expect(studio.model.editor?.shape.partition == first.partition)
    #expect(studio.model.hasUnsavedChanges)
}

@MainActor @Test func aBuiltInShapeCanBeDuplicatedAsItIsDrawn() async {
    let studio = Studio()
    await studio.model.appear()
    let entry = MapEntry(
        shape: .builtIn(.threeDefault),
        seats: [unit(0, 0, 0.69, 1), unit(0.69, 0, 0.31, 0.3), unit(0.69, 0.3, 0.31, 0.7)])
    await studio.model.duplicate(entry, name: "Main and two")
    #expect(studio.model.editor?.shape.partition.seats == entry.seats)
    #expect(studio.model.editor?.shape.rules == [.inUse, .next, .next])
    #expect(studio.model.editor?.shape.name == "Main and two")
}

@MainActor @Test func capturingTakesEachWindowsApp() async {
    let studio = Studio(windows: [
        placed(1, "claude", CGRect(x: 0, y: 0, width: 600, height: 1000)),
        placed(2, chrome, CGRect(x: 605, y: 0, width: 395, height: 1000)),
    ])
    await studio.model.appear()
    await studio.model.captureWindows()
    #expect(studio.model.message == nil)
    #expect(studio.model.editor?.shape.rules == [.inUse, .app(chrome, orNext: true)])
    #expect(studio.model.editor?.shape.partition.seats.count == 2)
}

@MainActor @Test func overlappingWindowsAreSaidSoAndTheEditorStays() async {
    let first = userShape([.inUse, .next], seats: halves)
    let studio = Studio(
        [first],
        windows: [
            placed(1, "claude", CGRect(x: 0, y: 0, width: 700, height: 1000)),
            placed(2, chrome, CGRect(x: 300, y: 0, width: 700, height: 1000)),
        ])
    await studio.model.appear()
    await studio.model.captureWindows()
    #expect(studio.model.message == .cannotCapture(.notStraightCuts))
    #expect(studio.model.editor?.shape == first)
}

@MainActor @Test func deletingRemovesTheShapeAndOpensAnother() async {
    let first = userShape([.inUse, .next], seats: halves)
    let second = userShape([.inUse], seats: [unit(0, 0, 1, 1)])
    let studio = Studio([first, second])
    await studio.model.appear()
    await studio.model.delete()
    #expect(studio.library.shapes == [second])
    #expect(studio.model.editor?.shape == second)
    #expect(studio.changes.value == 1)
}

@MainActor @Test func nameAndCycleAreChangesToSave() async {
    let first = userShape([.inUse, .next], seats: halves)
    let studio = Studio([first])
    await studio.model.appear()
    studio.model.rename("Writing")
    studio.model.setInCycle(false)
    #expect(studio.model.hasUnsavedChanges)
    #expect(await studio.model.save())
    #expect(studio.library.shapes.first?.name == "Writing")
    #expect(studio.library.shapes.first?.inCycle == false)
}

@MainActor @Test func drawingStartsOneSeatForThatScreen() async {
    let studio = Studio()
    await studio.model.drawNew(screen: sideScreen.id)
    #expect(studio.model.screen?.id == sideScreen.id)
    #expect(studio.model.editor?.shape.partition == .whole)
    #expect(!studio.model.hasDrawn)
    studio.model.edit { $0.grid(0, rows: 1, columns: 2) }
    #expect(studio.model.hasDrawn)
}

@MainActor @Test func aCapturedShapeIsNotDroppedSilently() async {
    let studio = Studio(
        [userShape([.inUse], seats: [unit(0, 0, 1, 1)])],
        windows: [
            placed(1, "claude", CGRect(x: 0, y: 0, width: 600, height: 1000)),
            placed(2, chrome, CGRect(x: 600, y: 0, width: 400, height: 1000)),
        ])
    await studio.model.appear()
    await studio.model.captureWindows()
    await studio.model.new()
    #expect(studio.model.isAskingToDiscard)
}

@MainActor @Test func thePageFollowsTheScreenBeingWorkedOn() async {
    let windows = [raw(1, "claude"), raw(2, chrome, screen: sideScreen)]
    let studio = Studio(windows: windows)
    await studio.model.appear()
    #expect(studio.model.screen?.id == mainScreen.id)
    studio.system.setFocus(2)
    await studio.model.new()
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
