import CoreGraphics
import Testing

@testable import ArightCore

private final class Keys: ShortcutRegistrar, @unchecked Sendable {
    var bound: [ShortcutAction: Shortcut] = [:]
    var refused: Set<Shortcut> = []

    func bind(_ shortcut: Shortcut, to action: ShortcutAction) -> Bool {
        guard !refused.contains(shortcut) else { return false }
        bound[action] = shortcut
        return true
    }

    func unbind(_ action: ShortcutAction) { bound[action] = nil }
    func suspend() {}
    func resume() -> [ShortcutAction] { [] }
}

private final class Login: LoginItem, @unchecked Sendable {
    var state: LoginState { .off }
    func set(_ on: Bool) -> Bool { true }
}

private final class Made: ShapeProviding, @unchecked Sendable {
    var shapes: [UserShape] = []
}

private func combo(_ key: UInt32, _ modifiers: Modifiers = [.control, .option]) -> Shortcut {
    Shortcut(keyCode: key, modifiers: modifiers)
}

@MainActor
private struct Desk {
    let suite = Suite()
    let store: DefaultsStore
    let keys = Keys()
    let made = Made()
    let model: SettingsModel

    init() {
        store = suite.store()
        model = SettingsModel(store: store, shapes: made, keys: keys, login: Login())
        _ = model.bindAll()
    }

    func set(_ shortcut: Shortcut, for action: ShortcutAction) {
        model.record(action)
        model.capture(shortcut)
        model.cancelRecording()
    }
}

private let area = CGRect(x: 0, y: 0, width: 1600, height: 1000)

@MainActor @Test func theSampleShowsAsManyWindowsAsAScreenTakes() {
    let desk = Desk()
    #expect(desk.model.sample(in: area).count == 4)
    desk.model.setWindowsPerScreen(6)
    #expect(desk.model.sample(in: area).count == 6)
}

@MainActor @Test func theSampleLeavesTheChosenGap() {
    let desk = Desk()
    desk.model.setGap(20)
    let frames = desk.model.sample(in: area)
    #expect(frames[0].minX == 20)
}

@MainActor @Test func theSampleStartsWithTheShapeAPressWouldStartWith() {
    let desk = Desk()
    desk.store.setPreferredShape(.builtIn(.fourGrid), count: 4, orientation: .landscape)
    let frames = desk.model.sample(in: area)
    #expect(frames[0].width == frames[1].width && frames[0].height == frames[2].height)
}

@MainActor @Test func arrangingGoesBackToTheUsual() {
    let desk = Desk()
    #expect(desk.model.isUsualArranging)
    desk.model.setWindowsPerScreen(6)
    desk.model.setGap(12)
    desk.model.setHoldTime(0.5)
    desk.model.setAnimates(false)
    desk.model.setShowsMap(false)
    #expect(!desk.model.isUsualArranging)
    desk.model.resetArranging()
    #expect(desk.model.isUsualArranging)
    #expect(desk.store.windowsPerScreen == 4 && desk.store.gap == 4 && desk.store.holdTime == 0.25)
    #expect(desk.store.animates && desk.store.showsMap)
}

@MainActor @Test func arightsOwnKeysGoBackToTheUsual() {
    let desk = Desk()
    #expect(desk.model.hasUsualKeys)
    desk.set(combo(40), for: .arrange)
    desk.model.clear(.draw)
    #expect(!desk.model.hasUsualKeys)
    desk.model.resetKeys()
    #expect(desk.model.hasUsualKeys)
    #expect(desk.keys.bound[.arrange] == ShortcutBook.standard[.arrange])
    #expect(desk.keys.bound[.draw] == ShortcutBook.standard[.draw])
}

@MainActor @Test func keysSwappedBetweenArightsOwnGoBack() {
    let desk = Desk()
    let arrange = combo(0)
    desk.set(combo(40), for: .arrange)
    desk.set(arrange, for: .draw)
    desk.model.resetKeys()
    #expect(desk.model.hasUsualKeys)
}

@MainActor @Test func aKeyTakenBySomethingOfThePersonsIsLeftWithIt() {
    let desk = Desk()
    let shape = userShape([.inUse], seats: [CGRect(x: 0, y: 0, width: 1, height: 1)])
    desk.made.shapes = [shape]
    desk.model.refresh()
    desk.model.clear(.draw)
    desk.set(combo(2), for: .shape(shape.id))
    desk.set(combo(41), for: .draw)
    desk.model.resetKeys()
    #expect(desk.model.shortcut(for: .draw) == combo(41))
    #expect(desk.model.shortcut(for: .shape(shape.id)) == combo(2))
    #expect(desk.keys.bound[.draw] == combo(41))
}

@MainActor @Test func keysAreTakenAgainAfterARestore() {
    let desk = Desk()
    desk.model.refresh()
    var book = desk.store.shortcuts
    _ = book.set(nil, for: .draw)
    _ = book.set(combo(40), for: .arrange)
    desk.store.shortcuts = book
    desk.model.reload()
    #expect(desk.keys.bound == [.arrange: combo(40), .putBack: ShortcutBook.standard[.putBack] ?? combo(0)])
    #expect(desk.model.shortcut(for: .arrange) == combo(40))
}
