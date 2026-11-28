import CoreGraphics
import Foundation
import Testing

@testable import ArightCore

/// A store on its own defaults suite, removed when the test ends.
private final class Suite {
    let name = "aright-tests-\(UUID().uuidString)"
    var defaults: UserDefaults { UserDefaults(suiteName: name) ?? .standard }
    func store() -> DefaultsStore { DefaultsStore(defaults: defaults) }
    deinit { UserDefaults.standard.removePersistentDomain(forName: name) }
}

@Test func preferenceFallsBackToTheGuessAndResets() {
    let suite = Suite()
    let store = suite.store()
    #expect(store.preference(for: "com.apple.finder") == .small)
    store.setPreference(.ignore, for: "com.apple.finder")
    #expect(store.preference(for: "com.apple.finder") == .ignore)
    #expect(store.savedPreferences == ["com.apple.finder": .ignore])
    store.setPreference(nil, for: "com.apple.finder")
    #expect(store.preference(for: "com.apple.finder") == .small)
    #expect(store.savedPreferences.isEmpty)
}

@Test func shapesArePerCountAndOrientation() {
    let suite = Suite()
    let store = suite.store()
    #expect(store.preferredShape(count: 3, orientation: .landscape) == nil)
    store.setPreferredShape(.threeTop, count: 3, orientation: .landscape)
    #expect(store.preferredShape(count: 3, orientation: .landscape) == .threeTop)
    #expect(store.preferredShape(count: 3, orientation: .portrait) == nil)
    #expect(store.preferredShape(count: 2, orientation: .landscape) == nil)
    store.resetShapes()
    #expect(store.preferredShape(count: 3, orientation: .landscape) == nil)
}

@Test func minimumsOnlyGrow() {
    let suite = Suite()
    let store = suite.store()
    #expect(store.minimumSize(for: "a") == nil)
    store.learnMinimum(CGSize(width: 400, height: 100), for: "a")
    store.learnMinimum(CGSize(width: 300, height: 250), for: "a")
    #expect(store.minimumSize(for: "a") == CGSize(width: 400, height: 250))
}

@Test func gapAndAnimationDefaults() {
    let suite = Suite()
    let store = suite.store()
    #expect(store.gap == 4)
    #expect(store.animates)
    store.gap = 80
    #expect(store.gap == 24)
    store.gap = -3
    #expect(store.gap == 0)
    store.animates = false
    #expect(!store.animates)
}

@Test func valuesSurviveANewStore() {
    let suite = Suite()
    let first = suite.store()
    first.setPreference(.tall, for: "a")
    first.setPreferredShape(.fourGrid, count: 4, orientation: .landscape)
    first.learnMinimum(CGSize(width: 10, height: 20), for: "a")
    first.gap = 0
    first.animates = false
    let second = suite.store()
    #expect(second.preference(for: "a") == .tall)
    #expect(second.preferredShape(count: 4, orientation: .landscape) == .fourGrid)
    #expect(second.minimumSize(for: "a") == CGSize(width: 10, height: 20))
    #expect(second.gap == 0)
    #expect(!second.animates)
}

@Test func corruptDataReadsAsDefaults() {
    let suite = Suite()
    for key in ["preferences", "shapes", "minimums", "gap", "animates"] {
        suite.defaults.set(Data([0xFF, 0x00]), forKey: key)
    }
    let store = suite.store()
    #expect(store.preference(for: "com.apple.finder") == .small)
    #expect(store.preferredShape(count: 3, orientation: .landscape) == nil)
    #expect(store.minimumSize(for: "a") == nil)
    #expect(store.gap == 4)
    #expect(store.animates)
}
