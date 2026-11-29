import CoreGraphics
import Foundation
import Testing

@testable import ArightCore

private let chrome = "com.google.Chrome"
private let finderApp = "com.apple.finder"

private func open(_ pairs: [(String, String)]) -> [ManagedWindow] {
    pairs.enumerated().map { index, pair in
        ManagedWindow(id: id(UInt32(index + 1)), bundleID: pair.0, appName: pair.1, title: "", frame: .zero)
    }
}

@Test func aSavedKindBeatsTheGuess() {
    let suite = Suite()
    let store = suite.store()
    #expect(store.kind(for: chrome) == .browser)
    store.setKind(.some(.editor), for: chrome)
    #expect(store.kind(for: chrome) == .editor)
    #expect(suite.store().kind(for: chrome) == .editor)
}

@Test func anAppCanHaveNoKind() {
    let suite = Suite()
    let store = suite.store()
    store.setKind(.some(nil), for: chrome)
    #expect(store.kind(for: chrome) == nil)
    #expect(store.savedKinds.keys.contains(chrome))
}

@Test func goingBackForgets() {
    let suite = Suite()
    let store = suite.store()
    store.setKind(.some(.terminal), for: chrome)
    store.setKind(nil, for: chrome)
    #expect(store.kind(for: chrome) == .browser)
    #expect(store.savedKinds.isEmpty)
}

@Test func openAppsComeFirstByNameThenRememberedOnes() {
    let suite = Suite()
    let store = suite.store()
    store.setPreference(.ignore, for: "com.example.zeta")
    store.setKind(.some(.editor), for: "com.example.alpha")
    let rows = AppList.rows(
        open: open([(finderApp, "Finder"), (chrome, "chrome"), (finderApp, "Finder")]), store: store,
        name: { $0 == "com.example.zeta" ? "Zeta" : nil })
    #expect(rows.map(\.bundleID) == [chrome, finderApp, "com.example.alpha", "com.example.zeta"])
    #expect(rows.map(\.isOpen) == [true, true, false, false])
    #expect(rows.map(\.name) == ["chrome", "Finder", "alpha", "Zeta"])
}

@Test func aRowSaysWhatTheAppIsAndWhetherItWasChanged() throws {
    let suite = Suite()
    let store = suite.store()
    store.setPreference(.ignore, for: chrome)
    let rows = AppList.rows(open: open([(chrome, "Chrome"), (finderApp, "Finder")]), store: store, name: { _ in nil })
    let browser = try #require(rows.first)
    #expect(browser.preference == .ignore && browser.kind == .browser && browser.isChanged)
    let finder = try #require(rows.last)
    #expect(finder.preference == .small && finder.kind == .filesAndNotes && !finder.isChanged)
}

@Test func ignoredAppsStayListedSoTheyCanComeBack() {
    let suite = Suite()
    let store = suite.store()
    store.setPreference(.ignore, for: chrome)
    let rows = AppList.rows(open: [], store: store, name: { _ in "Chrome" })
    #expect(rows.map(\.bundleID) == [chrome] && rows.first?.isOpen == false)
}

@Test func aShapeAskingForAKindUsesTheSavedKind() async throws {
    let suite = Suite()
    let store = suite.store()
    store.setKind(.some(.terminal), for: "com.example.mine")
    let shape = userShape(
        [.inUse, .kind(.terminal, orNext: false)], seats: [unit(0, 0, 0.5, 1), unit(0.5, 0, 0.5, 1)])
    store.setPreferredShape(.user(shape.id), count: 3, orientation: .landscape)
    let system = FakeWindowSystem(
        [raw(1, "claude"), raw(2, "other"), raw(3, "com.example.mine")], focused: 1)
    let engine = Engine(system: system, store: store, shapes: Fixed(shapes: [shape]))
    let preview = try #require(await engine.preview())
    #expect(preview.arrangement.placements.map(\.window) == [id(1), id(3)])
}

private struct Fixed: ShapeProviding {
    let shapes: [UserShape]
}

@Test func aKindThatNoLongerExistsFallsBackToTheGuess() throws {
    let suite = Suite()
    suite.defaults.set(try JSONEncoder().encode([chrome: "spreadsheet"]), forKey: "kinds")
    #expect(suite.store().kind(for: chrome) == .browser)
}
