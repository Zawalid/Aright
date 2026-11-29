import Testing

@testable import ArightCore

private func pixels(_ colours: [(UInt8, UInt8, UInt8, UInt8, Int)]) -> [UInt8] {
    colours.flatMap { colour in Array([[colour.0, colour.1, colour.2, colour.3]].joined()).repeated(colour.4) }
}

extension Array where Element == UInt8 {
    fileprivate func repeated(_ times: Int) -> [UInt8] { (0..<times).flatMap { _ in self } }
}

@Test func theStrongestColourOfAnIconIsItsTint() {
    let icon = pixels([(230, 90, 40, 255, 60), (255, 255, 255, 255, 30), (20, 90, 220, 255, 10)])
    #expect(IconTint.dominant(rgba: icon) == IconTint.Colour(red: 230, green: 90, blue: 40))
}

@Test func aGreyIconHasNoTint() {
    let icon = pixels([(30, 30, 32, 255, 50), (200, 200, 204, 255, 50), (250, 20, 20, 255, 1)])
    #expect(IconTint.dominant(rgba: icon) == nil)
}

@Test func seeThroughPixelsDoNotCount() {
    let icon = pixels([(250, 20, 20, 40, 80), (20, 180, 60, 255, 20)])
    #expect(IconTint.dominant(rgba: icon) == IconTint.Colour(red: 20, green: 180, blue: 60))
    #expect(IconTint.dominant(rgba: []) == nil)
}
