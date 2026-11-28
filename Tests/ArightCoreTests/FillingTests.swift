import CoreGraphics
import Foundation
import Testing

@testable import ArightCore

/// A big left half, then a tall right quarter, then two small quarters stacked.
private let four = [unit(0, 0, 0.5, 1), unit(0.5, 0, 0.25, 1), unit(0.75, 0, 0.25, 0.5), unit(0.75, 0.5, 0.25, 0.5)]

func userShape(
    _ rules: [SeatRule], seats: [CGRect], orientation: Orientation = .landscape, inCycle: Bool = true,
    id: UUID = UUID()
) -> UserShape {
    UserShape(
        id: id, name: "Desk", partition: Partition(seats: seats) ?? .whole, rules: rules, inCycle: inCycle,
        orientation: orientation)
}

private func fill(
    _ rules: [SeatRule], _ apps: [String], seats: [CGRect] = four,
    preferences: [String: AppPreference] = [:]
) -> Filled {
    let windows = apps.enumerated().map { window(UInt32($0.offset + 1), $0.element) }
    return Filling.fill(
        userShape(rules, seats: seats), windows: windows, preference: { preferences[$0] ?? .either },
        kind: AppKind.guess)
}

private func pairs(_ filled: Filled) -> [[UInt32]] { filled.seats.map { [UInt32($0.seat), $0.window.raw] } }

private let chrome = "com.google.Chrome"
private let safari = "com.apple.Safari"
private let terminal = "com.apple.Terminal"

@Test func theWindowInUseTakesItsSeatEvenWhenSmall() {
    let result = fill([.next, .next, .inUse, .next], ["a", "b", "c", "d"])
    #expect(pairs(result).first == [2, 1])
}

@Test func anAppSeatTakesThatAppsMostRecentWindow() {
    let result = fill([.inUse, .app(chrome, orNext: false), .empty, .empty], ["a", "b", chrome, chrome])
    #expect(pairs(result) == [[0, 1], [1, 3]])
    #expect(result.waiting == [id(2), id(4)])
}

@Test func appsAreSeatedBeforeKinds() {
    let rules: [SeatRule] = [.inUse, .kind(.browser, orNext: false), .app(chrome, orNext: false), .empty]
    let result = fill(rules, ["a", chrome, safari])
    #expect(pairs(result) == [[0, 1], [1, 3], [2, 2]])
}

@Test func anUnmatchedSeatFallsBackOrStaysEmpty() {
    let rules: [SeatRule] = [.inUse, .app(chrome, orNext: true), .kind(.terminal, orNext: false), .empty]
    let result = fill(rules, ["a", "b", "c"])
    #expect(pairs(result) == [[0, 1], [1, 2]])
    #expect(result.waiting == [id(3)])
}

@Test func preferenceOnlyDecidesWhichChosenWindowSitsWhere() {
    // Seat 2 is small, seat 1 is tall. The two most recent are chosen; the third waits whatever it prefers.
    let rules: [SeatRule] = [.inUse, .next, .next, .empty]
    let result = fill(
        rules, ["a", "likes-small", "likes-tall", "also-tall"],
        preferences: [
            "likes-small": .small, "likes-tall": .tall, "also-tall": .tall,
        ])
    #expect(pairs(result) == [[0, 1], [1, 3], [2, 2]])
    #expect(result.waiting == [id(4)])
}

@Test func emptySeatsStayEmptyAndTheRestWait() {
    let result = fill([.inUse, .empty, .empty, .next], ["a", "b", "c"])
    #expect(pairs(result) == [[0, 1], [3, 2]])
    #expect(result.waiting == [id(3)])
}

@Test func offeredNeedsEnoughWindowsAndItsOrientation() {
    let shape = userShape([.inUse, .next, .empty, .app(chrome, orNext: false)], seats: four)
    #expect(!shape.isOffered(windows: 1, orientation: .landscape))
    #expect(shape.isOffered(windows: 2, orientation: .landscape))
    #expect(!shape.isOffered(windows: 2, orientation: .portrait))
}

@Test func aShapeWithoutExactlyOneSeatInUseIsNotValid() {
    #expect(userShape([.inUse, .next, .next, .next], seats: four).isValid)
    #expect(!userShape([.next, .next, .next, .next], seats: four).isValid)
    #expect(!userShape([.inUse, .inUse, .next, .next], seats: four).isValid)
    #expect(!userShape([.inUse], seats: four).isValid)
}

@Test func noWindowsFillNothing() {
    #expect(fill([.inUse, .next, .next, .next], []).seats.isEmpty)
}

@Test func kindsAreGuessedFromTheBundle() {
    #expect(AppKind.guess(bundleID: chrome) == .browser)
    #expect(AppKind.guess(bundleID: "com.microsoft.VSCode") == .editor)
    #expect(AppKind.guess(bundleID: "com.anthropic.claudefordesktop") == .aiChat)
    #expect(AppKind.guess(bundleID: terminal) == .terminal)
    #expect(AppKind.guess(bundleID: "com.apple.finder") == .filesAndNotes)
    #expect(AppKind.guess(bundleID: "com.example.app") == nil)
}
