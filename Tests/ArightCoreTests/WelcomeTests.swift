import CoreGraphics
import Testing

@testable import ArightCore

@MainActor
private struct First {
    let suite = Suite()
    let store: DefaultsStore
    let system: FakeWindowSystem
    let welcome: WelcomeModel

    /// `intro` leaves the introduction to be gone through; otherwise it is behind.
    init(trusted: Bool = true, windows: [RawWindow] = [], intro: Bool = false) {
        store = suite.store()
        system = FakeWindowSystem(windows, focused: nil)
        if !trusted { system.distrust() }
        welcome = WelcomeModel(store: store, system: system)
        while !intro && welcome.isIntroducing { welcome.nextIntro() }
    }
}

private let left = CGRect(x: 0, y: 0, width: 0.5, height: 1)
private let right = CGRect(x: 0.5, y: 0, width: 0.5, height: 1)
private let top = CGRect(x: 0, y: 0, width: 1, height: 0.5)

private func arranged(_ seats: [CGRect] = [left, right], windows: [UInt32] = [1, 2]) -> Outcome {
    let entry = MapEntry(shape: .builtIn(.twoHalves), seats: seats, windows: windows.map(id))
    return .arranged(
        ShapeMap(
            entries: [entry], current: 0, group: 1, groups: 1, windows: windows.map(id),
            apps: windows.map { "app.\($0)" }, screen: mainScreen.id))
}

private let second = arranged([top, left], windows: [1, 2])

@MainActor @Test func theRunGoesPressAgainPutBackKeep() {
    let first = First()
    #expect(first.welcome.isRunning && first.welcome.step == .press)
    first.welcome.pressed(arranged())
    #expect(first.welcome.step == .again)
    first.welcome.pressed(second)
    #expect(first.welcome.step == .putBack)
    first.welcome.pressed(.restored)
    #expect(first.welcome.step == .keep && first.welcome.isRunning)
}

@MainActor @Test func theFirstPressThatWorksCountsAsSeen() {
    let first = First()
    first.welcome.pressed(.nothingToArrange)
    #expect(first.welcome.isNeeded)
    first.welcome.pressed(arranged())
    #expect(!first.welcome.isNeeded && first.welcome.isRunning)
    #expect(!WelcomeModel(store: first.store, system: first.system).isRunning)
}

@MainActor @Test func aPressThatDoesNothingStaysAndSaysWhy() {
    let first = First()
    first.welcome.pressed(.doesNotFit(nil))
    #expect(first.welcome.step == .press && first.welcome.note == .doesNotFit(nil))
    first.welcome.pressed(arranged())
    #expect(first.welcome.note == nil)
    first.welcome.pressed(second)
    first.welcome.pressed(.nothingToPutBack)
    #expect(first.welcome.step == .putBack && first.welcome.note == .nothingToPutBack)
}

@MainActor @Test func puttingBackEarlyDoesNotSkipAhead() {
    let first = First()
    first.welcome.pressed(.restored)
    #expect(first.welcome.step == .press)
    first.welcome.pressed(arranged())
    first.welcome.pressed(.restored)
    #expect(first.welcome.step == .again)
}

@MainActor @Test func theSameArrangementTwiceStillMovesOnAndIsListedOnce() {
    let first = First()
    first.welcome.pressed(arranged())
    first.welcome.pressed(arranged())
    #expect(first.welcome.step == .putBack && first.welcome.tried.count == 1)
}

@MainActor @Test func theArrangementsTriedAreRememberedWithTheirApps() {
    let first = First()
    first.welcome.pressed(arranged())
    first.welcome.pressed(second)
    #expect(first.welcome.tried.map(\.entry.seats) == [[left, right], [top, left]])
    #expect(first.welcome.tried[0].apps == ["app.1", "app.2"])
    #expect(first.welcome.tried[0].screen == mainScreen.id)
    #expect(first.welcome.chosen == 1)
}

@MainActor @Test func anEmptySeatHasNoApp() {
    let first = First()
    first.welcome.pressed(arranged([left, right], windows: [1]))
    #expect(first.welcome.tried.first?.apps == ["app.1", nil])
}

@MainActor @Test func onlyTheLastFourArrangementsAreOffered() {
    let first = First()
    for width in 1...6 {
        let seat = CGRect(x: 0, y: 0, width: Double(width) / 10, height: 1)
        first.welcome.pressed(arranged([seat], windows: [1]))
    }
    #expect(first.welcome.tried.count == 4 && first.welcome.chosen == 3)
    #expect(first.welcome.tried.first?.entry.seats.first?.width == 0.3)
}

@MainActor @Test func marksSayWhatIsBehind() {
    let first = First()
    #expect(!first.welcome.isFinished(.press))
    first.welcome.pressed(arranged())
    #expect(first.welcome.isFinished(.press) && !first.welcome.isFinished(.again))
}

@MainActor @Test func withoutPermissionItAsksFirst() {
    let first = First(trusted: false)
    #expect(first.welcome.step == .permission)
    first.welcome.pressed(arranged())
    #expect(first.welcome.step == .permission && first.welcome.isNeeded)
    first.system.trust()
    first.welcome.look()
    #expect(first.welcome.step == .press)
}

@MainActor @Test func losingPermissionPartWayReturnsToTheSamePlace() {
    let first = First()
    first.welcome.pressed(arranged())
    first.system.distrust()
    first.welcome.pressed(.needsPermission)
    #expect(first.welcome.step == .permission)
    first.system.trust()
    first.welcome.look()
    #expect(first.welcome.step == .again)
}

