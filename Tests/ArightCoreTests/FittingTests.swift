import CoreGraphics
import Testing

@testable import ArightCore

private func fit(
    _ seated: [ManagedWindow] = [claude, browser, finder], minimums: [WindowID: CGSize] = [:],
    shape: ShapeID = .threeDefault, area: CGRect = square, gap: CGFloat = 0, beyond: [WindowID] = [],
    preferred: ShapeID? = nil
) -> Arrangement {
    Fitting.plan(
        PlanRequest(seated: seated, preferences: referencePreferences, area: area, shape: shape, gap: gap),
        candidatesBeyondSeats: beyond, minimums: minimums, preferredShape: { _ in preferred })
}

private func size(_ w: CGFloat, _ h: CGFloat) -> CGSize { CGSize(width: w, height: h) }

@Test func columnNeighbourShrinks() {
    let a = fit(minimums: [finder.id: size(0, 400)])
    #expect(a.frame(of: finder) == CGRect(x: 690, y: 0, width: 310, height: 400))
    #expect(a.frame(of: browser) == CGRect(x: 690, y: 400, width: 310, height: 600))
}

@Test func columnWidens() {
    let a = fit(minimums: [browser.id: size(400, 0)])
    #expect(a.frame(of: claude) == CGRect(x: 0, y: 0, width: 600, height: 1000))
    #expect(a.frame(of: browser)?.width == 400)
    #expect(a.frame(of: finder)?.width == 400)
}

@Test func minimumsHoldWithAGap() {
    let a = fit(minimums: [browser.id: size(400, 750)], gap: 24)
    #expect(a.frame(of: browser)?.width == 400)
    #expect(a.frame(of: browser)?.height == 750)
}

@Test func bigStopsAtHalf() {
    let a = fit([claude, finder, browser], minimums: [browser.id: size(600, 0)])
    #expect(a.shape == .builtIn(.twoDefault))
    #expect(a.waiting == [browser.id])
    #expect(
        a.frames([claude, finder]) == [
            CGRect(x: 0, y: 0, width: 690, height: 1000), CGRect(x: 690, y: 0, width: 310, height: 1000),
        ])
}

@Test func droppedWindowsGoToTheFrontOfWaiting() {
    let a = fit(
        [claude, finder, browser], minimums: [browser.id: size(600, 0)], beyond: [notes.id])
    #expect(a.waiting == [browser.id, notes.id])
}

@Test func focusedNarrowsOthers() {
    let a = fit(minimums: [claude.id: size(800, 0)])
    #expect(a.frame(of: claude)?.width == 800)
    #expect(a.frame(of: browser)?.width == 200)
    #expect(a.waiting.isEmpty)
}

@Test func focusedNeverDropped() {
    let all = Dictionary(uniqueKeysWithValues: [claude, browser, finder].map { ($0.id, size(900, 900)) })
    let a = fit(minimums: all)
    #expect(a.shape == .builtIn(.oneFull))
    #expect(a.placements.map(\.window) == [claude.id])
    #expect(a.waiting == [browser.id, finder.id])
}

@Test func focusedLargerThanScreen() {
    let a = fit([claude], minimums: [claude.id: size(2000, 2000)], shape: .oneFull)
    #expect(a.frame(of: claude) == square)
}

@Test func centeredWindowGrowsToItsMinimum() {
    let a = fit([claude], minimums: [claude.id: size(950, 100)], shape: .oneCentered)
    #expect(a.frame(of: claude) == CGRect(x: 25, y: 50, width: 950, height: 900))
}

@Test func smallerCountUsesThePreferredShape() {
    let a = fit([claude, finder, browser], minimums: [browser.id: size(600, 0)], preferred: .twoHalves)
    #expect(a.shape == .builtIn(.twoHalves))
}

@Test func tinyAreaAndGap() {
    let a = fit(area: CGRect(x: 0, y: 0, width: 120, height: 90), gap: 24)
    #expect(a.placements.first?.window == claude.id)
    for p in a.placements {
        #expect(p.frame.width > 0 && p.frame.height > 0)
        #expect(p.frame.width >= 24 && p.frame.height >= 18, "\(p.frame)")
    }
}

@Test func noMinimumsMatchesPlanner() {
    for shape in ShapeCatalog.shapes(count: 3, orientation: .landscape, preferred: nil) {
        #expect(fit(shape: shape, gap: 4) == arrange(shape, gap: 4))
    }
}

@Test func onlyTheWindowThatCannotFitIsLeftOut() {
    // The middle window insists on more room than any box of three gives it; the last one is fine.
    let a = fit([claude, browser, finder], minimums: [browser.id: size(900, 0)], beyond: [notes.id])
    #expect(a.placements.map(\.window).contains(claude.id))
    #expect(a.placements.map(\.window).contains(finder.id))
    #expect(!a.placements.map(\.window).contains(browser.id))
    #expect(a.waiting == [browser.id, notes.id])
}

@Test func theLastWindowGoesFirstWhenLeavingItOutIsEnough() {
    let a = fit([claude, finder, browser], minimums: [browser.id: size(600, 0)])
    #expect(a.placements.map(\.window) == [claude.id, finder.id])
    #expect(a.waiting == [browser.id])
}

@Test func twoWindowsThatCannotFitAreBothLeftOutInTheOrderTheyCame() {
    let big = size(900, 0)
    let a = fit([claude, browser, finder, notes], minimums: [browser.id: big, notes.id: big])
    #expect(a.placements.map(\.window) == [claude.id, finder.id])
    #expect(a.waiting == [browser.id, notes.id])
}
