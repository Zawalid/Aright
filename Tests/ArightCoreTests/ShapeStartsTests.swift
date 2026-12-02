import CoreGraphics
import Foundation
import Testing

@testable import ArightCore

private func near(_ seats: [CGRect], _ expected: [CGRect]) -> Bool {
    seats.count == expected.count && zip(seats, expected).allSatisfy { $0.isNearly($1) }
}

@Test func aGridFillsTheScreenInReadingOrder() {
    let grid = Partition.grid(columns: 3, rows: 2)
    let third: CGFloat = 1.0 / 3
    #expect(
        near(
            grid?.seats ?? [],
            [
                unit(0, 0, third, 0.5), unit(third, 0, third, 0.5), unit(2 * third, 0, third, 0.5),
                unit(0, 0.5, third, 0.5), unit(third, 0.5, third, 0.5), unit(2 * third, 0.5, third, 0.5),
            ]))
}

@Test func aGridWithTooManyBoxesOrNoneIsRefused() {
    #expect(Partition.grid(columns: 4, rows: 2) == nil)
    #expect(Partition.grid(columns: 0, rows: 2) == nil)
    #expect(Partition.grid(columns: 6, rows: 1) != nil)
}

@Test func theNewStartingPointsHaveTheirOwnDivisions() {
    let thirds = ShapeTemplate.thirds.shape(name: "a", orientation: .landscape)
    #expect(thirds.partition.seats.map(\.width).allSatisfy { abs($0 - 1.0 / 3) < 0.001 })
    let rail = ShapeTemplate.rail.shape(name: "a", orientation: .landscape)
    #expect(near(rail.partition.seats, [unit(0, 0, 0.8, 1), unit(0.8, 0, 0.2, 1)]))
    let three = ShapeTemplate.mainAndThree.shape(name: "a", orientation: .landscape)
    #expect(three.partition.seats.count == 4 && three.partition.seats[0].height == 1)
    for template in ShapeTemplate.allCases {
        for orientation in [Orientation.landscape, .portrait] {
            #expect(template.shape(name: "a", orientation: orientation).isValid)
        }
    }
}

@Test func aRecipeAsksForSortsOfApp() {
    let coding = ShapeRecipe.coding.shape(name: "Coding", orientation: .landscape)
    #expect(coding.rules == [.inUse, .kind(.browser, orNext: true), .kind(.terminal, orNext: true)])
    for recipe in ShapeRecipe.allCases {
        #expect(recipe.shape(name: "a", orientation: .portrait).isValid)
    }
}

@Test func aTurnedShapeSwapsAcrossAndDownForTheOtherScreen() {
    let wide = userShape([.inUse, .next], seats: [unit(0, 0, 0.7, 1), unit(0.7, 0, 0.3, 1)])
    let upright = wide.turned(id: UUID(), name: "Upright")
    #expect(near(upright.partition.seats, [unit(0, 0, 1, 0.7), unit(0, 0.7, 1, 0.3)]))
    #expect(upright.orientation == .portrait && upright.rules == wide.rules && upright.id != wide.id)
    #expect(upright.turned(id: UUID(), name: "").orientation == .landscape)
}

private func scratch() -> URL {
    FileManager.default.temporaryDirectory.appendingPathComponent("aright-shapes-\(UUID().uuidString).json")
}

@Test func exportedShapesComeBackBesideTheOnesHere() {
    let library = ShapeLibrary(file: scratch())
    let shape = userShape([.inUse, .kind(.browser, orNext: true)], seats: [unit(0, 0, 0.5, 1), unit(0.5, 0, 0.5, 1)])
    _ = library.save(shape)
    let place = scratch()
    #expect(library.export([shape.id], to: place))
    guard case .success(let added) = library.importing(place) else {
        Issue.record("The file did not come back")
        return
    }
    #expect(added.shapes.count == 1 && added.leftOut == 0)
    #expect(library.shapes.map(\.name) == ["Desk", "Desk 2"])
    #expect(library.shapes.last?.id != shape.id && library.shapes.last?.rules == shape.rules)
}

@Test func aFileThatIsNotShapesAddsNothing() throws {
    let library = ShapeLibrary(file: scratch())
    let place = scratch()
    try Data("hello".utf8).write(to: place)
    #expect(library.importing(place) == .failure(.unreadable))
    try Data(#"{"version": 1, "shapes": []}"#.utf8).write(to: place)
    #expect(library.importing(place) == .failure(.empty))
    try Data(#"{"version": 9, "shapes": []}"#.utf8).write(to: place)
    #expect(library.importing(place) == .failure(.newerVersion))
    try Data(count: 1_000_001).write(to: place)
    #expect(library.importing(place) == .failure(.tooLarge))
    #expect(library.shapes.isEmpty)
}

@Test func animportedNameIsCutDownToWhatCanBeShown() {
    let other = ShapeLibrary(file: scratch())
    var shape = userShape([.inUse], seats: [unit(0, 0, 1, 1)])
    shape.name = "  A\u{202E}b\n" + String(repeating: "c", count: 200)
    _ = other.save(shape)
    let place = scratch()
    #expect(other.export([shape.id], to: place))
    let library = ShapeLibrary(file: scratch())
    _ = library.importing(place)
    #expect(library.shapes.first?.name == "Ab" + String(repeating: "c", count: 58))
}

@Test func aSharedOrTurnedShapeIsNotTiedToAScreen() {
    let library = ShapeLibrary(file: scratch())
    var shape = userShape([.inUse], seats: [unit(0, 0, 1, 1)])
    shape.screenName = "Desk monitor"
    _ = library.save(shape)
    #expect(ShapeLibrary(file: scratch()).shapes.isEmpty)
    #expect(shape.turned(id: UUID(), name: "").screenName == nil)
    let place = scratch()
    #expect(library.export(to: place))
    #expect(!((try? String(contentsOf: place, encoding: .utf8))?.contains("Desk monitor") ?? true))
}

@Test func theWindowCountsAShapeCanStartAre() {
    let two = userShape([.inUse, .next], seats: [unit(0, 0, 0.5, 1), unit(0.5, 0, 0.5, 1)])
    #expect(ShapeAdvice.startCounts(two, perScreen: 4) == [2, 3, 4])
    let one = userShape([.inUse], seats: [unit(0, 0, 1, 1)])
    #expect(ShapeAdvice.startCounts(one, perScreen: 3) == [1, 2, 3])
    var six = two
    six.partition = Partition.grid(columns: 3, rows: 2) ?? .whole
    six.rules = [.inUse, .next, .next, .next, .next, .next]
    #expect(ShapeAdvice.startCounts(six, perScreen: 4) == [4])
}
