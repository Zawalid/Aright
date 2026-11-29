import Testing

@testable import ArightCore

@Test func theArrowsMoveThroughWhatCanBeChosen() {
    let enabled = [true, false, true, true]
    #expect(MenuCursor.move(from: nil, by: 1, enabled: enabled) == 0)
    #expect(MenuCursor.move(from: nil, by: -1, enabled: enabled) == 3)
    #expect(MenuCursor.move(from: 0, by: 1, enabled: enabled) == 2)
    #expect(MenuCursor.move(from: 2, by: -1, enabled: enabled) == 0)
    #expect(MenuCursor.move(from: 3, by: 1, enabled: enabled) == 0)
    #expect(MenuCursor.move(from: 0, by: -1, enabled: enabled) == 3)
}

@Test func withNothingToChooseNothingIsChosen() {
    #expect(MenuCursor.move(from: nil, by: 1, enabled: [false, false]) == nil)
    #expect(MenuCursor.move(from: 5, by: 1, enabled: []) == nil)
}

@Test func aPlaceThatIsGoneStartsOver() {
    #expect(MenuCursor.move(from: 9, by: 1, enabled: [true, true]) == 0)
}
