import CoreGraphics
import Foundation
import Testing

@testable import ArightCore

private let whole = [CGRect(x: 0, y: 0, width: 1, height: 1)]

/// One Mac's saved things.
private final class Mac {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent("aright-share-\(UUID().uuidString)")
    let shapes: ShapeLibrary
    let layouts: LayoutLibrary
    let automations: AutomationLibrary
    let sharing: AutomationSharing

    var file: URL { folder.appendingPathComponent("one.json") }

    init() {
        shapes = ShapeLibrary(file: folder.appendingPathComponent("shapes.json"))
        layouts = LayoutLibrary(file: folder.appendingPathComponent("layouts.json"))
        automations = AutomationLibrary(file: folder.appendingPathComponent("automations.json"))
        sharing = AutomationSharing(shapes: shapes, layouts: layouts, automations: automations)
    }

    deinit { try? FileManager.default.removeItem(at: folder) }

    func write(_ text: String) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data(text.utf8).write(to: file)
    }
}

@Test func oneAutomationTravelsWithWhatItUses() throws {
    let old = Mac()
    let command = OpenItem.command("make serve")
    let used = layout(items: [command], approved: ["make serve"])
    let spare = layout("Spare")
    let shape = userShape([.inUse], seats: whole)
    _ = old.layouts.save(used)
    _ = old.layouts.save(spare)
    _ = old.shapes.save(shape)
    let one = automation(steps: [.layout(used.id), .shape(shape.id)])
    _ = old.automations.save(one)
    #expect(old.sharing.export(one.id, to: old.file))
    let new = Mac()
    let shared = try new.sharing.read(old.file).get()
    #expect(new.automations.automations.isEmpty)
    let added = try #require(new.sharing.add(shared))
    #expect(added != one.id)
    let arrived = try #require(new.automations.automations.first)
    #expect(arrived.id == added && !arrived.isOn && arrived.steps == one.steps && arrived.name == one.name)
    #expect(new.layouts.layouts.map(\.id) == [used.id])
    #expect(new.layouts.layouts[0].approved.isEmpty)
    #expect(new.shapes.shapes == [shape])
}

@Test func whatIsAlreadyHereIsKeptAsItIs() throws {
    let mac = Mac()
    var used = layout()
    _ = mac.layouts.save(used)
    let one = automation("Desk", steps: [.layout(used.id)])
    _ = mac.automations.save(one)
    #expect(mac.sharing.export(one.id, to: mac.file))
    used.name = "Renamed since"
    _ = mac.layouts.save(used)
    _ = try #require(try mac.sharing.add(mac.sharing.read(mac.file).get()))
    #expect(mac.layouts.layouts == [used])
    #expect(mac.automations.automations.map(\.name) == ["Desk", "Desk 2"])
}

@Test func whatItWouldRunComesOnlyWithAYes() throws {
    let old = Mac()
    let link = try #require(URL(string: "shortcuts://run-shortcut?name=x"))
    let one = automation(steps: [.open(.command("say hi")), .link(link), .hideOthers(kept: [])])
    _ = old.automations.save(one)
    #expect(old.sharing.export(one.id, to: old.file))
    let new = Mac()
    let shared = try new.sharing.read(old.file).get()
    #expect(shared.asking == ["say hi", link.absoluteString])
    _ = new.sharing.add(shared)
    #expect(new.automations.automations[0].steps == [.hideOthers(kept: [])])
    _ = new.sharing.add(shared, allowing: true)
    #expect(new.automations.automations[1].steps == one.steps)
}

@Test func otherFilesAreNotTakenForAnAutomation() throws {
    let mac = Mac()
    try mac.write(#"{"kind":"aright-backup","version":1}"#)
    #expect(mac.sharing.read(mac.file) == .failure(.unreadable))
    try mac.write(#"{"kind":"aright-automation","version":2}"#)
    #expect(mac.sharing.read(mac.file) == .failure(.newerVersion))
    try mac.write(String(repeating: " ", count: 5_000_001))
    #expect(mac.sharing.read(mac.file) == .failure(.tooLarge))
}

@Test func aHiddenCharacterRefusesTheFile() throws {
    let mac = Mac()
    let one = automation(steps: [.open(.command("say hi\u{202E}"))])
    _ = mac.automations.save(one)
    #expect(mac.sharing.export(one.id, to: mac.file))
    #expect(mac.sharing.read(mac.file) == .failure(.hidden))
}

@MainActor
@Test func thePageShowsWhatAFileHoldsBeforeAddingIt() throws {
    let mac = Mac()
    let one = automation("Desk", steps: [.hideOthers(kept: [])])
    _ = mac.automations.save(one)
    let suite = Suite()
    let system = FakeWindowSystem([], focused: nil)
    let engine = Engine(system: system, store: suite.store(), shapes: mac.shapes, launcher: NoLauncher())
    let runner = AutomationRunner(
        engine: engine, library: mac.automations, layouts: mac.layouts, shapes: mac.shapes, system: system,
        launcher: NoLauncher(), sound: NoSound())
    var added = 0
    let model = AutomationsModel(
        library: mac.automations, layouts: mac.layouts, shapes: mac.shapes, system: system, sound: NoSound(),
        runner: runner, name: { _ in nil }, sharing: mac.sharing, imported: { added += 1 })
    model.export(one.id, to: mac.file)
    #expect(model.screen.message == .saved)
    model.read(mac.file)
    #expect(model.screen.incoming?.automation.name == "Desk")
    #expect(mac.automations.automations.count == 1)
    model.cancelIncoming()
    #expect(model.screen.incoming == nil)
    model.read(mac.file)
    model.addIncoming()
    #expect(model.screen.incoming == nil && mac.automations.automations.count == 2 && added == 1)
    #expect(model.screen.editing?.name == "Desk 2")
    try mac.write("nonsense")
    model.read(mac.file)
    #expect(model.screen.message == .refusedFile(.unreadable) && model.screen.incoming == nil)
}

private final class Open: @unchecked Sendable {
    var apps: Set<String> = []
}

@MainActor
@Test func theStatusFollowsAppsAndScreensWhileThePageIsOpen() {
    let mac = Mac()
    var one = automation(steps: [.hideOthers(kept: [])])
    one.conditions = [.app("chat", open: true)]
    _ = mac.automations.save(one)
    let suite = Suite()
    let system = FakeWindowSystem([], focused: nil)
    let engine = Engine(system: system, store: suite.store(), shapes: mac.shapes, launcher: NoLauncher())
    let runner = AutomationRunner(
        engine: engine, library: mac.automations, layouts: mac.layouts, shapes: mac.shapes, system: system,
        launcher: NoLauncher(), sound: NoSound())
    let open = Open()
    let model = AutomationsModel(
        library: mac.automations, layouts: mac.layouts, shapes: mac.shapes, system: system, sound: NoSound(),
        runner: runner, name: { _ in nil }, running: { open.apps.contains($0) })
    #expect(model.screen.running.isEmpty)
    open.apps = ["chat"]
    model.notice(.appOpened("chat"))
    #expect(model.screen.running == ["chat"])
    model.notice(.displays(["Studio"]))
    #expect(model.screen.displays == ["Studio"])
}
