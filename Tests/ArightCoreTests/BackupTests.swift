import CoreGraphics
import Foundation
import Testing

@testable import ArightCore

/// One Mac: its saved files and choices.
private final class Mac {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent("aright-backup-\(UUID().uuidString)")
    let suite = Suite()
    let store: DefaultsStore
    let shapes: ShapeLibrary
    let layouts: LayoutLibrary
    let automations: AutomationLibrary
    let backups: Backups

    var file: URL { folder.appendingPathComponent("backup.json") }

    init() {
        store = suite.store()
        shapes = ShapeLibrary(file: folder.appendingPathComponent("shapes.json"))
        layouts = LayoutLibrary(file: folder.appendingPathComponent("layouts.json"))
        automations = AutomationLibrary(file: folder.appendingPathComponent("automations.json"))
        backups = Backups(
            store: store, shapes: shapes, layouts: layouts, automations: automations,
            safety: folder.appendingPathComponent("before-restore.json"))
    }

    deinit { try? FileManager.default.removeItem(at: folder) }

    func read() throws -> Backup { try backups.read(file).get() }

    func write(_ text: String) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data(text.utf8).write(to: file)
    }
}

private let whole = [CGRect(x: 0, y: 0, width: 1, height: 1)]

private func filled(_ mac: Mac) {
    _ = mac.shapes.save(userShape([.inUse], seats: whole))
    _ = mac.layouts.save(layout())
    _ = mac.automations.save(automation(steps: [.hideOthers(kept: [])]))
    mac.store.setPreference(.small, for: "chat")
    mac.store.setHomeScreen("Side", for: "chat")
    mac.store.setKind(.some(.editor), for: "chat")
    mac.store.learnMinimum(CGSize(width: 500, height: 300), for: "chat")
    mac.store.gap = 12
    mac.store.windowsPerScreen = 6
    mac.store.setMainShare(0.6, count: 3)
    var keys = mac.store.shortcuts
    _ = keys.set(Shortcut(keyCode: 40, modifiers: [.control, .option]), for: .draw)
    mac.store.shortcuts = keys
}

@Test func aBackupBringsEverythingToAnotherMac() throws {
    let old = Mac()
    filled(old)
    #expect(old.backups.export(to: old.file))
    let new = Mac()
    #expect(new.backups.restore(try new.backups.read(old.file).get()))
    #expect(new.shapes.shapes == old.shapes.shapes)
    #expect(new.layouts.layouts == old.layouts.layouts)
    #expect(new.automations.automations.map(\.name) == old.automations.automations.map(\.name))
    #expect(new.store.choices == old.store.choices)
    #expect(new.store.preference(for: "chat") == .small && new.store.gap == 12)
}

@Test func restoringReplacesWhatWasThereAndCanBeUndone() throws {
    let mac = Mac()
    filled(mac)
    #expect(mac.backups.export(to: mac.file))
    let kept = mac.shapes.shapes
    _ = mac.shapes.delete(kept[0].id)
    _ = mac.shapes.save(userShape([.inUse], seats: whole))
    mac.store.gap = 2
    mac.store.setPreference(.tall, for: "other")
    let before = (mac.shapes.shapes, mac.store.choices)
    #expect(!mac.backups.canUndo)
    #expect(mac.backups.restore(try mac.read()))
    #expect(mac.shapes.shapes == kept && mac.store.gap == 12)
    #expect(mac.store.savedPreferences["other"] == nil)
    #expect(mac.backups.canUndo && mac.backups.undo())
    #expect(mac.shapes.shapes == before.0 && mac.store.choices == before.1)
    #expect(!mac.backups.canUndo)
}

@Test func agreementsToCommandsDoNotTravelButStayWhereTheyWereGiven() throws {
    let mac = Mac()
    let one = layout(items: [.command("ls")], approved: ["ls"])
    _ = mac.layouts.save(one)
    #expect(mac.backups.export(to: mac.file))
    #expect(try mac.read().layouts[0].approved.isEmpty)
    #expect(mac.backups.restore(try mac.read()))
    #expect(mac.layouts.layouts[0].approved == [.command("ls")])
    let other = Mac()
    #expect(other.backups.restore(try other.backups.read(mac.file).get()))
    #expect(other.layouts.layouts[0].waiting == [.command("ls")])
}

