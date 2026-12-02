import CoreGraphics
import Foundation
import Testing

@testable import ArightCore

private let chrome = "com.google.Chrome"
private let notepad = "com.apple.Notes"

private final class Saved: LayoutProviding, ShapeProviding, AutomationProviding, @unchecked Sendable {
    var layouts: [Layout] = []
    var shapes: [UserShape] = []
    var automations: [Automation] = []
    var isComplete: Bool { true }
    var removed: Set<UUID> { [] }
}

@MainActor
private struct Desk {
    let suite = Suite()
    let store: DefaultsStore
    let saved = Saved()
    let model: AppsModel

    init(_ windows: [RawWindow]) {
        store = suite.store()
        model = AppsModel(
            system: FakeWindowSystem(windows, focused: 1), store: store, name: { _ in nil }, layouts: saved,
            shapes: saved, automations: saved)
    }
}

@MainActor @Test func theFirstAppIsShownUntilAnotherIsPicked() async {
    let desk = Desk([raw(1, "claude"), raw(2, chrome)])
    await desk.model.refresh()
    #expect(desk.model.editing?.bundleID == "claude")
    desk.model.select(chrome)
    #expect(desk.model.editing?.bundleID == chrome)
}

@MainActor @Test func anAppsWindowsAreCounted() async {
    let desk = Desk([raw(1, chrome), raw(2, chrome), raw(3, "claude")])
    await desk.model.refresh()
    #expect(desk.model.rows.first { $0.bundleID == chrome }?.windows == 2)
}

@MainActor @Test func anAddedAppIsListedAndShownWithNothingChosenForIt() async {
    let desk = Desk([raw(1, chrome)])
    await desk.model.refresh()
    desk.model.add(notepad)
    #expect(desk.model.editing?.bundleID == notepad && desk.model.editing?.isOpen == false)
    #expect(desk.store.savedPreferences.isEmpty)
    await desk.model.refresh()
    #expect(desk.model.rows.map(\.bundleID) == [chrome, notepad])
}

@MainActor @Test func goingBackToTheUsualDoesNotTakeTheShownAppAway() async {
    let desk = Desk([])
    desk.store.setPreference(.ignore, for: notepad)
    await desk.model.refresh()
    await desk.model.reset(notepad)
    #expect(desk.model.editing?.bundleID == notepad && desk.model.editing?.isChanged == false)
}

@MainActor @Test func whatNamesAnAppIsListedWithIt() async {
    let desk = Desk([raw(1, chrome), raw(2, "claude")])
    let shape = userShape([.inUse, .app(chrome, orNext: true)], seats: [unit(0, 0, 0.5, 1), unit(0.5, 0, 0.5, 1)])
    let made = layout(seats: [chrome, nil])
    let automation = Automation(
        id: UUID(), name: "Calls", isOn: true, trigger: .appOpens(chrome), steps: [], putsBack: false)
    desk.saved.shapes = [shape]
    desk.saved.layouts = [made]
    desk.saved.automations = [automation]
    await desk.model.refresh()
    #expect(
        desk.model.rows.first { $0.bundleID == chrome }?.uses == [
            .shape(shape.id, shape.name), .layout(made.id, made.name), .automation(automation.id, "Calls"),
        ])
    #expect(desk.model.rows.first { $0.bundleID == "claude" }?.uses == [])
}

@MainActor @Test func theSmallestSizeLearnedCanBeForgotten() async {
    let desk = Desk([raw(1, chrome)])
    desk.store.learnMinimum(CGSize(width: 500, height: 300), for: chrome)
    await desk.model.refresh()
    #expect(desk.model.editing?.smallest == CGSize(width: 500, height: 300))
    await desk.model.forgetSize(chrome)
    #expect(desk.model.editing?.smallest == nil && desk.store.minimumSize(for: chrome) == nil)
}

private func three(_ rules: [SeatRule]) -> UserShape {
    userShape(rules, seats: [unit(0, 0, 0.6, 1), unit(0.6, 0, 0.4, 0.7), unit(0.6, 0.7, 0.4, 0.3)])
}

