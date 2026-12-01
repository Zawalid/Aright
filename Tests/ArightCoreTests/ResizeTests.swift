import CoreGraphics
import Foundation
import Testing

@testable import ArightCore

private let chrome = "com.google.Chrome"

private let four = [claude, browser, finder, notes]
private let three = [claude, browser, finder]

private func near(_ a: CGFloat, _ b: CGFloat) -> Bool { abs(a - b) < 0.0001 }

// MARK: The lines of a shape

@Test func everyLineOfAShapeCanBeFound() {
    let handles = arrange(.threeDefault, three).tree.handles()
    #expect(handles.count == 2)
    let main = handles.first { $0.path.isEmpty }
    #expect(main?.axis == .horizontal && near(main?.position ?? 0, 0.69))
    let small = handles.first { $0.path == [1] }
    #expect(small?.axis == .vertical && near(small?.position ?? 0, 0.30))
    // The line between the small windows runs across the column only.
    #expect(near(small?.span.lowerBound ?? 0, 0.69) && near(small?.span.upperBound ?? 0, 1))
}

@Test func aGridHasALineForEveryEdge() {
    #expect(arrange(.fourGrid, four).tree.handles().count == 3)
    #expect(arrange(.threeColumns, three).tree.handles().count == 2)
    #expect(arrange(.sixMiddle, [claude, browser, finder, notes, window(5), window(6)]).tree.handles().count >= 4)
    #expect(arrange(.oneFull, [claude]).tree.handles().isEmpty)
    #expect(arrange(.oneCentered, [claude]).tree.handles().isEmpty)
}

@Test func aLineKnowsItsNeighbours() {
    let handle = arrange(.threeColumns, three).tree.handles().first { $0.index == 0 }
    #expect(near(handle?.before ?? 0, 0.5) && near(handle?.after ?? 0, 0.25))
    #expect(handle?.key == "r")
}

@Test func sizesChangeOnlyTheSplitTheyNameAndOnlyWhenTheyFit() {
    let tree = arrange(.fourGrid, four).tree
    let changed = tree.applying(["r.0": [0.3, 0.7]])
    #expect(changed != tree)
    #expect(changed.handles().first { $0.key == "r.0" }.map { near($0.position, 0.3) } == true)
    #expect(changed.handles().first { $0.key == "r.1" }.map { near($0.position, 0.5) } == true)
    // Wrong number of parts, a sum that is not one, a part with no room, a path that is not there: all ignored.
    #expect(tree.applying(["r.0": [0.3, 0.3, 0.4]]) == tree)
    #expect(tree.applying(["r.0": [0.3, 0.3]]) == tree)
    #expect(tree.applying(["r.0": [0, 1]]) == tree)
    #expect(tree.applying(["r.9": [0.5, 0.5]]) == tree)
}

@Test func theKeyOfAPathReadsBack() {
    #expect(LayoutNode.key([]) == "r")
    #expect(LayoutNode.key([1, 0]) == "r.1.0")
}

// MARK: Planning with sizes

private func plan(_ shape: ShapeID, _ seated: [ManagedWindow], sizes: [String: [CGFloat]]) -> Arrangement {
    Planner.arrange(
        PlanRequest(
            seated: seated, preferences: referencePreferences, area: square, shape: shape, gap: 0, sizes: sizes))
}

@Test func theColumnOfSmallWindowsTakesItsSizes() {
    let a = plan(.fourDefault, four, sizes: ["r.1": [0.5, 0.25, 0.25]])
    let heights = a.placements.dropFirst().map(\.frame.height).sorted()
    #expect(heights == [250, 250, 500])
}

@Test func theMainWidthOfAShapeComesFromItsOwnSettingNotFromSizes() {
    let a = plan(.threeDefault, three, sizes: ["r": [0.3, 0.7]])
    #expect(a.frame(of: claude)?.width == 690)
}

@Test func otherShapesTakeTheirRootSizes() {
    let a = plan(.threeColumns, three, sizes: ["r": [0.2, 0.4, 0.4]])
    #expect(a.frame(of: claude)?.width == 200)
}

// MARK: Saved sizes

