import Testing

@testable import ArightCore

private let coral = IconTint.Pixel(red: 0.85, green: 0.41, blue: 0.29, alpha: 1)
private let white = IconTint.Pixel(red: 1, green: 1, blue: 1, alpha: 1)
private let grey = IconTint.Pixel(red: 0.5, green: 0.52, blue: 0.54, alpha: 1)
private let clearBlue = IconTint.Pixel(red: 0, green: 0, blue: 1, alpha: 0)
private let green = IconTint.Pixel(red: 0.15, green: 0.76, blue: 0.35, alpha: 1)

private func close(_ color: IconTint.Color, _ pixel: IconTint.Pixel) -> Bool {
    abs(color.red - pixel.red) < 0.02 && abs(color.green - pixel.green) < 0.02 && abs(color.blue - pixel.blue) < 0.02
}

@Test func theColouredPartOfAnIconWinsOverWhite() {
    let pixels = Array(repeating: white, count: 60) + Array(repeating: coral, count: 40)
    #expect(close(IconTint.dominant(pixels), coral))
}

@Test func theLargestHueWins() {
    let pixels = Array(repeating: green, count: 50) + Array(repeating: coral, count: 20)
    #expect(close(IconTint.dominant(pixels), green))
}

@Test func aColourlessIconIsNeutral() {
    #expect(IconTint.dominant(Array(repeating: grey, count: 100)) == IconTint.neutral)
    #expect(IconTint.dominant([]) == IconTint.neutral)
}

@Test func transparentPixelsDoNotCount() {
    let pixels = Array(repeating: clearBlue, count: 90) + Array(repeating: coral, count: 10)
    #expect(close(IconTint.dominant(pixels), coral))
}

@Test func aSpeckOfColourDoesNotTintAGreyIcon() {
    let pixels = Array(repeating: grey, count: 97) + Array(repeating: coral, count: 3)
    #expect(IconTint.dominant(pixels) == IconTint.neutral)
}
