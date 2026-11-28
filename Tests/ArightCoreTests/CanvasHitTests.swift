import CoreGraphics
import Testing

@testable import ArightCore

private let size = CGSize(width: 1000, height: 500)
private let shape = userShape([.inUse, .next], seats: [unit(0, 0, 0.5, 1), unit(0.5, 0, 0.5, 1)])

private func hit(_ x: CGFloat, _ y: CGFloat) -> CanvasHit {
    CanvasHit.at(CGPoint(x: x, y: y), editor: ShapeEditor(shape: shape), size: size)
}

@Test func aNumberBadgeIsInTheSeatsCorner() {
    #expect(hit(20, 20) == .badge(0))
    #expect(hit(520, 20) == .badge(1))
}

@Test func aLineBetweenSeatsCanBeGrabbed() {
    guard case .divider(let divider) = hit(504, 250) else {
        Issue.record("not a divider")
        return
    }
    #expect(divider.position == 0.5)
}

@Test func elsewhereIsTheSeatItself() {
    #expect(hit(200, 250) == .seat(0))
    #expect(hit(800, 250) == .seat(1))
    #expect(hit(1200, 250) == .nothing)
}
