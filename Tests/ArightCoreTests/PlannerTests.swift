import CoreGraphics
import Testing

@testable import ArightCore

let claude = window(1, "claude")
let browser = window(2, "browser")
let finder = window(3, "finder")
let notes = window(4, "notes")
let referencePreferences: [WindowID: AppPreference] = [browser.id: .tall, finder.id: .small]

let square = CGRect(x: 0, y: 0, width: 1000, height: 1000)

func arrange(
    _ shape: ShapeID, _ seated: [ManagedWindow] = [claude, browser, finder],
    preferences: [WindowID: AppPreference] = referencePreferences, area: CGRect = square, gap: CGFloat = 0
) -> Arrangement {
    Planner.arrange(PlanRequest(seated: seated, preferences: preferences, area: area, shape: shape, gap: gap))
}

extension Arrangement {
    func frame(of window: ManagedWindow) -> CGRect? {
        placements.first { $0.window == window.id }?.frame
    }

    /// Frames in the order of the windows given.
    func frames(_ windows: [ManagedWindow]) -> [CGRect] {
        windows.compactMap { frame(of: $0) }
    }
}

private func r(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> CGRect {
    CGRect(x: x, y: y, width: w, height: h)
}

private let columnCases: [([AppPreference], [Int], [CGFloat])] = [
    ([.either], [0], [1]),
    ([.small], [0], [1]),
    ([.tall, .small], [1, 0], [0.30, 0.70]),
    ([.either, .tall], [1, 0], [0.60, 0.40]),
    ([.either, .either], [0, 1], [0.5, 0.5]),
    ([.small, .small], [0, 1], [0.5, 0.5]),
    ([.tall, .tall], [0, 1], [0.5, 0.5]),
    ([.either, .small, .tall], [1, 0, 2], [0.24, 0.38, 0.38]),
    ([.either, .tall, .either], [1, 0, 2], [0.44, 0.28, 0.28]),
    ([.small, .small, .either], [0, 1, 2], [1.0 / 3, 1.0 / 3, 1.0 / 3]),
]

@Test(arguments: columnCases)
func columnRules(preferences: [AppPreference], order: [Int], shares: [CGFloat]) {
    let result = Planner.column(preferences)
    #expect(result.map(\.index) == order)
    #expect(result.count == shares.count)
    for (got, want) in zip(result.map(\.share), shares) { #expect(abs(got - want) < 0.0001) }
}

@Test func referenceCase() {
    let a = arrange(.threeDefault)
    #expect(a.frame(of: claude) == r(0, 0, 690, 1000))
    #expect(a.frame(of: finder) == r(690, 0, 310, 300))
    #expect(a.frame(of: browser) == r(690, 300, 310, 700))
    #expect(a.placements.first { $0.seat == 0 }?.window == claude.id)
    #expect(a.waiting.isEmpty)
}

@Test func referenceCaseWithGap() {
    let a = arrange(.threeDefault, gap: 4)
    #expect(a.frame(of: claude) == r(4, 4, 684, 992))
    #expect(a.frame(of: finder) == r(692, 4, 304, 294))
    #expect(a.frame(of: browser) == r(692, 302, 304, 694))
}

@Test func areaOffsetIsRespected() {
    let a = arrange(.threeDefault, area: r(1000, 30, 1000, 1000))
    #expect(a.frame(of: claude) == r(1000, 30, 690, 1000))
}

@Test func oneWindowShapesFrames() {
    #expect(arrange(.oneFull, [claude]).frames([claude]) == [square])
    #expect(arrange(.oneCentered, [claude], gap: 24).frames([claude]) == [r(100, 50, 800, 900)])
}

@Test func twoWindowShapes() {
    let two = [claude, finder]
    #expect(arrange(.twoDefault, two).frames(two) == [r(0, 0, 690, 1000), r(690, 0, 310, 1000)])
    #expect(arrange(.twoHalves, two).frames(two) == [r(0, 0, 500, 1000), r(500, 0, 500, 1000)])
    #expect(arrange(.twoMirrored, two).frames(two) == [r(310, 0, 690, 1000), r(0, 0, 310, 1000)])
}

@Test func threeWindowShapes() {
    let three = [claude, browser, finder]
    #expect(
        arrange(.threeColumns).frames(three) == [r(0, 0, 500, 1000), r(500, 0, 250, 1000), r(750, 0, 250, 1000)])
    #expect(
        arrange(.threeMirrored).frames(three) == [r(310, 0, 690, 1000), r(0, 300, 310, 700), r(0, 0, 310, 300)])
    #expect(arrange(.threeTop).frames(three) == [r(0, 0, 1000, 650), r(0, 650, 500, 350), r(500, 650, 500, 350)])
}

@Test func fourWindowShapes() {
    let four = [claude, browser, finder, notes]
    let a = arrange(.fourDefault, four, preferences: [finder.id: .small])
    #expect(
        a.frames(four)
            == [r(0, 0, 690, 1000), r(690, 240, 310, 380), r(690, 0, 310, 240), r(690, 620, 310, 380)])
    #expect(
        arrange(.fourHalf, four).frames(four)
            == [r(0, 0, 500, 1000), r(500, 0, 500, 333), r(500, 333, 500, 334), r(500, 667, 500, 333)])
    #expect(
        arrange(.fourTop, four).frames(four)
            == [r(0, 0, 1000, 650), r(0, 650, 333, 350), r(333, 650, 334, 350), r(667, 650, 333, 350)])
    #expect(
        arrange(.fourGrid, four).frames(four)
            == [r(0, 0, 500, 500), r(500, 0, 500, 500), r(0, 500, 500, 500), r(500, 500, 500, 500)])
}

