import CoreGraphics
import Foundation
import Testing

@testable import ArightCore

private let chrome = "com.google.Chrome"

@MainActor
private struct Table {
    let suite = Suite()
    let store: DefaultsStore
    let system: FakeWindowSystem
    let model: CanvasModel

    init(_ windows: [RawWindow], focused: UInt32? = 1) {
        store = suite.store()
        system = FakeWindowSystem(windows, focused: focused)
        let engine = Engine(system: system, store: store)
        model = CanvasModel(engine: engine, system: system, store: store)
    }

    static func three() -> [RawWindow] { [raw(1, "claude"), raw(2, chrome), raw(3, "com.apple.finder")] }

    func state() async throws -> CanvasState {
        await model.refresh()
        return try #require(model.state)
    }
}

private func at(_ raw: UInt32, _ frame: CGRect) -> RawWindow {
    var value = ArightCoreTests.raw(raw)
    value.window.frame = frame
    return value
}

private func near(_ a: CGRect, _ b: CGRect) -> Bool {
    abs(a.minX - b.minX) < 0.001 && abs(a.minY - b.minY) < 0.001 && abs(a.width - b.width) < 0.001
        && abs(a.height - b.height) < 0.001
}

@MainActor @Test func openWindowsKeepTheirPlaceAndStacking() async throws {
    let table = Table(
        [
            at(1, CGRect(x: 100, y: 200, width: 500, height: 400)),
            at(2, CGRect(x: 0, y: 0, width: 300, height: 300)),
        ], focused: 2)
    let state = try await table.state()
    let tiles = Desk.tiles(state, mode: .asItIs)
    #expect(tiles.map(\.window.id.raw) == [1, 2])
    #expect(near(tiles[0].frame, CGRect(x: 0.1, y: 0.2, width: 0.5, height: 0.4)))
    // The first window the system lists is in front, whichever is in use.
    #expect(tiles[0].depth > tiles[1].depth)
    #expect(tiles.map(\.isLead) == [false, true])
    #expect(tiles.map(\.isShown) == [true, true])
}

@MainActor @Test func arrangedTilesTakeTheirSeatsAndTheRestStepOut() async throws {
    let table = Table(Table.three() + [raw(4, "d"), raw(5, "e")])
    let state = try await table.state()
    let tiles = Desk.tiles(state, mode: .arranged)
    #expect(tiles.count == 5)
    let lead = try #require(tiles.first { $0.isLead })
    #expect(lead.window.id.raw == 1)
    #expect(near(lead.frame, CGRect(x: 0, y: 0, width: 0.69, height: 1)))
    let parked = tiles.filter { !$0.isShown }
    #expect(parked.map(\.window.id) == state.waiting.map(\.id))
    #expect(parked.allSatisfy { $0.seat == nil && $0.frame.minY >= 1 })
}

@MainActor @Test func ghostsShowEachShapeWithItsOwnWindowOrder() async throws {
    let table = Table(Table.three())
    let state = try await table.state()
    let map = try #require(state.map)
    for index in map.entries.indices {
        let ghosts = Desk.ghosts(state, entry: index)
        #expect(ghosts.map(\.window.id) == map.entries[index].windows)
        #expect(ghosts.map(\.frame) == map.entries[index].seats)
        #expect(ghosts.first?.isLead == true)
    }
    let current = Desk.ghosts(state, entry: nil)
    #expect(current.map(\.window.id) == state.seats.map(\.window.id))
}

@MainActor @Test func aShapeThatDoesNotExistHasNoGhosts() async throws {
    let table = Table(Table.three())
    let state = try await table.state()
    #expect(Desk.ghosts(state, entry: 40).isEmpty)
}

@MainActor @Test func theGripSitsOnTheRealEdge() async throws {
    let table = Table(Table.three())
    table.store.learnMinimum(CGSize(width: 420, height: 0), for: chrome)
    let state = try await table.state()
    let limit = try #require(state.mainLimit)
    #expect(limit.appName == chrome)
    #expect(abs(limit.share - 0.574) < 0.001)
    let edge = try #require(Desk.edge(state))
    #expect(abs(edge - state.seats[0].frame.maxX) < 0.001)
}

@MainActor @Test func nothingHoldsTheMainWidthByDefault() async throws {
    let table = Table(Table.three())
    let state = try await table.state()
    #expect(state.mainLimit == nil)
    #expect(Desk.share(atEdge: 0.95, in: state) == 0.8)
    #expect(Desk.share(atEdge: 0.1, in: state) == 0.5)
    #expect(Desk.share(atEdge: 0.624, in: state) == 0.62)
}