@MainActor @Test func keepingSavesThePickedArrangement() async {
    let first = First()
    first.welcome.pressed(arranged())
    first.welcome.pressed(second)
    first.welcome.pressed(.restored)
    first.welcome.choose(0)
    var asked: [(TriedArrangement, String)] = []
    await first.welcome.keep(name: "  Work  ", or: "My setup") { tried, name in
        asked.append((tried, name))
        return name
    }
    #expect(asked.map(\.1) == ["Work"] && asked.first?.0.entry.seats == [left, right])
    #expect(first.welcome.kept == "Work" && !first.welcome.keepFailed)
    await first.welcome.keep(name: "Again", or: "My setup") { _, name in name }
    #expect(first.welcome.kept == "Work")
}

@MainActor @Test func anEmptyNameTakesTheUsualOne() async {
    let first = First()
    first.welcome.pressed(arranged())
    first.welcome.pressed(second)
    first.welcome.pressed(.restored)
    await first.welcome.keep(name: "   ", or: "My setup") { _, name in name }
    #expect(first.welcome.kept == "My setup")
}

@MainActor @Test func aSaveThatFailsSaysSoAndMayBeTriedAgain() async {
    let first = First()
    first.welcome.pressed(arranged())
    first.welcome.pressed(second)
    first.welcome.pressed(.restored)
    await first.welcome.keep(name: "Work", or: "My setup") { _, _ in nil }
    #expect(first.welcome.step == .keep && first.welcome.keepFailed && first.welcome.kept == nil)
    await first.welcome.keep(name: "Work", or: "My setup") { _, name in name }
    #expect(first.welcome.kept == "Work" && !first.welcome.keepFailed)
}

@MainActor @Test func skippingEndsIt() {
    let first = First()
    first.welcome.skip()
    #expect(!first.welcome.isNeeded && !first.welcome.isRunning)
    first.welcome.pressed(arranged())
    #expect(first.welcome.step == .press && first.welcome.tried.isEmpty)
}

@MainActor @Test func showingItAgainStartsOver() async {
    let first = First()
    first.welcome.pressed(arranged())
    first.welcome.pressed(second)
    first.welcome.pressed(.restored)
    await first.welcome.keep(name: "Work", or: "My setup") { _, name in name }
    first.welcome.skip()
    first.welcome.again()
    #expect(first.welcome.isNeeded && first.welcome.isRunning && first.welcome.step == .press)
    #expect(first.welcome.tried.isEmpty && first.welcome.kept == nil && !first.welcome.isFinished(.press))
}

@MainActor @Test func nothingMoreIsRememberedOnceKeepingBegins() {
    let first = First()
    first.welcome.pressed(arranged())
    first.welcome.pressed(second)
    first.welcome.pressed(.restored)
    first.welcome.choose(0)
    first.welcome.pressed(arranged([left], windows: [1]))
    #expect(first.welcome.tried.count == 2 && first.welcome.chosen == 0)
}

@MainActor @Test func whyAPressDidNothingIsForgottenOnceTheWindowsChange() {
    let first = First()
    first.welcome.pressed(.nothingToArrange)
    first.welcome.sees([])
    first.welcome.sees([])
    #expect(first.welcome.note == .nothingToArrange)
    first.welcome.sees([id(1)])
    #expect(first.welcome.note == nil)
}

@MainActor @Test func aNewFailureIsJudgedAgainstTheWindowsThereAreThen() {
    let first = First()
    first.welcome.sees([id(1)])
    first.welcome.pressed(.doesNotFit(nil))
    first.welcome.sees([id(1), id(2)])
    first.welcome.sees([id(2), id(1)])
    #expect(first.welcome.note == .doesNotFit(nil))
}

@MainActor @Test func aFirstRunOpensWithTheIntroAndGoesThroughItsPages() {
    let first = First(intro: true)
    #expect(first.welcome.introPage == 0 && first.welcome.isIntroducing)
    for page in 1..<WelcomeModel.introPages {
        first.welcome.nextIntro()
        #expect(first.welcome.introPage == page)
    }
    first.welcome.nextIntro()
    #expect(!first.welcome.isIntroducing)
}

@MainActor @Test func theIntroCanGoBackButNotBeforeItsFirstPage() {
    let first = First(intro: true)
    first.welcome.backIntro()
    #expect(first.welcome.introPage == 0)
    first.welcome.nextIntro()
    first.welcome.backIntro()
    #expect(first.welcome.introPage == 0)
}

@MainActor @Test func skippingTheRunSkipsTheIntroAndAskingAgainStartsItOver() {
    let first = First(intro: true)
    first.welcome.nextIntro()
    first.welcome.skip()
    #expect(!first.welcome.isIntroducing)
    first.welcome.again()
    #expect(first.welcome.introPage == 0)
}

@MainActor @Test func aRunThatHasBeenSeenDoesNotIntroduceItself() {
    let first = First()
    first.welcome.pressed(arranged())
    #expect(!WelcomeModel(store: first.store, system: first.system).isIntroducing)
}

@MainActor @Test func pressesDuringTheIntroAreNotTakenForTheRun() {
    let first = First(intro: true)
    first.welcome.pressed(arranged())
    #expect(first.welcome.step == .press && first.welcome.tried.isEmpty)
    first.welcome.nextIntro()
    for _ in 1..<WelcomeModel.introPages { first.welcome.nextIntro() }
    first.welcome.pressed(arranged())
    #expect(first.welcome.step == .again)
}

@MainActor @Test func skippingOnlyTheIntroLeavesTheRestOfTheRunToCome() {
    let first = First(intro: true)
    first.welcome.skipIntro()
    #expect(!first.welcome.isIntroducing && first.welcome.isRunning)
}
