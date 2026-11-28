import CoreGraphics
import Testing

@testable import ArightCore

@Test(arguments: [Orientation.landscape, .portrait])
func oneWindowShapes(orientation: Orientation) {
    #expect(ShapeCatalog.shapes(count: 1, orientation: orientation, preferred: nil) == [.oneFull, .oneCentered])
}

@Test func landscapeShapes() {
    let list = { ShapeCatalog.shapes(count: $0, orientation: .landscape, preferred: nil) }
    #expect(list(2) == [.twoDefault, .twoHalves, .twoMirrored])
    #expect(list(3) == [.threeDefault, .threeColumns, .threeMirrored, .threeTop])
    #expect(list(4) == [.fourDefault, .fourHalf, .fourTop, .fourGrid])
}

@Test(arguments: [2, 3, 4])
func portraitShapes(count: Int) {
    #expect(
        ShapeCatalog.shapes(count: count, orientation: .portrait, preferred: nil)
            == [.portraitTop, .portraitBottom, .portraitBands])
}

@Test func preferredShapeLeads() {
    #expect(
        ShapeCatalog.shapes(count: 3, orientation: .landscape, preferred: .threeTop)
            == [.threeTop, .threeDefault, .threeColumns, .threeMirrored])
    #expect(
        ShapeCatalog.shapes(count: 3, orientation: .landscape, preferred: .fourTop).first == .threeDefault)
}

@Test func orientationFromArea() {
    #expect(Orientation(area: CGRect(x: 0, y: 0, width: 900, height: 1600)) == .portrait)
    #expect(Orientation(area: CGRect(x: 0, y: 0, width: 1000, height: 1000)) == .landscape)
}

@Test func pressingAgainWalksOnFromThePreferredShape() {
    #expect(
        ShapeCatalog.shapes(count: 3, orientation: .landscape, preferred: .threeColumns)
            == [.threeColumns, .threeMirrored, .threeTop, .threeDefault])
}

@Test func fiveAndSixShapes() {
    let list = { ShapeCatalog.shapes(count: $0, orientation: .landscape, preferred: nil) }
    #expect(list(5) == [.fiveGrid, .fiveMiddle, .fiveTop])
    #expect(list(6) == [.sixMiddle, .sixGrid, .sixTop])
    #expect(list(9) == list(6))
    #expect(
        ShapeCatalog.shapes(count: 6, orientation: .portrait, preferred: nil)
            == [.portraitTop, .portraitBottom, .portraitBands])
}
