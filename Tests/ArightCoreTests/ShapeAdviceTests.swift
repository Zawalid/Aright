import CoreGraphics
import Foundation
import Testing

@testable import ArightCore

private let screen = CGSize(width: 1600, height: 1000)
private let chrome = "com.google.Chrome"
private let noteApp = "com.apple.Notes"
private let halves = [unit(0, 0, 0.5, 1), unit(0.5, 0, 0.5, 1)]

private func shape(_ rules: [SeatRule], _ seats: [CGRect] = halves) -> UserShape {
    userShape(rules, seats: seats)
}

@Test func aBoxTooNarrowForItsAppIsWarnedAbout() {
    let found = ShapeAdvice.warnings(
        shape([.inUse, .app(chrome, orNext: true)]), area: screen,
        minimum: { $0 == chrome ? CGSize(width: 900, height: 0) : nil })
    #expect(found == [.tooNarrow(seat: 1, app: chrome, needs: 900, has: 800)])
}

@Test func aBoxTooLowForItsAppIsWarnedAboutToo() {
    let found = ShapeAdvice.warnings(
        shape([.inUse, .app(chrome, orNext: false)], [unit(0, 0, 1, 0.8), unit(0, 0.8, 1, 0.2)]), area: screen,
        minimum: { _ in CGSize(width: 0, height: 400) })
    #expect(found == [.tooShort(seat: 1, app: chrome, needs: 400, has: 200)])
}

@Test func boxesThatFitOrNameNoAppAreLeftAlone() {
    let found = ShapeAdvice.warnings(
        shape([.inUse, .app(chrome, orNext: true)]), area: screen,
        minimum: { _ in CGSize(width: 700, height: 300) })
    #expect(found.isEmpty)
    #expect(
        ShapeAdvice.warnings(shape([.inUse, .next]), area: screen, minimum: { _ in CGSize(width: 5000, height: 5000) })
            .isEmpty)
    #expect(
        ShapeAdvice.warnings(shape([.inUse, .app(chrome, orNext: true)]), area: screen, minimum: { _ in nil }).isEmpty)
}

@Test func twoBoxesAskingForTheSameAppAreNoted() {
    let rules: [SeatRule] = [.inUse, .app(noteApp, orNext: true), .app(noteApp, orNext: false)]
    let seats = [unit(0, 0, 0.5, 1), unit(0.5, 0, 0.5, 0.5), unit(0.5, 0.5, 0.5, 0.5)]
    let found = ShapeAdvice.warnings(shape(rules, seats), area: screen, minimum: { _ in nil })
    #expect(found == [.sameApp(seats: [1, 2], app: noteApp)])
}

@Test func theWindowsNeededAreTheBoxesThatMustBeFilled() {
    #expect(ShapeAdvice.windowsNeeded(shape([.inUse, .next])) == 2)
    #expect(ShapeAdvice.windowsNeeded(shape([.inUse, .empty])) == 1)
    #expect(ShapeAdvice.windowsNeeded(shape([.inUse, .app(chrome, orNext: false)])) == 1)
    #expect(ShapeAdvice.windowsNeeded(shape([.inUse, .app(chrome, orNext: true)])) == 2)
}

@MainActor @Test func aShapeCanBeFilledWithTheWindowsOnTheScreen() async {
    let suite = Suite()
    let first = userShape([.inUse, .app(chrome, orNext: false)], seats: halves)
    let file = FileManager.default.temporaryDirectory.appendingPathComponent("aright-adv-\(UUID().uuidString).json")
    let library = ShapeLibrary(file: file)
    _ = library.save(first)
    let system = FakeWindowSystem([raw(1, "claude"), raw(2, chrome), raw(3, noteApp)], focused: 1)
    let model = ShapesModel(
        library: library, system: system, preference: { _ in .either }, kind: { _ in nil },
        minimum: { _ in CGSize(width: 100, height: 100) })
    _ = suite
    await model.appear()
    #expect(model.windows.map(\.id.raw) == [1, 2, 3])
    let filled = model.filled(first)
    #expect(filled.seats.map(\.window.raw) == [1, 2])
    #expect(filled.waiting.map(\.raw) == [3])
    #expect(model.minimumSize(for: chrome) == CGSize(width: 100, height: 100))
}