@Test func sizesAreSavedPerShapeAndCanBeCleared() {
    let suite = Suite()
    let store = suite.store()
    #expect(store.shapeSizes(for: .fourGrid).isEmpty)
    store.setShapeSizes(["r.0": [0.3, 0.7]], for: .fourGrid)
    #expect(store.shapeSizes(for: .fourGrid) == ["r.0": [0.3, 0.7]])
    #expect(store.shapeSizes(for: .fourHalf).isEmpty)
    #expect(suite.store().shapeSizes(for: .fourGrid) == ["r.0": [0.3, 0.7]])
    store.setShapeSizes(nil, for: .fourGrid)
    #expect(suite.store().shapeSizes(for: .fourGrid).isEmpty)
}

@Test func savedSizesThatCannotBeUsedAreDropped() {
    let suite = Suite()
    let store = suite.store()
    store.setShapeSizes(
        ["r.0": [0.0, 1.0], "r.1": [0.4, 0.6], "bad": [0.5, 0.5], "r.2": [0.5, 0.2]], for: .fourGrid)
    #expect(store.shapeSizes(for: .fourGrid) == ["r.1": [0.4, 0.6]])
}

// MARK: Dragging on the desk

@MainActor
private struct Table {
    let suite = Suite()
    let store: DefaultsStore
    let system: FakeWindowSystem
    let model: CanvasModel

    init(_ windows: [RawWindow]) {
        store = suite.store()
        system = FakeWindowSystem(windows, focused: 1)
        let engine = Engine(system: system, store: store)
        model = CanvasModel(engine: engine, system: system, store: store)
    }

    static func three() -> [RawWindow] { [raw(1, "claude"), raw(2, chrome), raw(3, "com.apple.finder")] }

    func state() async throws -> CanvasState {
        await model.refresh()
        return try #require(model.state)
    }
}

@MainActor @Test func theDeskOffersEveryLineButTheMainOneIsMarked() async throws {
    let state = try await Table(Table.three()).state()
    let handles = Desk.handles(state)
    #expect(handles.count == 2)
    #expect(handles.filter { Desk.isMain($0, in: state) }.count == 1)
    #expect(Desk.handles(try await Table([raw(1)]).state()).isEmpty)
}

@MainActor @Test func aSmallWindowsLineMovesWhereItIsDragged() async throws {
    let state = try await Table(Table.three()).state()
    let handle = try #require(Desk.handles(state).first { !Desk.isMain($0, in: state) })
    let result = try #require(Desk.resize(state, handle, to: 0.5, snapping: false))
    #expect(near(result.position, 0.5))
    #expect(zip(result.fractions, [0.5, 0.5]).allSatisfy { near($0, $1) })
    // Drawn as it would be, with the seats where the line leaves them.
    let tiles = Desk.tiles(state, mode: .arranged, tree: result.tree)
    let top = try #require(tiles.first { $0.seat == 1 })
    #expect(abs(top.frame.height - 0.5) < 0.01)
}

@MainActor @Test func aLineStopsWhereAWindowCannotShrinkAnyMore() async throws {
    let table = Table(Table.three())
    // Finder sits on top of the column; it will not go under 400 points high.
    table.store.learnMinimum(CGSize(width: 0, height: 400), for: "com.apple.finder")
    let state = try await table.state()
    let handle = try #require(Desk.handles(state).first { !Desk.isMain($0, in: state) })
    let result = try #require(Desk.resize(state, handle, to: 0.1, snapping: false))
    #expect(result.position >= 0.4 - 0.001)
    #expect(result.held)
}

@MainActor @Test func aLineKeepsEveryWindowAUsableSize() async throws {
    let state = try await Table(Table.three()).state()
    let handle = try #require(Desk.handles(state).first { !Desk.isMain($0, in: state) })
    let low = try #require(Desk.resize(state, handle, to: 0.0, snapping: false))
    let high = try #require(Desk.resize(state, handle, to: 1.0, snapping: false))
    #expect(low.position >= 0.09 && high.position <= 0.91)
}

