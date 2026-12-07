import CoreGraphics
import Testing

@testable import ArightCore

private let window = CGSize(width: 1000, height: 700)
private let card = CGSize(width: 340, height: 300)

@Test func aCardWithNothingToPointAtIsCentred() {
    let at = TourPlacement.card(beside: nil, in: window, card: card)
    #expect(at == CGPoint(x: 330, y: 200))
}

@Test func aCardStandsToTheRightOfAPartWhenThereIsRoom() {
    let hole = CGRect(x: 10, y: 100, width: 200, height: 40)
    let at = TourPlacement.card(beside: hole, in: window, card: card)
    #expect(at.x == hole.maxX + 18)
    #expect(at.y >= 16 && at.y + card.height <= window.height - 16)
}

@Test func aCardStandsToTheLeftWhenNothingFitsOnTheRight() {
    let hole = CGRect(x: 800, y: 300, width: 180, height: 40)
    let at = TourPlacement.card(beside: hole, in: window, card: card)
    #expect(at.x + card.width + 18 == hole.minX)
}

@Test func aCardGoesBelowOrAboveAWidePartThatLeavesNoSide() {
    let wide = CGRect(x: 20, y: 40, width: 960, height: 100)
    let below = TourPlacement.card(beside: wide, in: window, card: card)
    #expect(below.y == wide.maxY + 18)
    let low = CGRect(x: 20, y: 560, width: 960, height: 100)
    let above = TourPlacement.card(beside: low, in: window, card: card)
    #expect(above.y + card.height + 18 == low.minY)
}

@Test func aCardNeverLeavesTheWindowWhateverIsPointedAt() {
    for hole in [
        CGRect(x: 0, y: 0, width: 50, height: 20), CGRect(x: 950, y: 680, width: 50, height: 20),
        CGRect(x: 0, y: 650, width: 240, height: 50),
    ] {
        let at = TourPlacement.card(beside: hole, in: window, card: card)
        #expect(at.x >= 16 && at.y >= 16)
        #expect(at.x + card.width <= window.width - 16 && at.y + card.height <= window.height - 16)
    }
}

@Test func aCardBesideAPartPutAwayOffTheLeftStaysInTheWindow() {
    let away = CGRect(x: -260, y: 100, width: 240, height: 40)
    let at = TourPlacement.card(beside: away, in: window, card: card)
    #expect(at.x >= 16 && at.x + card.width <= window.width - 16)
}
