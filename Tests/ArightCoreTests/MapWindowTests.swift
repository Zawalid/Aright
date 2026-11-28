import Testing

@testable import ArightCore

@Test(arguments: [
    (4, 0, 7, 0..<4), (10, 0, 7, 0..<7), (10, 5, 7, 2..<9), (10, 9, 7, 3..<10), (0, 0, 7, 0..<0),
])
func mapShowsAWindowAroundTheCurrentShape(count: Int, current: Int, limit: Int, expected: Range<Int>) {
    #expect(MapWindow.visible(count: count, current: current, limit: limit) == expected)
}