@MainActor @Test func linesSnapToHalvesAndThirdsUnlessToldNot() async throws {
    let state = try await Table(Table.three()).state()
    let handle = try #require(Desk.handles(state).first { !Desk.isMain($0, in: state) })
    #expect(near(try #require(Desk.resize(state, handle, to: 0.51, snapping: true)).position, 0.5))
    #expect(near(try #require(Desk.resize(state, handle, to: 0.33, snapping: true)).position, 1.0 / 3))
    #expect(near(try #require(Desk.resize(state, handle, to: 0.42, snapping: true)).position, 0.42))
    #expect(near(try #require(Desk.resize(state, handle, to: 0.51, snapping: false)).position, 0.51))
}

@MainActor @Test func theMainLineStillKeepsToTheMainWidthRules() async throws {
    let state = try await Table(Table.three()).state()
    let main = try #require(Desk.handles(state).first { Desk.isMain($0, in: state) })
    let result = try #require(Desk.resize(state, main, to: 0.95, snapping: false))
    #expect(near(result.position, 0.8))
}

@MainActor @Test func draggingASmallLineIsRememberedForThatShape() async throws {
    let table = Table(Table.three())
    let state = try await table.state()
    let handle = try #require(Desk.handles(state).first { !Desk.isMain($0, in: state) })
    await table.model.resize(handle, to: 0.45)
    let after = try #require(table.model.state)
    let moved = try #require(Desk.handles(after).first { !Desk.isMain($0, in: after) })
    #expect(near(moved.position, 0.45))
    #expect(after.isResized)
    #expect(table.store.shapeSizes(for: .threeDefault)["r.1"] != nil)
    // The main width is its own setting and was left alone.
    #expect(after.mainShare == 0.69)
}

@MainActor @Test func draggingTheMainLineSetsTheMainWidth() async throws {
    let table = Table(Table.three())
    let state = try await table.state()
    let main = try #require(Desk.handles(state).first { Desk.isMain($0, in: state) })
    await table.model.resize(main, to: 0.6)
    #expect(table.store.mainShare(count: 3) == 0.6)
}

@MainActor @Test func resetSizesGoesBackToTheShapesOwn() async throws {
    let table = Table(Table.three())
    let state = try await table.state()
    let handle = try #require(Desk.handles(state).first { !Desk.isMain($0, in: state) })
    await table.model.resize(handle, to: 0.45)
    await table.model.resetSizes()
    let after = try #require(table.model.state)
    #expect(!after.isResized)
    #expect(table.store.shapeSizes(for: .threeDefault).isEmpty && table.store.mainShare(count: 3) == 0.69)
}

@MainActor @Test func aShapeWithNoMainWidthResizesItsFirstLineToo() async throws {
    let table = Table(Table.three())
    let first = try await table.state()
    let columns = try #require(first.map?.entries.first { $0.shape == .builtIn(.threeColumns) })
    await table.model.pick(columns)
    let state = try await table.state()
    let handle = try #require(Desk.handles(state).first { $0.index == 0 })
    #expect(!Desk.isMain(handle, in: state))
    await table.model.resize(handle, to: 0.4)
    let after = try #require(table.model.state)
    #expect(near(try #require(after.seats.first).frame.width, 0.4))
}

@MainActor @Test func oneLineCanGoBackWithoutTheOthers() async throws {
    let table = Table(Table.three())
    let state = try await table.state()
    let small = try #require(Desk.handles(state).first { !Desk.isMain($0, in: state) })
    let main = try #require(Desk.handles(state).first { Desk.isMain($0, in: state) })
    await table.model.resize(small, to: 0.45)
    await table.model.resize(main, to: 0.6)
    let moved = try #require(table.model.state)
    let line = try #require(Desk.handles(moved).first { !Desk.isMain($0, in: moved) })
    await table.model.resetSize(line)
    let after = try #require(table.model.state)
    #expect(table.store.shapeSizes(for: .threeDefault).isEmpty)
    #expect(table.store.mainShare(count: 3) == 0.6)
    #expect(!Desk.handles(after).contains { !Desk.isMain($0, in: after) && near($0.position, 0.45) })
    let first = try #require(Desk.handles(after).first { Desk.isMain($0, in: after) })
    await table.model.resetSize(first)
    #expect(table.store.mainShare(count: 3) == 0.69)
}