private func place(
    of app: String, in shape: UserShape, inUse: Bool = false, preference: AppPreference = .either,
    kind: AppKind? = nil
) -> AppPlace {
    AppPlace(of: app, in: shape, inUse: inUse, preference: preference, kind: kind)
}

@Test func anAppsPreferencePicksItsBoxInAShape() {
    let shape = three([.inUse, .next, .next])
    #expect(place(of: notepad, in: shape, preference: .tall).seat == 1)
    #expect(place(of: notepad, in: shape, preference: .small).seat == 2)
    #expect(place(of: notepad, in: shape, preference: .small).lead == 0)
}

@Test func theAppInUseTakesTheBoxOfTheWindowInUse() {
    #expect(place(of: notepad, in: three([.next, .inUse, .next]), inUse: true).seat == 1)
}

@Test func aBoxThatAsksForTheAppOrItsKindIsItsBox() {
    #expect(place(of: notepad, in: three([.inUse, .next, .app(notepad, orNext: false)])).seat == 2)
    let kinds = three([.inUse, .next, .kind(.filesAndNotes, orNext: false)])
    #expect(place(of: notepad, in: kinds, kind: .filesAndNotes).seat == 2)
}

@Test func anAppWithNoBoxOrIgnoredHasNone() {
    #expect(place(of: notepad, in: three([.inUse, .empty, .empty])).seat == nil)
    #expect(place(of: notepad, in: three([.inUse, .next, .next]), preference: .ignore).seat == nil)
}

@MainActor @Test func theListCanBeSearched() async {
    let desk = Desk([raw(1, "claude"), raw(2, chrome)])
    await desk.model.refresh()
    desk.model.search("CHRO")
    #expect(desk.model.listed.map(\.bundleID) == [chrome])
    // What is on show stays, found or not.
    #expect(desk.model.editing?.bundleID == "claude")
    desk.model.search("  ")
    #expect(desk.model.listed.count == 2)
}

@MainActor @Test func severalAppsCanBePickedAndSetTogether() async {
    let desk = Desk([raw(1, "claude"), raw(2, chrome), raw(3, "mail")])
    await desk.model.refresh()
    desk.model.toggle(chrome)
    #expect(desk.model.several.map(\.bundleID) == ["claude", chrome])
    await desk.model.setPreference(.small, for: desk.model.several.map(\.bundleID))
    #expect(desk.store.preference(for: "claude") == .small && desk.store.preference(for: chrome) == .small)
    #expect(desk.store.preference(for: "mail") == .either && desk.model.several.count == 2)
    await desk.model.setKind(.some(.editor), for: desk.model.several.map(\.bundleID))
    #expect(desk.model.several.allSatisfy { $0.kind == .editor })
    await desk.model.reset(desk.model.several.map(\.bundleID))
    #expect(desk.store.savedPreferences.isEmpty && desk.store.savedKinds.isEmpty)
    #expect(desk.model.several.count == 2)
}

@MainActor @Test func takingOneOfTwoOutLeavesTheOtherOnShow() async {
    let desk = Desk([raw(1, "claude"), raw(2, chrome)])
    await desk.model.refresh()
    desk.model.toggle(chrome)
    desk.model.toggle("claude")
    #expect(desk.model.several.isEmpty && desk.model.editing?.bundleID == chrome)
    desk.model.toggle("claude")
    desk.model.select(chrome)
    #expect(desk.model.several.isEmpty)
}

@MainActor @Test func anAppCanBeGivenAScreenAndKeepsItsRow() async {
    let desk = Desk([raw(1, chrome)])
    desk.store.setHomeScreen("Side", for: notepad)
    await desk.model.refresh()
    #expect(desk.model.rows.first { $0.bundleID == notepad }?.home == "Side")
    #expect(desk.model.rows.first { $0.bundleID == notepad }?.isChanged == true)
    #expect(desk.model.screens == ["Built-in", "Side"])
    await desk.model.setHome("Built-in", for: [chrome, notepad])
    #expect(desk.store.savedHomes == [chrome: "Built-in", notepad: "Built-in"])
    await desk.model.reset(notepad)
    #expect(desk.store.savedHomes == [chrome: "Built-in"])
    #expect(desk.model.rows.contains { $0.bundleID == notepad })
}
