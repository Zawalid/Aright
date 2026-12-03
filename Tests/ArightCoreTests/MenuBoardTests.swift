import CoreGraphics
import Testing

@testable import ArightCore

private func aWindow(_ id: UInt32, _ bundleID: String) -> ManagedWindow { raw(id, bundleID).window }

private let left = CGRect(x: 0, y: 0, width: 0.6, height: 1)
private let right = CGRect(x: 0.6, y: 0, width: 0.4, height: 1)
private let top = CGRect(x: 0, y: 0, width: 1, height: 0.5)
private let bottom = CGRect(x: 0, y: 0.5, width: 1, height: 0.5)

private func state(ignored: [ManagedWindow] = []) -> CanvasState {
    let one = aWindow(1, "a")
    let two = aWindow(2, "b")
    let map = ShapeMap(
        entries: [
            MapEntry(shape: .builtIn(.twoDefault), seats: [left, right], windows: [one.id, two.id]),
            MapEntry(shape: .builtIn(.twoHalves), seats: [top, bottom], windows: [two.id, one.id]),
        ], current: 0, group: 1, groups: 1, windows: [one.id, two.id])
    return CanvasState(
        trusted: true, screens: [], screen: nil,
        seats: [
            CanvasSeat(window: one, index: 0, frame: left, preference: .either),
            // A line moved by hand: the plan is no longer quite what the shape alone would do.
            CanvasSeat(window: two, index: 1, frame: CGRect(x: 0.7, y: 0, width: 0.3, height: 1), preference: .either),
        ], waiting: [], map: map, mainShare: nil, gap: 0, canPutBack: false, ignored: ignored)
}

@Test func theBoardShowsThePlanUntilAnotherShapeIsPointedAt() {
    let plan = [left, CGRect(x: 0.7, y: 0, width: 0.3, height: 1)]
    #expect(MenuBoard.boxes(state(), peek: nil).map(\.frame) == plan)
    #expect(MenuBoard.boxes(state(), peek: 0).map(\.frame) == plan)
    let other = MenuBoard.boxes(state(), peek: 1)
    #expect(other.map(\.frame) == [top, bottom])
    #expect(other.map(\.window.id.raw) == [2, 1])
    #expect(other.map(\.isLead) == [true, false])
}

@Test func anIgnoredAppIsListedOnceHoweverManyWindowsItHas() {
    let ignored = [aWindow(3, "c"), aWindow(4, "d"), aWindow(5, "c")]
    #expect(MenuBoard.ignored(state(ignored: ignored)).map(\.bundleID) == ["c", "d"])
}
