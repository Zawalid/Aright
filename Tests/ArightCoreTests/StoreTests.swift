import CoreGraphics
import Foundation
import Testing

@testable import ArightCore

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
    store.setPreferredShape(.builtIn(.threeTop), count: 3, orientation: .landscape)
    #expect(store.preferredShape(count: 3, orientation: .landscape) == .builtIn(.threeTop))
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
    first.setPreferredShape(.builtIn(.fourGrid), count: 4, orientation: .landscape)
    first.learnMinimum(CGSize(width: 10, height: 20), for: "a")
    first.gap = 0
    first.animates = false
    let second = suite.store()
    #expect(second.preference(for: "a") == .tall)
    #expect(second.preferredShape(count: 4, orientation: .landscape) == .builtIn(.fourGrid))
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

@Test func windowsPerScreenIsClamped() {
    let suite = Suite()
    let store = suite.store()
    #expect(store.windowsPerScreen == 4)
    store.windowsPerScreen = 1
    #expect(store.windowsPerScreen == 3)
    store.windowsPerScreen = 9
    #expect(store.windowsPerScreen == 6)
}

@Test func stageOnePreferencesStillRead() throws {
    let suite = Suite()
    suite.defaults.set(try JSONEncoder().encode(["3-landscape": "threeTop"]), forKey: "shapes")
    #expect(suite.store().preferredShape(count: 3, orientation: .landscape) == .builtIn(.threeTop))
    let mine = UUID()
    suite.store().setPreferredShape(.user(mine), count: 3, orientation: .landscape)
    #expect(suite.store().preferredShape(count: 3, orientation: .landscape) == .user(mine))
}

@Test func holdTimeIsClamped() {
    let suite = Suite()
    let store = suite.store()
    #expect(store.holdTime == 0.25)
    store.holdTime = 0.01
    #expect(store.holdTime == 0.15)
    store.holdTime = 3
    #expect(store.holdTime == 0.6)
}

@Test func appearanceDefaultsToMatchingTheMac() {
    let suite = Suite()
    let store = suite.store()
    #expect(store.appearance == .matchMac)
    store.appearance = .light
    #expect(suite.store().appearance == .light)
}

@Test func anUnknownSavedAppearanceMatchesTheMac() throws {
    let suite = Suite()
    suite.defaults.set(try JSONEncoder().encode("sepia"), forKey: "appearance")
    #expect(suite.store().appearance == .matchMac)
}

@Test func surfacesAreGlassUntilChosenOtherwise() {
    let suite = Suite()
    let store = suite.store()
    #expect(store.surface == .glass)
    store.surface = .solid
    #expect(suite.store().surface == .solid)
}

@Test func anUnknownSavedSurfaceIsGlass() throws {
    let suite = Suite()
    suite.defaults.set(try JSONEncoder().encode("frosted"), forKey: "surface")
    #expect(suite.store().surface == .glass)
}

@Test func theChosenSurfaceTravelsWithTheOtherChoices() {
    let from = Suite()
    let to = Suite()
    let source = from.store()
    source.surface = .solid
    let store = to.store()
    store.replace(source.choices)
    #expect(store.surface == .solid)
}
