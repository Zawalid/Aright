import Foundation
import Testing

@testable import ArightCore

private let chrome = "com.google.Chrome"

private final class Quiet: SoundSwitching, @unchecked Sendable {
    func outputs() -> [SoundOutput] { [SoundOutput(uid: "u", name: "Speakers")] }
    func current() -> String? { "u" }
    func choose(_ uid: String) -> Bool { true }
}

@MainActor
private final class Count {
    var value = 0
}

@MainActor
private struct Page {
    let suite = Suite()
    let file = FileManager.default.temporaryDirectory.appendingPathComponent("aright-am-\(UUID().uuidString).json")
    let library: AutomationLibrary
    let system: FakeWindowSystem
    let launcher: FakeLauncher
    let changes = Count()
    let model: AutomationsModel

    init(_ automations: [Automation] = []) {
        library = AutomationLibrary(file: file)
        for automation in automations { _ = library.save(automation) }
        system = FakeWindowSystem([raw(1, chrome)], focused: 1)
        launcher = FakeLauncher(system)
        let engine = Engine(system: system, store: suite.store(), launcher: launcher, pause: { _ in })
        let runner = AutomationRunner(
            engine: engine, library: library, layouts: NoLayouts(), shapes: NoShapes(), system: system,
            launcher: launcher, sound: Quiet())
        let changes = self.changes
        model = AutomationsModel(
            library: library, layouts: NoLayouts(), shapes: NoShapes(), system: system, sound: Quiet(),
            runner: runner, name: { $0.uppercased() }, changed: { changes.value += 1 })
    }

    var first: Automation? { model.screen.automations.first }
}

@MainActor @Test func theMacsThingsAreListed() async {
    let gone = automation(trigger: .appOpens("gone.app"), steps: [.hideOthers(kept: ["kept.app"])])
    let page = Page([gone])
    await page.model.appear()
    #expect(page.model.screen.displays == ["Built-in", "Side"])
    #expect(page.model.screen.outputs.map(\.uid) == ["u"])
    #expect(page.model.screen.apps.map(\.bundleID) == [chrome, "gone.app", "kept.app"])
}

@MainActor @Test func aNewOneStartsOffAndCannotBeSwitchedOnEmpty() {
    let page = Page()
    page.model.create(.wake, name: "Automation")
    page.model.create(.wake, name: "Automation")
    #expect(page.library.automations.map(\.name) == ["Automation", "Automation 2"])
    #expect(page.library.automations.allSatisfy { !$0.isOn && $0.steps.isEmpty && !$0.putsBack })
    guard var next = page.first else {
        Issue.record("none made")
        return
    }
    next.isOn = true
    page.model.change(next)
    #expect(page.first?.isOn == false)
    next.steps = [.hideOthers(kept: [])]
    page.model.change(next)
    #expect(page.library.automations.first?.isOn == true && page.changes.value == 3)
}

@MainActor @Test func aNewOneThatCanEndPutsThingsBack() {
    let page = Page()
    page.model.create(.appOpens(chrome), name: "A")
    #expect(page.first?.putsBack == true)
}

@MainActor @Test func aNameBeingRetypedIsNotSavedEmpty() async {
    let page = Page([automation("Desk")])
    guard var next = page.first else { return }
    next.name = ""
    page.model.change(next)
    await page.model.appear()
    #expect(page.first?.name == "" && page.library.automations.first?.name == "Desk")
}

@MainActor @Test func addingAStepRefusesWhatWouldRunOrIsAFile() throws {
    let page = Page([automation()])
    let id = page.library.automations[0].id
    page.model.add(.open(.file("/usr/bin/true")), to: id)
    #expect(page.model.screen.message == .refusedItem)
    page.model.add(.link(try #require(URL(string: "file:///etc/hosts"))), to: id)
    #expect(page.model.screen.message == .refusedLink)
    page.model.add(.link(try #require(URL(string: "nothing"))), to: id)
    #expect(page.library.automations[0].steps.isEmpty)
    page.model.add(.link(try #require(URL(string: "veil://on"))), to: id)
    page.model.add(.open(.command("make")), to: id)
    #expect(page.library.automations[0].steps.count == 2 && page.model.screen.message == nil)
}

@MainActor @Test func aDeletedAutomationComesBackAtItsPlace() {
    let (a, b) = (automation("a"), automation("b"))
    let page = Page([a, b])
    page.model.delete(a.id)
    #expect(page.library.automations == [b] && page.model.screen.deleted == a)
    page.model.undoDelete()
    #expect(page.library.automations == [a, b] && page.model.screen.deleted == nil)
}

@MainActor @Test func tryingSaysWhatWasSkippedUntilItIsChanged() async {
    let gone = AutomationStep.layout(UUID())
    let one = automation(steps: [gone])
    let page = Page([one])
    let report = await page.model.tryIt(one.id)
    #expect(report?.skipped == [gone] && page.model.screen.skipped[one.id] == [gone])
    guard var next = page.first else { return }
    next.steps = []
    page.model.change(next)
    #expect(page.model.screen.skipped[one.id] == nil)
}

@MainActor @Test func onlyTimesSwitchedOnAreWatched() {
    let time = DayTime(hour: 9, minute: 0, weekdays: [2])
    let on = automation(trigger: .time(time), steps: [.hideOthers(kept: [])])
    let page = Page([on, automation(on: false, trigger: .time(time)), automation()])
    #expect(page.model.times.map(\.0) == [on.id] && page.model.times.map(\.1) == [time])
}
