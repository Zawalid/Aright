import CoreGraphics
import Testing

@testable import ArightCore

private func r(_ x: CGFloat, _ y: CGFloat = 0, _ w: CGFloat = 400, _ h: CGFloat = 300) -> CGRect {
    CGRect(x: x, y: y, width: w, height: h)
}

private func move(_ window: UInt32, _ from: CGRect, _ to: CGRect) -> Move {
    Move(window: id(window), from: from, to: to)
}

@Test func originalSurvivesASecondPress() {
    var history = History()
    history.record([move(1, r(10), r(0))], order: [id(1)])
    history.record([move(1, r(1), r(500))], order: [id(1)])
    #expect(history.take(alive: [id(1)], screens: [mainScreen])?.frames == [id(1): r(10)])
}

@Test func handMovedWindowGetsANewOriginal() {
    var history = History()
    history.record([move(1, r(10), r(0))], order: [id(1)])
    history.record([move(1, r(40), r(500))], order: [id(1)])
    #expect(history.take(alive: [id(1)], screens: [mainScreen])?.frames == [id(1): r(40)])
}

@Test func refusedSizeCountsAsStillWhereLeft() {
    var history = History()
    history.record([move(1, r(10), r(0, 0, 200, 300))], order: [id(1)])
    history.settle([id(1): r(0, 0, 350, 300)])
    history.record([move(1, r(0, 0, 350, 300), r(500))], order: [id(1)])
    #expect(history.take(alive: [id(1)], screens: [mainScreen])?.frames == [id(1): r(10)])
}

@Test func takingEmptiesTheHistory() {
    var history = History()
    #expect(history.isEmpty)
    history.record([move(1, r(10), r(0))], order: [id(1)])
    #expect(!history.isEmpty)
    #expect(history.take(alive: [id(1)], screens: [mainScreen]) != nil)
    #expect(history.isEmpty)
    #expect(history.take(alive: [id(1)], screens: [mainScreen]) == nil)
}

@Test func closedWindowsAreLeftOut() {
    var history = History()
    history.record([move(1, r(10), r(0)), move(2, r(20), r(500))], order: [id(2), id(1)])
    let restoration = history.take(alive: [id(1)], screens: [mainScreen])
    #expect(restoration?.frames == [id(1): r(10)])
    #expect(restoration?.order == [id(1)])
}

@Test func nothingLeftGivesNil() {
    var history = History()
    history.record([move(1, r(10), r(0))], order: [id(1)])
    #expect(history.take(alive: [], screens: [mainScreen]) == nil)
    #expect(history.isEmpty)
}

@Test func originalOnARemovedScreenComesBack() {
    var history = History()
    history.record([move(1, r(1700, 900, 1400, 300), r(0))], order: [id(1)])
    let frame = history.take(alive: [id(1)], screens: [mainScreen])?.frames[id(1)]
    #expect(frame == r(0, 700, 1000, 300))
}

@Test func windowMostlyOnScreenIsLeftWhereItWas() {
    var history = History()
    history.record([move(1, r(-100), r(0))], order: [id(1)])
    #expect(history.take(alive: [id(1)], screens: [mainScreen])?.frames == [id(1): r(-100)])
}

@Test func orderIsTheOneBeforeTheFirstPress() {
    var history = History()
    history.record([move(1, r(10), r(0))], order: [id(2), id(1)])
    history.record([move(1, r(0), r(500))], order: [id(1), id(3), id(2)])
    #expect(history.take(alive: [id(1), id(2), id(3)], screens: [mainScreen])?.order == [id(2), id(1), id(3)])
}

@Test func onlyWindowsStillWhereTheyWereLeftAreTaken() {
    var history = History()
    let (from, to) = (CGRect(x: 0, y: 0, width: 100, height: 100), CGRect(x: 200, y: 0, width: 100, height: 100))
    history.record([Move(window: id(1), from: from, to: to), Move(window: id(2), from: from, to: to)], order: [])
    let current = [id(1): to.offsetBy(dx: 1, dy: 0), id(2): to.offsetBy(dx: 9, dy: 0)]
    let restoration = history.takeUntouched(current, screens: [mainScreen])
    #expect(restoration?.frames == [id(1): from])
    #expect(history.isEmpty)
}
