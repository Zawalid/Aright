import Foundation
import Testing

@testable import ArightCore

private let chrome = "com.google.Chrome"

private final class Quiet: SoundSwitching, @unchecked Sendable {
    private let lock = NSLock()
    private var chosen = "u"
    func outputs() -> [SoundOutput] {
        [SoundOutput(uid: "u", name: "Speakers"), SoundOutput(uid: "other", name: "Other")]
    }
    func current() -> String? { lock.withLock { chosen } }
    func choose(_ uid: String) -> Bool {
        lock.withLock { chosen = uid }
        return true
    }
}

@MainActor
private final class Count {
    var value = 0
}

@MainActor
private final class Ended {
    var reports: [RunReport] = []
}

@MainActor
private struct Page {
    let suite = Suite()
    let file = FileManager.default.temporaryDirectory.appendingPathComponent("aright-am-\(UUID().uuidString).json")
    let library: AutomationLibrary
    let system: FakeWindowSystem
    let launcher: FakeLauncher
    let changes = Count()
    let ended = Ended()
    let runner: AutomationRunner
    let model: AutomationsModel

    init(_ automations: [Automation] = []) {
        library = AutomationLibrary(file: file)
        for automation in automations { _ = library.save(automation) }
        system = FakeWindowSystem([raw(1, chrome)], focused: 1)
        launcher = FakeLauncher(system)
        let engine = Engine(system: system, store: suite.store(), launcher: launcher, pause: { _ in })
        let sound = Quiet()
        runner = AutomationRunner(
            engine: engine, library: library, layouts: NoLayouts(), shapes: NoShapes(), system: system,
            launcher: launcher, sound: sound)
        let changes = self.changes
        let ended = self.ended
        model = AutomationsModel(
            library: library, layouts: NoLayouts(), shapes: NoShapes(), system: system, sound: sound,
            runner: runner, name: { $0.uppercased() }, changed: { changes.value += 1 },
            ended: { ended.reports.append($0) })
    }

    var first: Automation? { model.screen.automations.first }
}

@MainActor @Test func theMacsThingsAreListed() async {
    let gone = automation(trigger: .appOpens("gone.app"), steps: [.hideOthers(kept: ["kept.app"])])
    let page = Page([gone])
    await page.model.appear()
    #expect(page.model.screen.displays == ["Built-in", "Side"])
    #expect(page.model.screen.outputs.map(\.uid) == ["u", "other"])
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
    if let report { page.model.note(report) }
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

@MainActor @Test func deletingOrRetriggeringAnActiveAutomationEndsIt() async {
    for retrigger in [false, true] {
        let one = automation(
            trigger: .appOpens(chrome), steps: [.sound(uid: "other", name: "O")], putsBack: true)
        let page = Page([one])
        _ = await page.runner.handle(Firing(starts: [one.id], ends: []))
        if retrigger {
            var next = one
            next.trigger = .wake
            page.model.change(next)
        } else {
            page.model.delete(one.id)
        }
        await page.model.settled()
        #expect(page.ended.reports.map(\.automation) == [one.id], "retrigger \(retrigger)")
    }
}

@MainActor @Test func aRunIsShownInTheHistory() async {
    let one = automation(steps: [.layout(UUID())])
    let page = Page([one])
    if let report = await page.model.tryIt(one.id) { page.model.note(report) }
    #expect(page.model.screen.history[one.id]?.map(\.result) == [.skipped(1)])
}

@MainActor @Test func whatCameOfARunIsNamed() {
    let one = automation()
    let page = Page([one])
    let report = { (stopped: Bool, outcome: Outcome?, ending: Bool) in
        RunReport(automation: one.id, skipped: [], stopped: stopped, outcome: outcome, ending: ending)
    }
    page.model.note(report(false, nil, false), at: Date(timeIntervalSince1970: 1))
    page.model.note(report(true, nil, false), at: Date(timeIntervalSince1970: 2))
    page.model.note(report(false, .restored, true), at: Date(timeIntervalSince1970: 3))
    page.model.note(report(true, .needsPermission, false), at: Date(timeIntervalSince1970: 4))
    #expect(page.model.screen.history[one.id]?.map(\.result) == [.needsPermission, .putBack, .stopped, .ran])
}

@MainActor @Test func thePageOpensTheFirstAutomation() {
    let (a, b) = (automation("a"), automation("b"))
    let page = Page([a, b])
    #expect(page.model.screen.editing == a)
    page.model.select(b.id)
    #expect(page.model.screen.editing == b)
    page.model.select(nil)
    #expect(page.model.screen.editing == a)
}

@MainActor @Test func deletingTheOpenAutomationShowsItsNeighbour() {
    let (a, b, c) = (automation("a"), automation("b"), automation("c"))
    let page = Page([a, b, c])
    page.model.select(b.id)
    page.model.delete(b.id)
    #expect(page.model.screen.editing == c)
    page.model.delete(c.id)
    #expect(page.model.screen.editing == a)
    page.model.delete(a.id)
    #expect(page.model.screen.editing == nil)
}

@MainActor @Test func aNewOrReturnedAutomationIsSelected() {
    let page = Page([automation("a")])
    page.model.create(.wake, name: "New")
    #expect(page.model.screen.editing?.name == "New")
    guard let id = page.model.screen.editing?.id else { return }
    page.model.delete(id)
    page.model.undoDelete()
    #expect(page.model.screen.editing?.id == id)
}

@MainActor @Test func aTryIsRememberedOnceByWhoeverSaysIt() async {
    let one = automation(steps: [.layout(UUID())])
    let page = Page([one])
    guard let report = await page.model.tryIt(one.id) else {
        Issue.record("nothing ran")
        return
    }
    // The app notes every report it says, a try included.
    page.model.note(report)
    #expect(page.model.screen.history[one.id]?.count == 1)
}
