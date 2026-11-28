import CoreGraphics
import Testing

@testable import ArightSystem

@Test func primaryScreenFlipsOntoItself() {
    let screen = CGRect(x: 0, y: 0, width: 1000, height: 1000)
    #expect(Screens.flipped(screen, primaryHeight: 1000) == screen)
}

@Test func screenAboveThePrimaryGetsNegativeY() {
    let above = CGRect(x: 0, y: 1000, width: 1000, height: 800)
    #expect(Screens.flipped(above, primaryHeight: 1000) == CGRect(x: 0, y: -800, width: 1000, height: 800))
}

@Test func menuBarEndsUpAtTheTop() {
    let visible = CGRect(x: 0, y: 60, width: 1000, height: 915)
    #expect(Screens.flipped(visible, primaryHeight: 1000) == CGRect(x: 0, y: 25, width: 1000, height: 915))
}

@Test func windowBelongsToTheScreenItMostlyCovers() {
    let screens = [
        CGRect(x: 0, y: 0, width: 1000, height: 1000), CGRect(x: 1000, y: 0, width: 1000, height: 1000),
    ]
    #expect(Screens.index(of: CGRect(x: 900, y: 0, width: 400, height: 100), in: screens) == 1)
    #expect(Screens.index(of: CGRect(x: 5000, y: 0, width: 10, height: 10), in: screens) == nil)
}