@Test func anAutomationUnknownHereArrivesSwitchedOff() throws {
    let mac = Mac()
    var known = automation("Known", steps: [.hideOthers(kept: [])])
    _ = mac.automations.save(known)
    var changed = automation("Changed", steps: [.hideOthers(kept: [])])
    _ = mac.automations.save(changed)
    #expect(mac.backups.export(to: mac.file))
    changed.steps = [.wait(seconds: 1)]
    _ = mac.automations.save(changed)
    known.name = "Renamed since"
    _ = mac.automations.save(known)
    #expect(mac.backups.restore(try mac.read()))
    #expect(mac.automations.automations.map(\.isOn) == [true, false])
}

@Test func anAutomationsCommandNewToThisMacComesOnlyWithAYes() throws {
    let old = Mac()
    let link = try #require(URL(string: "shortcuts://run-shortcut?name=x"))
    let page = try #require(URL(string: "https://example.com"))
    _ = old.automations.save(automation(steps: [.open(.command("say hi")), .link(link), .link(page)]))
    #expect(old.backups.export(to: old.file))
    let new = Mac()
    let backup = try new.backups.read(old.file).get()
    #expect(new.backups.asking(backup) == ["say hi", link.absoluteString])
    #expect(new.backups.restore(backup))
    #expect(new.automations.automations[0].steps == [.link(page)])
    #expect(new.backups.restore(backup, allowing: true))
    #expect(new.automations.automations[0].steps.count == 3)
    #expect(!new.automations.automations[0].isOn)
}

@Test func commandsAlreadyHereStayWithoutAsking() throws {
    let mac = Mac()
    _ = mac.automations.save(automation(steps: [.open(.command("say hi"))]))
    #expect(mac.backups.export(to: mac.file))
    let backup = try mac.read()
    #expect(mac.backups.asking(backup).isEmpty)
    #expect(mac.backups.restore(backup))
    #expect(mac.automations.automations[0].steps == [.open(.command("say hi"))])
    #expect(mac.automations.automations[0].isOn)
}

@Test func textThatWouldNotShowAsItIsRefusesTheFile() throws {
    let mac = Mac()
    _ = mac.layouts.save(layout(items: [.command("ls \u{202E}x")]))
    #expect(mac.backups.export(to: mac.file))
    #expect(mac.backups.read(mac.file) == .failure(.hidden))
}

@Test func shortcutsFromAFileFollowTheRules() throws {
    let mac = Mac()
    #expect(mac.backups.export(to: mac.file))
    var backup = try mac.read()
    // A bare letter would take it from every app.
    let text = #"{"entries":[{"action":{"draw":{}},"shortcut":{"keyCode":0,"modifiers":0}}]}"#
    backup.choices.shortcuts = try JSONDecoder().decode(ShortcutBook.self, from: Data(text.utf8))
    #expect(mac.backups.restore(backup))
    #expect(mac.store.shortcuts[.draw] == nil)
    #expect(mac.store.shortcuts[.arrange] == ShortcutBook.standard[.arrange])
}

@Test func otherFilesAreNotBackups() throws {
    let mac = Mac()
    filled(mac)
    #expect(mac.shapes.export(to: mac.file))
    #expect(mac.backups.read(mac.file) == .failure(.unreadable))
    try mac.write("hello")
    #expect(mac.backups.read(mac.file) == .failure(.unreadable))
    try mac.write(#"{"version": 99, "kind": "aright-backup"}"#)
    #expect(mac.backups.read(mac.file) == .failure(.newerVersion))
    try mac.write(String(repeating: " ", count: 6_000_000))
    #expect(mac.backups.read(mac.file) == .failure(.tooLarge))
}

@MainActor @Test func aFileIsShownBeforeItReplacesAnything() throws {
    let mac = Mac()
    filled(mac)
    #expect(mac.backups.export(to: mac.file))
    mac.store.gap = 2
    var told = 0
    let model = BackupModel(backups: mac.backups, changed: { told += 1 })
    model.choose(mac.file)
    #expect(model.pending?.shapes.count == 1 && mac.store.gap == 2)
    model.cancel()
    #expect(model.pending == nil)
    model.choose(mac.file)
    model.confirm()
    #expect(model.pending == nil && mac.store.gap == 12 && model.message == .restored && model.canUndo && told == 1)
    model.undo()
    #expect(mac.store.gap == 2 && model.message == .undone && !model.canUndo && told == 2)
}

@MainActor @Test func savingSaysSoAndABadFileSaysWhy() throws {
    let mac = Mac()
    let model = BackupModel(backups: mac.backups)
    model.save(to: mac.file)
    #expect(model.message == .saved)
    try mac.write("hello")
    model.choose(mac.file)
    #expect(model.pending == nil && model.message == .refused(.unreadable))
}
