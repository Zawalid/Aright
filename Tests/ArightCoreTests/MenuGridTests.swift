import Testing

@testable import ArightCore

private func at(_ row: Int, _ column: Int) -> MenuGrid.Place { MenuGrid.Place(row: row, column: column) }

// A strip of three shapes, two keys of which the second cannot be used, a row with nothing to use, and one thing.
private let rows = [[true, true, true], [true, false], [false], [true]]

@Test func theFirstArrowLandsAtTheTopOrTheBottom() {
    #expect(MenuGrid.move(from: nil, .down, in: rows) == at(0, 0))
    #expect(MenuGrid.move(from: nil, .right, in: rows) == at(0, 0))
    #expect(MenuGrid.move(from: nil, .up, in: rows) == at(3, 0))
    #expect(MenuGrid.move(from: nil, .left, in: rows) == at(3, 0))
}

@Test func downAndUpGoByRowsAndKeepToTheNearestColumn() {
    #expect(MenuGrid.move(from: at(0, 2), .down, in: rows) == at(1, 0))
    #expect(MenuGrid.move(from: at(1, 0), .down, in: rows) == at(3, 0))
    #expect(MenuGrid.move(from: at(3, 0), .down, in: rows) == at(0, 0))
    #expect(MenuGrid.move(from: at(0, 0), .up, in: rows) == at(3, 0))
}

@Test func leftAndRightStayInTheRowAndGoRound() {
    #expect(MenuGrid.move(from: at(0, 0), .right, in: rows) == at(0, 1))
    #expect(MenuGrid.move(from: at(0, 0), .left, in: rows) == at(0, 2))
    #expect(MenuGrid.move(from: at(1, 0), .right, in: rows) == at(1, 0))
}

@Test func aPlaceThatIsGoneStartsAgain() {
    #expect(MenuGrid.move(from: at(9, 0), .down, in: rows) == at(0, 0))
    #expect(MenuGrid.move(from: at(0, 7), .right, in: rows) == at(0, 0))
}

@Test func withNothingToUseThereIsNoPlace() {
    #expect(MenuGrid.move(from: nil, .down, in: [[false], []]) == nil)
    #expect(MenuGrid.move(from: at(0, 0), .up, in: []) == nil)
}
