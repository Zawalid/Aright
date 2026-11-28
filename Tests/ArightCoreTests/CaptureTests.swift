import CoreGraphics
import Testing

@testable import ArightCore

private let top = unit(0.6, 0, 0.4, 0.5)
private let bottom = unit(0.6, 0.5, 0.4, 0.5)

@Test func nearEdgesAreSharedAndGapsClosed() throws {
    let frames = [unit(0.01, 0.01, 0.57, 0.98), top, bottom]
    let seats = try Capture.partition(frames).get().seats
    #expect(seats[0].minX == 0 && seats[0].minY == 0 && seats[0].maxY == 1)
    #expect(abs(seats[0].maxX - seats[1].minX) < 0.0001)
    #expect(abs(seats[1].minX - 0.59) < 0.0001)
}

@Test func windowsHangingOffTheScreenAreCutToIt() throws {
    let seats = try Capture.partition([unit(-0.2, 0, 0.8, 1), unit(0.6, 0, 0.6, 1)]).get().seats
    #expect(seats.count == 2)
    #expect(seats[0].isNearly(unit(0, 0, 0.6, 1)) && seats[1].isNearly(unit(0.6, 0, 0.4, 1)))
}

@Test func overlappingWindowsCannotBecomeAShape() {
    #expect(Capture.partition([unit(0, 0, 0.6, 1), unit(0.4, 0, 0.6, 1)]) == .failure(.notStraightCuts))
}

@Test func uncoveredSpaceCannotBecomeAShape() {
    #expect(Capture.partition([unit(0, 0, 0.6, 1)]) == .failure(.notStraightCuts))
}

@Test func tooManyOrTooSmallIsSaidSo() {
    let seven = (0..<7).map { unit(CGFloat($0) / 7, 0, 1.0 / 7, 1) }
    #expect(Capture.partition(seven) == .failure(.tooMany))
    #expect(Capture.partition([unit(0, 0, 0.07, 1), unit(0.07, 0, 0.93, 1)]) == .failure(.tooSmall))
    #expect(Capture.partition([]) == .failure(.notStraightCuts))
}