@MainActor @Test func draggingStopsAtTheLimit() async throws {
    let table = Table(Table.three())
    table.store.learnMinimum(CGSize(width: 420, height: 0), for: chrome)
    let state = try await table.state()
    let held = try #require(Desk.share(atEdge: 0.75, in: state))
    #expect(held <= 0.574 + 0.001)
}

@MainActor @Test func draggingPreviewsBothColumns() async throws {
    let table = Table(Table.three())
    let state = try await table.state()
    let tiles = Desk.tiles(state, mode: .arranged, mainShare: 0.6)
    let lead = try #require(tiles.first { $0.isLead })
    #expect(near(lead.frame, CGRect(x: 0, y: 0, width: 0.6, height: 1)))
    let side = tiles.filter { $0.seat != 0 }
    #expect(side.allSatisfy { abs($0.frame.minX - 0.6) < 0.001 && abs($0.frame.width - 0.4) < 0.001 })
}

@MainActor @Test func aMirroredShapeMeasuresFromTheRight() async throws {
    let table = Table(Table.three())
    let first = try await table.state()
    let mirrored = try #require(first.map?.entries.first { $0.shape == .builtIn(.threeMirrored) })
    await table.model.pick(mirrored)
    let state = try await table.state()
    let edge = try #require(Desk.edge(state))
    #expect(abs(edge - 0.31) < 0.001)
    #expect(Desk.share(atEdge: 0.4, in: state) == 0.6)
    let lead = try #require(Desk.tiles(state, mode: .arranged, mainShare: 0.6).first { $0.isLead })
    #expect(near(lead.frame, CGRect(x: 0.4, y: 0, width: 0.6, height: 1)))
}

@MainActor @Test func aShapeWithoutAMainWidthHasNoGrip() async throws {
    let table = Table(Table.three())
    let first = try await table.state()
    let columns = try #require(first.map?.entries.first { $0.shape == .builtIn(.threeColumns) })
    await table.model.pick(columns)
    let state = try await table.state()
    #expect(Desk.edge(state) == nil)
    #expect(Desk.share(atEdge: 0.4, in: state) == nil)
}

@MainActor @Test func anEmptyDeskHasNoTiles() async throws {
    let table = Table([], focused: nil)
    let state = try await table.state()
    #expect(Desk.tiles(state, mode: .asItIs).isEmpty)
    #expect(Desk.tiles(state, mode: .arranged).isEmpty)
    #expect(Desk.edge(state) == nil)
}

@MainActor @Test func theStripKeepsItsOrderWhenAShapeIsPicked() async throws {
    let table = Table(Table.three())
    let first = try await table.state()
    let columns = try #require(first.map?.entries.first { $0.shape == .builtIn(.threeColumns) })
    await table.model.pick(columns)
    let state = try await table.state()
    let map = try #require(state.map)
    let order = Desk.strip(state)
    #expect(
        order.map { map.entries[$0].shape } == [
            .builtIn(.threeDefault), .builtIn(.threeColumns), .builtIn(.threeMirrored), .builtIn(.threeTop),
        ])
    #expect(order.firstIndex(of: map.current) == 1)
}

@MainActor @Test func anEmptyDeskHasAnEmptyStrip() async throws {
    let table = Table([], focused: nil)
    let state = try await table.state()
    #expect(Desk.strip(state).isEmpty)
}

@MainActor @Test func windowsPerScreenReseatsAndRestartsTheCycle() async throws {
    let table = Table((1...6).map { raw(UInt32($0), "app\($0)") })
    var state = try await table.state()
    #expect(state.seats.count == 4 && state.windowsPerScreen == 4)
    await table.model.setWindowsPerScreen(6)
    state = try await table.state()
    #expect(state.seats.count == 6 && state.waiting.isEmpty && state.windowsPerScreen == 6)
    #expect(state.map?.current == 0)
}

@MainActor @Test func theStripShowsAWindowOfEntriesAroundTheCurrentOne() async throws {
    let table = Table(Table.three())
    let state = try await table.state()
    #expect(Desk.strip(state, limit: 7) == Desk.strip(state))
    let short = Desk.strip(state, limit: 2)
    #expect(short == Array(Desk.strip(state).prefix(2)))
    let map = try #require(state.map)
    let last = try #require(map.entries.last)
    await table.model.pick(last)
    let picked = try await table.state()
    let current = try #require(picked.map?.current)
    #expect(Desk.strip(picked, limit: 2).contains(current))
}
