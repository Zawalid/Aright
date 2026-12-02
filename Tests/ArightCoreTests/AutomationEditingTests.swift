import Foundation
import Testing

@testable import ArightCore

private let chrome = "com.google.Chrome"

private final class Silence: SoundSwitching, @unchecked Sendable {
    func outputs() -> [SoundOutput] { [] }
    func current() -> String? { nil }
    func choose(_ uid: String) -> Bool { false }
}

@MainActor
private struct Page {
    let file = FileManager.default.temporaryDirectory.appendingPathComponent("aright-ae-\(UUID().uuidString).json")
    let library: AutomationLibrary
    let model: AutomationsModel

    init(_ automations: [Automation]) {
        library = AutomationLibrary(file: file)
        for automation in automations { _ = library.save(automation) }
        let suite = Suite()
        let system = FakeWindowSystem([raw(1, chrome)], focused: 1)
        let launcher = FakeLauncher(system)
        let engine = Engine(system: system, store: suite.store(), launcher: launcher, pause: { _ in })
        let runner = AutomationRunner(
            engine: engine, library: library, layouts: NoLayouts(), shapes: NoShapes(), system: system,
            launcher: launcher, sound: Silence())
        model = AutomationsModel(
            library: library, layouts: NoLayouts(), shapes: NoShapes(), system: system, sound: Silence(),
            runner: runner, name: { $0 })
    }

    var names: [String] { model.screen.automations.map(\.name) }
    var steps: [AutomationStep] { model.screen.editing?.steps ?? [] }
}

private func made(_ name: String, on: Bool = true, steps: [AutomationStep] = [.hideOthers(kept: [])]) -> Automation {
    Automation(id: UUID(), name: name, isOn: on, trigger: .wake, steps: steps, putsBack: false)
}

@MainActor @Test func aCopyOfAnAutomationFollowsItSwitchedOffAndIsShown() {
    let first = made("Calls")
    let page = Page([first, made("Morning")])
    page.model.duplicate(first.id, name: "Calls copy")
    #expect(page.names == ["Calls", "Calls copy", "Morning"])
    let copy = page.model.screen.editing
    #expect(copy?.name == "Calls copy" && copy?.isOn == false && copy?.steps == first.steps && copy?.id != first.id)
    page.model.duplicate(first.id, name: "Calls copy")
    #expect(page.names.contains("Calls copy 2"))
}

@MainActor @Test func automationsCanBePutInAnotherOrder() {
    let all = [made("a"), made("b"), made("c")]
    let page = Page(all)
    page.model.move(all[0].id, onto: all[2].id)
    #expect(page.names == ["b", "c", "a"])
    page.model.move(all[0].id, by: -1)
    #expect(page.names == ["b", "a", "c"])
    page.model.move(all[1].id, by: -1)
    #expect(page.names == ["b", "a", "c"])
    #expect(page.library.automations.map(\.name) == ["b", "a", "c"])
}

@MainActor @Test func stepsCanBePutInAnotherOrderAndChangedWhereTheyAre() throws {
    let address = try #require(URL(string: "https://example.com"))
    let one = made("a", steps: [.hideOthers(kept: []), .open(.app("x")), .open(.command("ls"))])
    let page = Page([one])
    page.model.moveStep(from: 2, to: 0, of: one.id)
    #expect(page.steps == [.open(.command("ls")), .hideOthers(kept: []), .open(.app("x"))])
    page.model.replaceStep(at: 2, with: .open(.web(address)), of: one.id)
    #expect(page.steps.last == .open(.web(address)))
    page.model.replaceStep(at: 0, with: .open(.web(try #require(URL(string: "file:///etc/hosts")))), of: one.id)
    #expect(page.steps.first == .open(.command("ls")) && page.model.screen.message == .refusedItem)
    page.model.replaceStep(at: 9, with: .hideOthers(kept: []), of: one.id)
    page.model.moveStep(from: 9, to: 0, of: one.id)
    #expect(page.steps.count == 3)
}

@Test func anAutomationSaysWhatItIsWaitingFor() {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = .gmt
    // 1 December 2026 is a Tuesday.
    let now = Date(timeIntervalSince1970: 1_796_083_200)
    var one = made("a")
    one.trigger = .time(DayTime(hour: 9, minute: 30, weekdays: [4]))
    #expect(
        one.status(screens: [], now: now, calendar: calendar)
            == .at(Date(timeIntervalSince1970: 1_796_083_200 + 86_400 + 9 * 3600 + 30 * 60)))
    one.trigger = .display("Studio")
    #expect(one.status(screens: ["Studio"], now: now, calendar: calendar) == .screen("Studio", connected: true))
    #expect(one.status(screens: [], now: now, calendar: calendar) == .screen("Studio", connected: false))
    one.trigger = .appQuits("x")
    #expect(one.status(screens: [], now: now, calendar: calendar) == .appQuits("x"))
    one.isOn = false
    #expect(one.status(screens: [], now: now, calendar: calendar) == .off)
    one.steps = []
    #expect(one.status(screens: [], now: now, calendar: calendar) == .needsStep)
}

@MainActor @Test func theLastTryCanBePutBackOnce() async {
    let one = made("Calls")
    let page = Page([one])
    guard let report = await page.model.tryIt(one.id) else {
        Issue.record("it did not run")
        return
    }
    page.model.note(report)
    #expect(page.model.screen.tried == one.id)
    await page.model.putBackTry(one.id)
    #expect(page.model.screen.tried == nil)
}

@MainActor @Test func puttingEverythingBackLeavesNothingOfATry() async {
    let one = made("Calls")
    let page = Page([one])
    if let report = await page.model.tryIt(one.id) { page.model.note(report) }
    page.model.noteUndone()
    #expect(page.model.screen.tried == nil)
}

@MainActor @Test func theListFollowsARestore() {
    let one = made("One")
    let page = Page([one])
    page.model.select(one.id)
    _ = page.library.replace([made("Two")])
    page.model.restored()
    #expect(page.names == ["Two"] && page.model.screen.editing?.name == "Two")
}
