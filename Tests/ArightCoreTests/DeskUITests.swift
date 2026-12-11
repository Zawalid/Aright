import CoreGraphics
import Foundation
import Testing

@testable import ArightCore

@MainActor
private func state(_ windows: [RawWindow] = [raw(1, "claude"), raw(2, "b"), raw(3, "c")]) async throws -> CanvasState {
    let suite = Suite()
    let store = suite.store()
    let system = FakeWindowSystem(windows, focused: windows.isEmpty ? nil : 1)
    let model = CanvasModel(engine: Engine(system: system, store: store), system: system, store: store)
    await model.refresh()
    return try #require(model.state)
}

@MainActor @Test func aHeldGripSurvivesARefresh() async throws {
    var ui = DeskUI(mode: .arranged, drag: DeskUI.Drag(share: 0.6, held: false))
    ui.reconcile(with: try await state())
    #expect(ui.drag?.share == 0.6)
}

@MainActor @Test func aReleasedGripLetsGoOnceTheWidthArrives() async throws {
    let current = try await state()
    var waiting = DeskUI(mode: .arranged, drag: DeskUI.Drag(share: 0.6, held: false, released: true))
    waiting.reconcile(with: current)
    #expect(waiting.drag != nil)
    var arrived = DeskUI(mode: .arranged, drag: DeskUI.Drag(share: 0.69, held: false, released: true))
    arrived.reconcile(with: current)
    #expect(arrived.drag == nil)
}

@MainActor @Test func aGripWithoutAWidthToSetLetsGo() async throws {
    var ui = DeskUI(mode: .arranged, drag: DeskUI.Drag(share: 0.6, held: false))
    ui.reconcile(with: try await state([raw(1)]))
    #expect(ui.drag == nil)
}

@MainActor @Test func aClosedOrPromotedWindowLosesItsCard() async throws {
    let current = try await state()
    let side = try #require(current.seats.last?.id)
    var kept = DeskUI(mode: .arranged, selected: side)
    kept.reconcile(with: current)
    #expect(kept.selected == side)
    var closed = DeskUI(mode: .arranged, selected: id(99))
    closed.reconcile(with: current)
    #expect(closed.selected == nil)
    var main = DeskUI(mode: .arranged, selected: id(1))
    main.reconcile(with: current)
    #expect(main.selected == nil)
}

@MainActor @Test func outlinesOfAVanishedShapeAreCleared() async throws {
    let three = try await state()
    var kept = DeskUI(peek: .shape(3))
    kept.reconcile(with: three)
    #expect(kept.peek == .shape(3))
    var gone = DeskUI(peek: .shape(3))
    gone.reconcile(with: try await state([raw(1)]))
    #expect(gone.peek == nil)
}

@MainActor @Test func anEmptyDeskClosesEverything() async throws {
    var ui = DeskUI(peek: .plan, selected: id(2))
    ui.reconcile(with: try await state([]))
    #expect(ui.peek == nil && ui.selected == nil)
}

@MainActor @Test func aReleasedGripLetsGoWhenTheSeatsChange() async throws {
    var ui = DeskUI(mode: .arranged, drag: DeskUI.Drag(share: 0.6, held: false, released: true, seats: 3))
    ui.reconcile(with: try await state([raw(1), raw(2)]))
    #expect(ui.drag == nil)
}

@MainActor @Test func aLineBeingDraggedSurvivesARefreshAndLetsGoWhenTheShapeArrives() async throws {
    let current = try await state()
    let handle = try #require(Desk.handles(current).first { !Desk.isMain($0, in: current) })
    let moved = try #require(Desk.resize(current, handle, to: 0.4, snapping: false))
    var held = DeskUI(
        mode: .arranged, drag: DeskUI.Drag(share: 0.5, held: false, handle: handle.id, tree: moved.tree))
    held.reconcile(with: current)
    #expect(held.drag != nil)
    var released = DeskUI(
        mode: .arranged,
        drag: DeskUI.Drag(share: 0.5, held: false, released: true, handle: handle.id, tree: moved.tree))
    released.reconcile(with: current)
    #expect(released.drag != nil)
    var landed = DeskUI(
        mode: .arranged,
        drag: DeskUI.Drag(share: 0.5, held: false, released: true, handle: handle.id, tree: current.tree))
    landed.reconcile(with: current)
    #expect(landed.drag == nil)
}

@MainActor @Test func aLineThatTheShapeNoLongerHasLetsGo() async throws {
    var ui = DeskUI(mode: .arranged, drag: DeskUI.Drag(share: 0.5, held: false, handle: "r.7:0"))
    ui.reconcile(with: try await state())
    #expect(ui.drag == nil)
}

private struct Own: ShapeProviding {
    var shapes: [UserShape]
}

@MainActor @Test func aPointedAtShapeThatCanBeUsedAgainIsLetGo() async throws {
    let four = userShape(
        [.inUse, .next, .next, .next],
        seats: [unit(0, 0, 0.4, 1), unit(0.4, 0, 0.6, 0.5), unit(0.4, 0.5, 0.3, 0.5), unit(0.7, 0.5, 0.3, 0.5)])
    let suite = Suite()
    let store = suite.store()
    func model(open: Int) async throws -> CanvasState {
        let windows = (1...open).map { raw(UInt32($0), "app\($0)") }
        let system = FakeWindowSystem(windows, focused: 1)
        let model = CanvasModel(
            engine: Engine(system: system, store: store, shapes: Own(shapes: [four])), system: system, store: store)
        await model.refresh()
        return try #require(model.state)
    }
    var short = DeskUI(asking: four.id)
    short.reconcile(with: try await model(open: 3))
    #expect(short.asking == four.id)
    var enough = DeskUI(asking: four.id)
    let four4 = try await model(open: 4)
    enough.reconcile(with: four4)
    #expect(enough.asking == nil)
    var unknown = DeskUI(asking: UUID())
    unknown.reconcile(with: try await model(open: 3))
    #expect(unknown.asking == nil)
}
