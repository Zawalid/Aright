import CoreGraphics
import Foundation
import Testing

@testable import ArightCore

private let screen = CGSize(width: 1600, height: 1000)
private let columns = [unit(0, 0, 0.5, 1), unit(0.5, 0, 0.5, 1)]

private func editor(_ seats: [CGRect], _ rules: [SeatRule]) -> ShapeEditor {
    ShapeEditor(shape: userShape(rules, seats: seats))
}

private func near(_ got: [CGRect], _ wanted: [CGRect]) -> Bool {
    got.count == wanted.count && zip(got, wanted).allSatisfy { $0.isNearly($1) }
}

@Test func aNewShapeIsOneSeatInUse() {
    let new = ShapeEditor.new(orientation: .portrait)
    #expect(new.shape.partition == .whole)
    #expect(new.shape.rules == [.inUse])
    #expect(new.shape.orientation == .portrait && new.shape.inCycle)
    #expect(!new.canUndo && !new.canRedo)
}

@Test func aStrokeCutsEverySeatItCrossesByHalf() {
    var editor = editor(columns, [.inUse, .next])
    // Across all of the left column and 40% of the right one.
    let refusal = editor.cut(
        from: CGPoint(x: 0, y: 0.4), to: CGPoint(x: 0.7, y: 0.4), size: screen, snapping: false)
    #expect(refusal == nil)
    #expect(near(editor.shape.partition.seats, [unit(0, 0, 0.5, 0.4), columns[1], unit(0, 0.4, 0.5, 0.6)]))
    #expect(editor.shape.rules == [.inUse, .next, .next])
}

@Test func theStrokesMainDirectionAndAveragePositionDecideTheCut() {
    var editor = ShapeEditor.new(orientation: .landscape)
    #expect(editor.cut(from: CGPoint(x: 0, y: 0.48), to: CGPoint(x: 1, y: 0.54), size: screen, snapping: true) == nil)
    #expect(near(editor.shape.partition.seats, [unit(0, 0, 1, 0.5), unit(0, 0.5, 1, 0.5)]))
}

@Test func theMainDirectionIsJudgedOnTheScreenNotInFractions() {
    var editor = ShapeEditor.new(orientation: .landscape)
    // Further down in fractions, but further across in points.
    #expect(
        editor.cut(
            from: CGPoint(x: 0.1, y: 0.2), to: CGPoint(x: 0.9, y: 0.9), size: CGSize(width: 3000, height: 1000),
            snapping: false) == nil)
    #expect(editor.shape.partition.seats.first?.width == 1)
}

@Test func snappingHonoursTheListedLinesAndExistingDividers() {
    #expect(ShapeEditor.snapped(0.70, to: []) == 0.69)
    #expect(ShapeEditor.snapped(0.66, to: []) == 2.0 / 3)
    #expect(ShapeEditor.snapped(0.43, to: [0.42]) == 0.42)
    #expect(ShapeEditor.snapped(0.43, to: []) == 0.43)
    var editor = ShapeEditor.new(orientation: .landscape)
    _ = editor.cut(from: CGPoint(x: 0.7, y: 0), to: CGPoint(x: 0.7, y: 1), size: screen, snapping: false)
    #expect(abs(editor.shape.partition.seats[0].width - 0.7) < 0.0001)
}

@Test func splitHalvesTheLongerSideAndOtherSwapsDirection() {
    var wide = ShapeEditor.new(orientation: .landscape)
    #expect(wide.split(0, other: false, size: screen) == nil)
    #expect(near(wide.shape.partition.seats, columns))
    var turned = ShapeEditor.new(orientation: .landscape)
    #expect(turned.split(0, other: true, size: screen) == nil)
    #expect(near(turned.shape.partition.seats, [unit(0, 0, 1, 0.5), unit(0, 0.5, 1, 0.5)]))
}

@Test func gridCutsOneSeatIntoRowsAndColumns() {
    var editor = editor(columns, [.inUse, .next])
    #expect(editor.grid(1, rows: 2, columns: 2) == nil)
    #expect(editor.shape.partition.seats.count == 5)
    #expect(editor.shape.partition.seats[1].isNearly(unit(0.5, 0, 0.25, 0.5)))
}

@Test func gridRefusesASeventhSeat() {
    var editor = editor(columns, [.inUse, .next])
    #expect(editor.grid(0, rows: 3, columns: 2) == .tooMany)
    #expect(editor.shape.partition.seats == columns)
}

@Test func tooSmallASeatIsRefused() {
    var editor = editor([unit(0, 0, 0.15, 1), unit(0.15, 0, 0.85, 1)], [.inUse, .next])
    #expect(editor.split(0, other: false, size: CGSize(width: 100000, height: 10)) == .tooSmall)
    #expect(
        editor.cut(from: CGPoint(x: 0.97, y: 0), to: CGPoint(x: 0.97, y: 1), size: screen, snapping: false) == .tooSmall
    )
    #expect(!editor.canUndo)
}

