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
    func resume() -> [ShortcutAction] {
        suspended = false
        return bound.filter { refused.contains($0.value) }.map(\.key)
    }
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

private final class Waiting: AutomationProviding, @unchecked Sendable {
    var automations: [Automation] = []
    var isComplete: Bool { true }
    var removed: Set<UUID> { [] }
}

@MainActor @Test func anAutomationStartedByKeysHasThemOnlyWhileItIs() {
    var one = Automation(id: UUID(), name: "Calls", isOn: true, trigger: .shortcut, steps: [], putsBack: false)
    let list = Waiting()
    list.automations = [one]
    let keys = Keys()
    let suite = Suite()
    let model = SettingsModel(
        store: suite.store(), shapes: NoShapes(), automations: list, keys: keys, login: Login())
    let action = ShortcutAction.automation(one.id)
    #expect(model.rows.last?.action == action && model.rows.last?.name == "Calls")
    model.record(action)
    model.capture(combo(40))
    #expect(keys.bound[action] == combo(40))
    one.trigger = .wake
    list.automations = [one]
    model.refresh()
    #expect(keys.bound[action] == nil && !model.rows.contains { $0.action == action })
    one.trigger = .shortcut
    list.automations = [one]
    model.refresh()
    #expect(keys.bound[action] == combo(40))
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

private final class Saved: LayoutProviding, @unchecked Sendable {
    var layouts: [Layout] = []
    var isComplete = true
    var removed: Set<UUID> = []
}

@MainActor
private func settings(_ saved: Saved, _ suite: Suite, _ keys: Keys) -> SettingsModel {
    SettingsModel(store: suite.store(), shapes: NoShapes(), layouts: saved, keys: keys, login: Login())
}

@MainActor @Test func aLayoutCanHaveItsOwnKeys() {
    let (suite, keys, saved) = (Suite(), Keys(), Saved())
    let mine = layout()
    saved.layouts = [mine]
    let model = settings(saved, suite, keys)
    #expect(model.rows.last == ShortcutLine(action: .layout(mine.id), name: "Shipping", shortcut: nil, isTaken: false))
    model.record(.layout(mine.id))
    model.capture(combo(38))
    #expect(keys.bound[.layout(mine.id)] == combo(38) && model.shortcut(for: .layout(mine.id)) == combo(38))
}

@MainActor @Test func keysOfADeletedLayoutAreGivenUpAndComeBackWithIt() {
    let (suite, keys, saved) = (Suite(), Keys(), Saved())
    let mine = layout()
    saved.layouts = [mine]
    let model = settings(saved, suite, keys)
    model.record(.layout(mine.id))
    model.capture(combo(38))
    saved.layouts = []
    model.refresh()
    #expect(keys.bound[.layout(mine.id)] == nil && suite.store().shortcuts[.layout(mine.id)] == nil)
    saved.layouts = [mine]
    model.refresh()
    #expect(keys.bound[.layout(mine.id)] == combo(38) && suite.store().shortcuts[.layout(mine.id)] == combo(38))
}

@MainActor @Test func keysGivenToSomethingElseMeanwhileStayThere() {
    let (suite, keys, saved) = (Suite(), Keys(), Saved())
    let (mine, other) = (layout(), layout("Other"))
    saved.layouts = [mine, other]
    let model = settings(saved, suite, keys)
    model.record(.layout(mine.id))
    model.capture(combo(38))
    saved.layouts = [other]
    model.refresh()
    model.record(.layout(other.id))
    model.capture(combo(38))
    saved.layouts = [mine, other]
    model.refresh()
    #expect(model.shortcut(for: .layout(mine.id)) == nil && keys.bound[.layout(other.id)] == combo(38))
}

@MainActor @Test func keysAreKeptWhileTheLayoutsCannotAllBeRead() {
    let (suite, keys, saved) = (Suite(), Keys(), Saved())
    let id = UUID()
    var book = ShortcutBook.standard
    _ = book.set(combo(38), for: .layout(id))
    suite.store().shortcuts = book
    saved.isComplete = false
    let model = settings(saved, suite, keys)
    model.refresh()
    #expect(suite.store().shortcuts[.layout(id)] == combo(38))
}

@MainActor @Test func keysOfADeletedLayoutGoEvenWhileSomeCannotBeRead() {
    let (suite, keys, saved) = (Suite(), Keys(), Saved())
    let mine = layout()
    saved.layouts = [mine]
    saved.isComplete = false
    let model = settings(saved, suite, keys)
    model.record(.layout(mine.id))
    model.capture(combo(38))
    saved.layouts = []
    saved.removed = [mine.id]
    model.refresh()
    #expect(keys.bound[.layout(mine.id)] == nil && suite.store().shortcuts[.layout(mine.id)] == nil)
}

@MainActor @Test func aShortcutThatCannotBeTakenAgainIsMarked() {
    let panel = Panel()
    _ = panel.model.bindAll()
    panel.model.record(.draw)
    // Another app took put back's keys while Aright had given them up.
    panel.keys.refused = [combo(0, [.control, .option, .shift])]
    panel.model.cancelRecording()
    #expect(panel.model.rows.first { $0.action == .putBack }?.isTaken == true)
    #expect(panel.model.rows.first { $0.action == .arrange }?.isTaken == false)
}

@MainActor @Test func choosingAnAppearanceSavesItAndSaysSo() {
    let suite = Suite()
    let store = suite.store()
    var told: [AppearanceChoice] = []
    let model = SettingsModel(
        store: store, shapes: NoShapes(), keys: Keys(), login: Login(), appearanceChanged: { told.append($0) })
    #expect(model.appearance == .matchMac)
    model.setAppearance(.dark)
    #expect(model.appearance == .dark && store.appearance == .dark && told == [.dark])
}

@MainActor @Test func choosingASurfaceSavesItAndSaysSo() {
    let suite = Suite()
    let store = suite.store()
    var told: [SurfaceChoice] = []
    let model = SettingsModel(
        store: store, shapes: NoShapes(), keys: Keys(), login: Login(), surfaceChanged: { told.append($0) })
    #expect(model.surface == .glass)
    model.setSurface(.solid)
    #expect(model.surface == .solid && store.surface == .solid && told == [.solid])
}