@Test func portraitSideBySide() {
    let tall = r(0, 0, 1000, 1600)
    let three = [claude, browser, finder]
    #expect(
        arrange(.portraitTop, area: tall).frames(three)
            == [r(0, 0, 1000, 960), r(0, 960, 500, 640), r(500, 960, 500, 640)])
    #expect(
        arrange(.portraitBottom, area: tall).frames(three)
            == [r(0, 640, 1000, 960), r(0, 0, 500, 640), r(500, 0, 500, 640)])
}

@Test func portraitStacksNarrowOthers() {
    let narrow = r(0, 0, 900, 1600)
    let three = [claude, browser, finder]
    #expect(
        arrange(.portraitTop, area: narrow).frames(three)
            == [r(0, 0, 900, 960), r(0, 1152, 900, 448), r(0, 960, 900, 192)])
}

@Test func portraitBands() {
    let tall = r(0, 0, 900, 1500)
    #expect(
        arrange(.portraitBands, area: tall).frames([claude, browser, finder])
            == [r(0, 0, 900, 500), r(0, 500, 900, 500), r(0, 1000, 900, 500)])
}

@Test func shapeForAnotherCountFallsBack() {
    #expect(arrange(.fourGrid, [claude, finder]).shape == .builtIn(.twoDefault))
}

@Test(arguments: [CGFloat(0), 24])
func framesStayInsideAndApart(gap: CGFloat) {
    let all = [claude, browser, finder, notes]
    for orientation in [Orientation.landscape, .portrait] {
        let area = orientation == .landscape ? r(0, 25, 1512, 900) : r(0, 25, 900, 1500)
        for count in 1...4 {
            for shape in ShapeCatalog.shapes(count: count, orientation: orientation, preferred: nil) {
                let a = arrange(shape, Array(all.prefix(count)), area: area, gap: gap)
                #expect(a.placements.count == count, "\(shape)")
                for p in a.placements {
                    #expect(area.contains(p.frame), "\(shape) \(p.frame)")
                }
                for (i, p) in a.placements.enumerated() {
                    for q in a.placements.dropFirst(i + 1) {
                        let overlap = p.frame.intersection(q.frame)
                        #expect(overlap.isNull || overlap.isEmpty, "\(shape)")
                    }
                }
            }
        }
    }
}

private let six = (1...6).map { window(UInt32($0), "app\($0)") }

private func plain(_ shape: ShapeID, _ count: Int) -> [CGRect] {
    let seated = Array(six.prefix(count))
    return arrange(shape, seated, preferences: [:]).frames(seated)
}

@Test func fiveWindowShapes() {
    #expect(
        plain(.fiveGrid, 5)
            == [
                r(0, 0, 600, 1000), r(600, 0, 200, 500), r(600, 500, 200, 500), r(800, 0, 200, 500),
                r(800, 500, 200, 500),
            ])
    #expect(
        plain(.fiveMiddle, 5)
            == [
                r(250, 0, 500, 1000), r(0, 0, 250, 500), r(0, 500, 250, 500), r(750, 0, 250, 500),
                r(750, 500, 250, 500),
            ])
    #expect(
        plain(.fiveTop, 5)
            == [
                r(0, 0, 1000, 650), r(0, 650, 250, 350), r(250, 650, 250, 350), r(500, 650, 250, 350),
                r(750, 650, 250, 350),
            ])
}

@Test func sixWindowShapes() {
    #expect(
        plain(.sixMiddle, 6)
            == [
                r(250, 0, 500, 1000), r(0, 0, 250, 500), r(0, 500, 250, 500), r(750, 0, 250, 333),
                r(750, 333, 250, 334), r(750, 667, 250, 333),
            ])
    #expect(
        plain(.sixGrid, 6)
            == [
                r(0, 0, 333, 500), r(333, 0, 334, 500), r(667, 0, 333, 500), r(0, 500, 333, 500),
                r(333, 500, 334, 500), r(667, 500, 333, 500),
            ])
    #expect(
        plain(.sixTop, 6)
            == [
                r(0, 0, 1000, 600), r(0, 600, 200, 400), r(200, 600, 200, 400), r(400, 600, 200, 400),
                r(600, 600, 200, 400), r(800, 600, 200, 400),
            ])
}

@Test(arguments: [CGFloat(0), 24])
func fiveAndSixStayInsideAndApart(gap: CGFloat) {
    for area in [r(0, 25, 1512, 900), r(0, 25, 900, 1500)] {
        for count in 5...6 {
            let orientation = Orientation(area: area)
            for shape in ShapeCatalog.shapes(count: count, orientation: orientation, preferred: nil) {
                let a = arrange(shape, Array(six.prefix(count)), preferences: [:], area: area, gap: gap)
                #expect(a.placements.count == count, "\(shape)")
                #expect(a.placements.allSatisfy { area.contains($0.frame) }, "\(shape)")
                for (i, p) in a.placements.enumerated() {
                    for q in a.placements.dropFirst(i + 1) {
                        let overlap = p.frame.intersection(q.frame)
                        #expect(overlap.isNull || overlap.isEmpty, "\(shape)")
                    }
                }
            }
        }
    }
}
