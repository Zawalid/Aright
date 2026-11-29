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

private func stroke(_ x0: CGFloat, _ y0: CGFloat, _ x1: CGFloat, _ y1: CGFloat) -> (CGPoint, CGPoint) {
    (CGPoint(x: x0, y: y0), CGPoint(x: x1, y: y1))
}

@Test func aDrawnLineCutsEveryBoxItCrossesByHalf() {
    var editor = editor(columns, [.inUse, .next])
    // Across all of the left box and 40% of the right one.
    let (from, to) = stroke(0, 0.4, 0.7, 0.4)
    #expect(editor.cut(from: from, to: to, size: screen, snapping: false) == nil)
    #expect(near(editor.shape.partition.seats, [unit(0, 0, 0.5, 0.4), unit(0, 0.4, 0.5, 0.6), columns[1]]))
    #expect(editor.shape.rules == [.inUse, .next, .next])
}

@Test func theLinesDirectionIsJudgedOnTheScreenAndItsPlaceSnaps() {
    var level = ShapeEditor.new(orientation: .landscape)
    #expect(
        level.cut(from: stroke(0, 0.48, 1, 0.54).0, to: stroke(0, 0.48, 1, 0.54).1, size: screen, snapping: true) == nil
    )
    #expect(near(level.shape.partition.seats, [unit(0, 0, 1, 0.5), unit(0, 0.5, 1, 0.5)]))
    // Further down in fractions, but further across in points.
    var wide = ShapeEditor.new(orientation: .landscape)
    let (from, to) = stroke(0.1, 0.2, 0.9, 0.9)
    #expect(wide.cut(from: from, to: to, size: CGSize(width: 3000, height: 1000), snapping: false) == nil)
    #expect(wide.shape.partition.seats.first?.width == 1)
}

@Test func theCutCanBeSeenBeforeItIsMade() throws {
    let editor = editor(columns, [.inUse, .next])
    let (from, to) = stroke(0.7, 0.05, 0.72, 0.95)
    let cut = try #require(editor.proposedCut(from: from, to: to, size: screen, snapping: true))
    #expect(cut.axis == .horizontal && abs(cut.position - 0.71) < 0.02 && cut.seats == [1])
    #expect(editor.proposedCut(from: from, to: stroke(0, 0, 0.7, 0.1).1, size: screen, snapping: true) == nil)
    #expect(editor.shape.partition.seats.count == 2)
}

@Test func aLineThatCannotCutSaysWhy() {
    var short = ShapeEditor.new(orientation: .landscape)
    let (from, to) = stroke(0.4, 0.5, 0.6, 0.5)
    #expect(short.cut(from: from, to: to, size: screen, snapping: false) == .nothingCrossed)
    var edge = ShapeEditor.new(orientation: .landscape)
    let edgewise = stroke(0.97, 0, 0.97, 1)
    #expect(edge.cut(from: edgewise.0, to: edgewise.1, size: screen, snapping: false) == .tooSmall)
    var full = editor(
        (0..<6).map { unit(CGFloat($0 % 3) / 3, CGFloat($0 / 3) / 2, 1.0 / 3, 0.5) },
        [.inUse] + Array(repeating: .next, count: 5))
    let level = stroke(0, 0.25, 1, 0.25)
    #expect(full.cut(from: level.0, to: level.1, size: screen, snapping: false) == .tooMany)
    #expect(!short.canUndo && !edge.canUndo && !full.canUndo)
}