@Test func aStrokeThatCrossesNothingSaysSo() {
    var editor = ShapeEditor.new(orientation: .landscape)
    #expect(
        editor.cut(from: CGPoint(x: 0.4, y: 0.5), to: CGPoint(x: 0.6, y: 0.5), size: screen, snapping: false)
            == .nothingCrossed)
}

@Test func joiningTwoNeighboursMakesOne() {
    var editor = editor(columns, [.next, .inUse])
    #expect(editor.join(0, 1) == nil)
    #expect(editor.shape.partition == .whole)
    #expect(editor.shape.rules == [.inUse])
}

@Test func joiningWhatIsNotARectangleIsRefusedAndNamesBoth() {
    let three = [unit(0, 0, 0.5, 1), unit(0.5, 0, 0.5, 0.5), unit(0.5, 0.5, 0.5, 0.5)]
    var editor = editor(three, [.inUse, .next, .next])
    #expect(editor.join(0, 1) == .notARectangle([0, 1]))
    #expect(editor.join(1, 1) == .notARectangle([1, 1]))
    #expect(editor.shape.partition.seats == three)
}

@Test func aJoinedSeatKeepsTheFirstRule() {
    let three = [unit(0, 0, 0.5, 1), unit(0.5, 0, 0.5, 0.5), unit(0.5, 0.5, 0.5, 0.5)]
    var editor = editor(three, [.inUse, .empty, .next])
    #expect(editor.join(2, 1) == nil)
    #expect(editor.shape.rules == [.inUse, .next])
}

@Test func movingADividerMovesEverySeatOnIt() throws {
    let three = [unit(0, 0, 0.5, 1), unit(0.5, 0, 0.5, 0.5), unit(0.5, 0.5, 0.5, 0.5)]
    var editor = editor(three, [.inUse, .next, .next])
    let upright = try #require(editor.dividers.first { $0.axis == .horizontal })
    #expect(upright.position == 0.5 && upright.before == [0] && upright.after == [1, 2])
    #expect(editor.move(upright, to: 0.7, snapping: true) == nil)
    #expect(
        near(editor.shape.partition.seats, [unit(0, 0, 0.69, 1), unit(0.69, 0, 0.31, 0.5), unit(0.69, 0.5, 0.31, 0.5)]))
    let level = try #require(editor.dividers.first { $0.axis == .vertical })
    #expect(level.before == [1] && level.after == [2])
    #expect(editor.move(level, to: 0.95, snapping: false) == .tooSmall)
}

@Test func theSeatInUseMovesButIsNeverRemoved() {
    var editor = editor(columns, [.inUse, .next])
    editor.setRule(.empty, for: 0)
    #expect(editor.shape.rules == [.inUse, .next])
    editor.setRule(.inUse, for: 1)
    #expect(editor.shape.rules == [.next, .inUse])
}

@Test func aRefusedEditLeavesShapeAndHistoryAlone() {
    var editor = editor(columns, [.inUse, .next])
    editor.setRule(.empty, for: 1)
    editor.undo()
    #expect(editor.canRedo)
    _ = editor.grid(0, rows: 4, columns: 4)
    #expect(editor.canRedo && !editor.canUndo)
}

@Test func undoAndRedoRestoreRulesToo() {
    var editor = editor(columns, [.inUse, .next])
    editor.setRule(.kind(.terminal, orNext: false), for: 1)
    _ = editor.join(0, 1)
    editor.selected = 0
    editor.undo()
    #expect(editor.shape.rules == [.inUse, .kind(.terminal, orNext: false)])
    editor.undo()
    #expect(editor.shape.rules == [.inUse, .next])
    editor.redo()
    editor.redo()
    #expect(editor.shape.partition == .whole)
}

@Test func theSelectionNeverPointsAtAGoneSeat() {
    var editor = editor(columns, [.inUse, .next])
    editor.selected = 1
    _ = editor.join(0, 1)
    #expect(editor.selected == 0)
}

@Test func aCutThatWouldMakeASeventhSeatSaysSo() {
    var editor = ShapeEditor.new(orientation: .landscape)
    _ = editor.grid(0, rows: 2, columns: 3)
    #expect(editor.shape.partition.seats.count == 6)
    #expect(
        editor.cut(from: CGPoint(x: 0, y: 0.25), to: CGPoint(x: 1, y: 0.25), size: screen, snapping: false)
            == .tooMany)
    #expect(editor.shape.partition.seats.count == 6)
}
