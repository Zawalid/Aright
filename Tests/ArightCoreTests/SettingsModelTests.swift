import Foundation
import Testing

@testable import ArightCore

private final class Keys: ShortcutRegistrar, @unchecked Sendable {
    var bound: [ShortcutAction: Shortcut] = [:]
    var calls: [String] = []
    var refused: Set<Shortcut> = []
    var suspended = false

    func bind(_ shortcut: Shortcut, to action: ShortcutAction) -> Bool {
        calls.append("bind \(action)")
        guard !refused.contains(shortcut) else { return false }
        bound[action] = shortcut
        return true
    }

    func unbind(_ action: ShortcutAction) {
        calls.append("unbind \(action)")
        bound[action] = nil
    }

    func suspend() { suspended = true }
    func resume() { suspended = false }
}

private final class Login: LoginItem, @unchecked Sendable {
    var isOn = false
    var fails = false

    var state: LoginState { isOn ? .on : .off }

    func set(_ on: Bool) -> Bool {
        guard !fails else { return false }
        isOn = on
        return true
    }
}

private func combo(_ key: UInt32, _ modifiers: Modifiers = [.control, .option]) -> Shortcut {
    Shortcut(keyCode: key, modifiers: modifiers)
}

@MainActor
private struct Panel {
    let suite = Suite()
    let store: DefaultsStore
    let keys = Keys()
    let login = Login()
    let model: SettingsModel
    let shape = userShape([.inUse], seats: [unit(0, 0, 1, 1)])
    private let list: Shapes

    final class Shapes: ShapeProviding, @unchecked Sendable {
        var shapes: [UserShape] = []
    }

    init() {
        store = suite.store()
        let list = Shapes()
        list.shapes = [shape]
        self.list = list
        model = SettingsModel(store: store, shapes: list, keys: keys, login: login)
    }

    func removeShapes() { list.shapes = [] }
}

@MainActor @Test func startingBindsEveryShortcutInTheBook() {
    let panel = Panel()
    #expect(panel.model.bindAll() == [])
    #expect(panel.keys.bound.keys.count == 3)
    #expect(panel.model.rows.map(\.action) == [.arrange, .putBack, .draw, .shape(panel.shape.id)])
}

@MainActor @Test func bindingSaysWhichOnesAnotherAppHas() {
    let panel = Panel()
    panel.keys.refused = [combo(2)]
    #expect(panel.model.bindAll() == [.draw])
}

@MainActor @Test func newKeysRebindOnlyTheirAction() {
    let panel = Panel()
    _ = panel.model.bindAll()
    panel.keys.calls = []
    panel.model.record(.draw)
    #expect(panel.model.listening == .draw && panel.keys.suspended)
    panel.model.capture(combo(38))
    #expect(panel.model.listening == nil && !panel.keys.suspended)
    #expect(panel.keys.calls == ["unbind draw", "bind draw"])
    #expect(panel.store.shortcuts[.draw] == combo(38))
}

@MainActor @Test func refusedKeysKeepListeningAndTheOldShortcut() {
    let panel = Panel()
    panel.model.record(.draw)
    panel.model.capture(combo(0))
    #expect(panel.model.refusal == .usedBy(.arrange))
    #expect(panel.model.listening == .draw && panel.keys.suspended)
    #expect(panel.store.shortcuts[.draw] == combo(2))
}

@MainActor @Test func keysAnotherAppHasAreGivenUpAndTheOldOnesTakenBack() {
    let panel = Panel()
    _ = panel.model.bindAll()
    panel.keys.refused = [combo(38)]
    panel.model.record(.draw)
    panel.model.capture(combo(38))
    #expect(panel.model.refusal == .taken && panel.model.listening == .draw)
    #expect(panel.keys.bound[.draw] == combo(2))
    #expect(panel.store.shortcuts[.draw] == combo(2))
}

@MainActor @Test func leavingTheRecorderPutsTheKeysBack() {
    let panel = Panel()
    panel.model.record(.draw)
    panel.model.cancelRecording()
    #expect(panel.model.listening == nil && panel.model.refusal == nil && !panel.keys.suspended)
}

@MainActor @Test func clearingUnbindsButNeverArrange() {
    let panel = Panel()
    _ = panel.model.bindAll()
    panel.model.clear(.draw)
    #expect(panel.keys.bound[.draw] == nil && panel.store.shortcuts[.draw] == nil)
    panel.model.clear(.arrange)
    #expect(panel.store.shortcuts[.arrange] != nil && panel.keys.bound[.arrange] != nil)
}

@MainActor @Test func aDeletedShapeLosesItsShortcut() {
    let panel = Panel()
    panel.model.record(.shape(panel.shape.id))
    panel.model.capture(combo(38))
    panel.removeShapes()
    panel.model.refresh()
    #expect(panel.keys.bound[.shape(panel.shape.id)] == nil)
    #expect(panel.store.shortcuts[.shape(panel.shape.id)] == nil)
    #expect(panel.model.rows.count == 3)
}

@MainActor @Test func choicesAreClampedAndKept() {
    let panel = Panel()
    panel.model.setWindowsPerScreen(12)
    panel.model.setGap(99)
    panel.model.setHoldTime(0)
    panel.model.setAnimates(false)
    panel.model.setShowsMap(false)
    panel.model.setShowsDockIcon(true)
    #expect(panel.model.windowsPerScreen == 6 && panel.model.gap == 24 && panel.model.holdTime == 0.15)
    #expect(!panel.model.animates && !panel.model.showsMap && panel.model.showsDockIcon)
    #expect(panel.suite.store().showsMap == false && panel.suite.store().showsDockIcon)
}

@MainActor @Test func openAtLoginFollowsWhatTheSystemSays() {
    let panel = Panel()
    panel.model.setOpensAtLogin(true)
    #expect(panel.model.login == .on)
    panel.login.fails = true
    panel.model.setOpensAtLogin(false)
    #expect(panel.model.login == .on && panel.model.loginFailed)
}

@MainActor @Test func aShortcutAnotherAppHasIsMarkedOnItsRow() {
    let panel = Panel()
    panel.keys.refused = [combo(2)]
    _ = panel.model.bindAll()
    #expect(panel.model.rows.filter(\.isTaken).map(\.action) == [.draw])
    panel.model.record(.draw)
    panel.model.capture(combo(38))
    #expect(panel.model.rows.filter(\.isTaken).isEmpty)
}

@MainActor @Test func anOldShortcutThatCannotBeTakenBackIsMarked() {
    let panel = Panel()
    _ = panel.model.bindAll()
    panel.keys.refused = [combo(38), combo(2)]
    panel.model.record(.draw)
    panel.model.capture(combo(38))
    #expect(panel.model.rows.filter(\.isTaken).map(\.action) == [.draw])
}

@MainActor @Test func keysForAShapeThatIsGoneAreNotKept() {
    let panel = Panel()
    _ = panel.model.bindAll()
    panel.model.record(.shape(panel.shape.id))
    panel.removeShapes()
    panel.model.capture(combo(38))
    #expect(panel.model.listening == nil && !panel.keys.suspended)
    #expect(panel.keys.bound[.shape(panel.shape.id)] == nil)
    #expect(panel.store.shortcuts[.shape(panel.shape.id)] == nil)
}
