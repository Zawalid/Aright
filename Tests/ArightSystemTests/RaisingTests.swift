import ArightCore
import Testing

@testable import ArightSystem

private let a = WindowID(raw: 1)
private let b = WindowID(raw: 2)
private let c = WindowID(raw: 3)

@Test func focusAlreadyInFrontIsRaisedLast() {
    #expect(
        Raising.steps(frontToBack: [a, b, c], focus: a, focusIsInFront: true)
            == [.raise(c), .raise(b), .raise(a), .makeMain(a)])
}

@Test func anotherAppComesForwardFirst() {
    #expect(
        Raising.steps(frontToBack: [a, b], focus: a, focusIsInFront: false)
            == [.bringAppForward(a), .raise(b), .raise(a), .makeMain(a)])
}

@Test func withoutAFocusNothingIsActivated() {
    #expect(Raising.steps(frontToBack: [a, b], focus: nil, focusIsInFront: false) == [.raise(b), .raise(a)])
}

@Test func nothingToRaise() {
    #expect(Raising.steps(frontToBack: [], focus: nil, focusIsInFront: true).isEmpty)
}
