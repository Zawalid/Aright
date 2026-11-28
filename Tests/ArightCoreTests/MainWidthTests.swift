import CoreGraphics
import Foundation
import Testing

@testable import ArightCore

private func plan(_ shape: ShapeID, _ seated: [ManagedWindow], share: CGFloat) -> Arrangement {
    Planner.arrange(
        PlanRequest(
            seated: seated, preferences: referencePreferences, area: square, shape: shape, gap: 0, mainShare: share))
}

private let two = [claude, finder]
private let three = [claude, browser, finder]
private let four = [claude, browser, finder, notes]

@Test(arguments: [(ShapeID.twoDefault, two), (.threeDefault, three), (.fourDefault, four)])
func mainWidthSetsTheBigSeat(shape: ShapeID, seated: [ManagedWindow]) {
    let a = plan(shape, seated, share: 0.55)
    #expect(a.frame(of: claude) == CGRect(x: 0, y: 0, width: 550, height: 1000))
    for other in seated.dropFirst() {
        #expect(a.frame(of: other)?.minX == 550)
        #expect(a.frame(of: other)?.width == 450)
    }
}

@Test(arguments: [(ShapeID.twoMirrored, two), (.threeMirrored, three)])
func mirroredShapesUseTheSameWidth(shape: ShapeID, seated: [ManagedWindow]) {
    #expect(plan(shape, seated, share: 0.55).frame(of: claude) == CGRect(x: 450, y: 0, width: 550, height: 1000))
}

@Test(arguments: [(ShapeID.twoHalves, two), (.threeColumns, three), (.fourHalf, four)])
func otherShapesKeepTheirShares(shape: ShapeID, seated: [ManagedWindow]) {
    #expect(plan(shape, seated, share: 0.55).frame(of: claude)?.width == 500)
}

@Test func onlyTheMainColumnShapesHaveAMainWidth() {
    #expect(
        ShapeID.allCases.filter { $0.hasMainWidth }
            == [.twoDefault, .twoMirrored, .threeDefault, .threeMirrored, .fourDefault])
}

@Test func savedMainWidthIsPerCountAndClamped() {
    let suite = Suite()
    let store = suite.store()
    #expect(store.mainShare(count: 3) == 0.69)
    store.setMainShare(0.2, count: 3)
    #expect(store.mainShare(count: 3) == 0.5)
    store.setMainShare(0.95, count: 2)
    #expect(store.mainShare(count: 2) == 0.8)
    #expect(store.mainShare(count: 4) == 0.69)
    #expect(suite.store().mainShare(count: 3) == 0.5)
}

@Test func engineUsesTheSavedMainWidth() async {
    let suite = Suite()
    let store = suite.store()
    store.setMainShare(0.6, count: 3)
    let system = FakeWindowSystem(
        [raw(1, "claude"), raw(2, "com.google.Chrome"), raw(3, "com.apple.finder")], focused: 1)
    _ = await Engine(system: system, store: store).arrange()
    #expect(system.frame(1)?.width == 594)
}

@Test func aFallbackShapeUsesItsOwnCountsWidth() async {
    let suite = Suite()
    let store = suite.store()
    store.setMainShare(0.6, count: 2)
    store.learnMinimum(CGSize(width: 600, height: 0), for: "c")
    let system = FakeWindowSystem([raw(1, "a"), raw(2, "b"), raw(3, "c")], focused: 1)
    system.change(3) { $0.window.frame.size.width = 600 }
    _ = await Engine(system: system, store: store).arrange()
    #expect(system.frame(1)?.width == 594)
}
