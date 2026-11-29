import Testing

@testable import ArightCore

@MainActor
private struct First {
    let suite = Suite()
    let store: DefaultsStore
    let system = FakeWindowSystem([], focused: nil)
    let welcome: WelcomeModel

    init(trusted: Bool = true) {
        store = suite.store()
        if !trusted { system.distrust() }
        welcome = WelcomeModel(store: store, system: system)
    }
}

private let arranged = Outcome.arranged(ShapeMap(entries: [], current: 0, group: 1, groups: 1, windows: []))

@MainActor @Test func theWelcomeShowsUntilAPressArranges() {
    let first = First()
    #expect(first.welcome.isNeeded && first.welcome.step == .firstPress)
    first.welcome.pressed(.nothingToArrange)
    first.welcome.pressed(.doesNotFit)
    #expect(first.welcome.step == .firstPress && first.welcome.isNeeded)
    first.welcome.pressed(arranged)
    #expect(first.welcome.step == .done && !first.welcome.isNeeded)
    #expect(!WelcomeModel(store: first.store, system: first.system).isNeeded)
}

@MainActor @Test func withoutPermissionItAsksFirst() {
    let first = First(trusted: false)
    #expect(first.welcome.step == .permission)
    first.welcome.pressed(.needsPermission)
    #expect(first.welcome.step == .permission && first.welcome.isNeeded)
}

@MainActor @Test func grantingMovesOn() {
    let first = First(trusted: false)
    first.system.trust()
    first.welcome.look()
    #expect(first.welcome.step == .firstPress)
}

@MainActor @Test func skippingEndsIt() {
    let first = First()
    first.welcome.skip()
    #expect(!first.welcome.isNeeded)
}

@MainActor @Test func showingItAgainStartsOver() {
    let first = First()
    first.welcome.pressed(arranged)
    first.welcome.again()
    #expect(first.welcome.step == .firstPress)
    first.welcome.pressed(arranged)
    #expect(first.welcome.step == .done)
}

@MainActor @Test func aPressAfterwardsChangesNothing() {
    let first = First()
    first.welcome.skip()
    first.welcome.pressed(arranged)
    #expect(first.welcome.step == .firstPress)
}
