import Testing

@testable import ArightCore

private func select(_ s: SystemSnapshot, ignored: Set<String> = [], override: ScreenInfo? = nil) -> Candidates? {
    CandidateSelector.select(
        s, preference: { ignored.contains($0) ? .ignore : .either }, screenOverride: override?.id)
}

private func ids(_ c: Candidates?) -> [UInt32] { c?.ordered.map(\.id.raw) ?? [] }

@Test func focusedWindowLeads() {
    #expect(ids(select(snapshot([raw(1), raw(2), raw(3)], focused: 3))) == [3, 1, 2])
}

@Test func excluded() {
    let windows = [
        raw(1), raw(2) { $0.isMinimized = true }, raw(3) { $0.isHidden = true }, raw(4) { $0.isFullScreen = true },
        raw(5) { $0.isStandard = false }, raw(6) { $0.isResizable = false }, raw(7) { $0.isOwn = true },
        raw(8, "ignored.app"),
    ]
    #expect(ids(select(snapshot(windows, focused: 1), ignored: ["ignored.app"])) == [1])
}

@Test func otherScreenLeftOut() {
    #expect(ids(select(snapshot([raw(1), raw(2, screen: sideScreen)], focused: 1))) == [1])
}

@Test func ignoredFocusFallsToFrontmost() {
    let s = snapshot([raw(1, "ignored.app"), raw(2), raw(3)], focused: 1)
    #expect(ids(select(s, ignored: ["ignored.app"])) == [2, 3])
}

@Test func noFocusUsesPointerScreen() {
    let s = snapshot([raw(1), raw(2, screen: sideScreen)], pointer: sideScreen)
    #expect(ids(select(s)) == [2])
    #expect(select(s)?.screen == sideScreen)
}

@Test func ownFocusUsesPrevious() {
    let own = raw(9) { $0.isOwn = true }
    let s = snapshot([own, raw(1), raw(2, screen: sideScreen), raw(3, screen: sideScreen)], focused: 9, previous: 3)
    #expect(ids(select(s)) == [3, 2])
}

@Test func overrideScreen() {
    let s = snapshot([raw(1), raw(2, screen: sideScreen), raw(3, screen: sideScreen)], focused: 1)
    #expect(ids(select(s, override: sideScreen)) == [2, 3])
}

@Test func twoWindowsOneApp() {
    #expect(ids(select(snapshot([raw(1, "a"), raw(2, "a")], focused: 1))) == [1, 2])
}

@Test func nothing() {
    #expect(select(snapshot([raw(1, "ignored.app")], focused: 1), ignored: ["ignored.app"]) == nil)
    #expect(select(snapshot([])) == nil)
}

// A link can bring Aright forward while it has no window at all.
@Test func noFocusFallsBackToPrevious() {
    let s = snapshot([raw(1), raw(2, screen: sideScreen), raw(3, screen: sideScreen)], previous: 3)
    #expect(ids(select(s)) == [3, 2])
}

private func select(_ s: SystemSnapshot, homes: [String: String], override: ScreenInfo? = nil) -> Candidates? {
    CandidateSelector.select(s, preference: { _ in .either }, home: { homes[$0] }, screenOverride: override?.id)
}

@Test func anAppWithAScreenOfItsOwnIsGatheredThere() {
    let s = snapshot([raw(1), raw(2, "chat", screen: mainScreen), raw(3, screen: sideScreen)], focused: 3)
    #expect(ids(select(s, homes: ["chat": "Side"])) == [3, 2])
}

@Test func itIsLeftAloneWhenAnotherScreenIsArranged() {
    let s = snapshot([raw(1), raw(2, "chat")], focused: 1)
    #expect(ids(select(s, homes: ["chat": "Side"])) == [1])
}

@Test func pressingInItArrangesItsOwnScreen() {
    let s = snapshot([raw(1), raw(2, "chat"), raw(3, screen: sideScreen)], focused: 2)
    let found = select(s, homes: ["chat": "Side"])
    #expect(found?.screen == sideScreen && ids(found) == [2, 3])
}

@Test func anAskedForScreenWinsOverTheAppInUse() {
    let s = snapshot([raw(1), raw(2, "chat")], focused: 2)
    #expect(ids(select(s, homes: ["chat": "Side"], override: mainScreen)) == [1])
}

@Test func aScreenThatIsNotThereIsForgottenForNow() {
    let s = snapshot([raw(1), raw(2, "chat")], focused: 2)
    #expect(ids(select(s, homes: ["chat": "Unplugged"])) == [2, 1])
}
