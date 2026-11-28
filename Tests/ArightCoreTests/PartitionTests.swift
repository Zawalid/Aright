import CoreGraphics
import Foundation
import Testing

@testable import ArightCore

func unit(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> CGRect { CGRect(x: x, y: y, width: w, height: h) }

private let left = unit(0, 0, 0.6, 1)
private let top = unit(0.6, 0, 0.4, 0.5)
private let bottom = unit(0.6, 0.5, 0.4, 0.5)

@Test func rectanglesBecomeATree() throws {
    let partition = try #require(Partition(seats: [left, top, bottom]))
    let frames = partition.tree().frames(in: unit(0, 0, 1000, 1000), gap: 0)
    #expect(frames[0] == unit(0, 0, 600, 1000))
    #expect(frames[1] == unit(600, 0, 400, 500))
    #expect(frames[2] == unit(600, 500, 400, 500))
}

@Test func seatNumbersFollowTheListNotThePlace() throws {
    let partition = try #require(Partition(seats: [bottom, left, top]))
    let frames = partition.tree().frames(in: unit(0, 0, 1000, 1000), gap: 0)
    #expect(frames[0] == unit(600, 500, 400, 500))
    #expect(frames[1] == unit(0, 0, 600, 1000))
}

@Test func oneSeatFillsTheScreen() {
    #expect(Partition.whole.seats == [unit(0, 0, 1, 1)])
    #expect(Partition.whole.tree() == .seat(0))
}

@Test func aPinwheelHasNoStraightCut() {
    let pinwheel = [
        unit(0, 0, 0.6, 0.4), unit(0.6, 0, 0.4, 0.6), unit(0.4, 0.6, 0.6, 0.4), unit(0, 0.4, 0.4, 0.6),
        unit(0.4, 0.4, 0.2, 0.2),
    ]
    #expect(Partition(seats: pinwheel) == nil)
}

@Test func holesAndOverlapsAreRefused() {
    #expect(Partition(seats: [left, top]) == nil)
    #expect(Partition(seats: [left, top, top]) == nil)
    #expect(Partition(seats: [unit(0, 0, 0.5, 1)]) == nil)
    #expect(Partition(seats: []) == nil)
}

@Test func limitsAreEnforced() {
    let seven = (0..<7).map { unit(CGFloat($0) / 7, 0, 1.0 / 7, 1) }
    #expect(Partition(seats: seven) == nil)
    #expect(Partition(seats: [unit(0, 0, 0.05, 1), unit(0.05, 0, 0.95, 1)]) == nil)
    #expect(Partition(seats: [unit(0, 0, 0.1, 1), unit(0.1, 0, 0.9, 1)]) != nil)
}

@Test func aDecodedShapeIsCheckedAgain() throws {
    let good = try #require(Partition(seats: [left, top, bottom]))
    let data = try JSONEncoder().encode(good)
    #expect(try JSONDecoder().decode(Partition.self, from: data) == good)
    let bad = try JSONEncoder().encode(["seats": [left, top]])
    #expect(throws: DecodingError.self) { try JSONDecoder().decode(Partition.self, from: bad) }
}
