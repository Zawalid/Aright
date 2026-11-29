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

@Test func splittingSideBySideOrTopAndBottomHalvesTheSeat() {
    var wide = ShapeEditor.new(orientation: .landscape)
    #expect(wide.split(0, sideBySide: true) == nil)
    #expect(near(wide.shape.partition.seats, columns))
    #expect(wide.shape.rules == [.inUse, .next])
    #expect(wide.split(1, sideBySide: false) == nil)
    #expect(near(wide.shape.partition.seats, [columns[0], unit(0.5, 0, 0.5, 0.5), unit(0.5, 0.5, 0.5, 0.5)]))
}

@Test func splittingTooFarIsRefusedAndCanBeAskedFirst() {
    var narrow = editor([unit(0, 0, 0.15, 1), unit(0.15, 0, 0.85, 1)], [.inUse, .next])
    #expect(!narrow.canSplit(0, sideBySide: true))
    #expect(narrow.canSplit(0, sideBySide: false))
    #expect(narrow.split(0, sideBySide: true) == .tooSmall)
    var full = ShapeEditor.new(orientation: .landscape)
    for _ in 0..<5 { _ = full.split(0, sideBySide: full.shape.partition.seats[0].width >= 0.4) }
    #expect(full.shape.partition.seats.count == 6)
    #expect(!full.canSplit(1, sideBySide: true))
    #expect(full.split(1, sideBySide: true) == .tooMany)
}

@Test func removingASeatLetsItsNeighboursGrow() {
    let three = [unit(0, 0, 0.5, 1), unit(0.5, 0, 0.5, 0.5), unit(0.5, 0.5, 0.5, 0.5)]
    var editor = editor(three, [.inUse, .empty, .next])
    // The whole right column grows over the left seat, and the largest becomes the one in use.
    #expect(editor.remove(0) == nil)
    #expect(near(editor.shape.partition.seats, [unit(0, 0, 1, 0.5), unit(0, 0.5, 1, 0.5)]))
    #expect(editor.shape.rules == [.inUse, .next])
}

@Test func removingBetweenNeighboursKeepsTheirRules() {
    let three = [unit(0, 0, 0.5, 1), unit(0.5, 0, 0.5, 0.5), unit(0.5, 0.5, 0.5, 0.5)]
    var editor = editor(three, [.inUse, .empty, .next])
    #expect(editor.remove(2) == nil)
    #expect(near(editor.shape.partition.seats, columns))
    #expect(editor.shape.rules == [.inUse, .empty])
}

@Test func everySeatOfEveryTemplateCanBeRemoved() {
    for template in ShapeTemplate.allCases {
        let shape = template.shape(name: "x", orientation: .landscape)
        guard shape.partition.seats.count > 1 else { continue }
        for seat in shape.partition.seats.indices {
            var editor = ShapeEditor(shape: shape)
            #expect(editor.remove(seat) == nil, "\(template) \(seat)")
            #expect(editor.shape.isValid)
            #expect(editor.shape.partition.seats.count == shape.partition.seats.count - 1)
        }
    }
}

@Test func theLastSeatStays() {
    var editor = ShapeEditor.new(orientation: .landscape)
    #expect(editor.remove(0) == .lastSeat)
    #expect(!editor.canUndo)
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
    _ = editor.remove(7)
    #expect(editor.canRedo && !editor.canUndo)
}

@Test func undoAndRedoRestoreRulesToo() {
    var editor = editor(columns, [.inUse, .next])
    editor.setRule(.kind(.terminal, orNext: false), for: 1)
    _ = editor.remove(1)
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
    _ = editor.remove(1)
    #expect(editor.selected == nil)
}

@Test func templatesAreTurnedForAnUprightScreen() {
    let side = ShapeTemplate.side.shape(name: "Side", orientation: .portrait)
    #expect(side.orientation == .portrait)
    #expect(side.partition.seats[0].width == 1 && abs(side.partition.seats[0].height - 0.69) < 0.001)
    #expect(side.rules.first == .inUse)
}
