import CoreGraphics
import Foundation
import Testing

@testable import ArightCore

private let chrome = "com.google.Chrome"

private var utc: Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "UTC") ?? .gmt
    return calendar
}

/// Thursday 3 December 2026.
private func thursday(_ hour: Int, _ minute: Int = 0) -> Date {
    utc.date(from: DateComponents(year: 2026, month: 12, day: 3, hour: hour, minute: minute)) ?? .distantPast
}

private func holds(_ condition: AutomationCondition, at date: Date = thursday(10)) -> Bool {
    condition.holds(now: date, calendar: utc, screens: ["Built-in", "Studio"], running: [chrome])
}

@Test func aDayConditionFollowsTheCalendar() {
    #expect(holds(.days([5])))
    #expect(!holds(.days([1, 7])))
}

@Test func hoursIncludeTheirStartAndNotTheirEnd() {
    let office = AutomationCondition.hours(from: 9 * 60, to: 18 * 60)
    #expect(holds(office, at: thursday(9)))
    #expect(holds(office, at: thursday(17, 59)))
    #expect(!holds(office, at: thursday(18)))
    #expect(!holds(office, at: thursday(8, 59)))
}

@Test func hoursMayRunPastMidnight() {
    let night = AutomationCondition.hours(from: 22 * 60, to: 6 * 60)
    #expect(holds(night, at: thursday(23)))
    #expect(holds(night, at: thursday(5)))
    #expect(!holds(night, at: thursday(12)))
}

@Test func screensAndAppsAreLookedAt() {
    #expect(holds(.screen("Studio", connected: true)))
    #expect(!holds(.screen("Studio", connected: false)))
    #expect(holds(.screen("Projector", connected: false)))
    #expect(holds(.app(chrome, open: true)))
    #expect(!holds(.app(chrome, open: false)))
}

@Test func conditionsThatCouldNeverBeReadAreNotKept() {
    var one = automation(steps: [.hideOthers(kept: [])])
    for broken: AutomationCondition in [
        .days([]), .days([8]), .hours(from: 60, to: 60), .hours(from: -1, to: 5), .hours(from: 0, to: 1440),
    ] {
        one.conditions = [broken]
        #expect(!one.isValid)
    }
}

@Test func anAutomationSavedBeforeConditionsStillReads() throws {
    let one = automation(steps: [.wait(seconds: 1)])
    let written = try JSONEncoder().encode(one)
    var object = try #require(try JSONSerialization.jsonObject(with: written) as? [String: Any])
    object["conditions"] = nil
    let old = try JSONSerialization.data(withJSONObject: object)
    #expect(try JSONDecoder().decode(Automation.self, from: old) == one)
}

@Test func theStatusNamesWhatHoldsItBack() {
    var one = automation(trigger: .wake, steps: [.hideOthers(kept: [])])
    one.conditions = [.days([5]), .screen("Projector", connected: true)]
    #expect(
        one.status(screens: [], running: [], now: thursday(10), calendar: utc)
            == .held(.screen("Projector", connected: true)))
    #expect(one.status(screens: ["Projector"], running: [], now: thursday(10), calendar: utc) == .wake)
}

@Test func aTimesNextRunKeepsToItsConditions() {
    var one = automation(
        trigger: .time(DayTime(hour: 9, minute: 0, weekdays: Set(1...7))), steps: [.hideOthers(kept: [])])
    one.conditions = [.days([7])]
    let saturday = thursday(9).addingTimeInterval(2 * 86400)
    #expect(one.status(screens: [], running: [], now: thursday(10), calendar: utc) == .at(saturday))
    one.conditions = [.hours(from: 12 * 60, to: 13 * 60)]
    #expect(
        one.status(screens: [], running: [], now: thursday(10), calendar: utc)
            == .held(.hours(from: 12 * 60, to: 13 * 60)))
}

private struct Rig {
    let suite = Suite()
    let file = FileManager.default.temporaryDirectory.appendingPathComponent("aright-cond-\(UUID().uuidString).json")
    let system = FakeWindowSystem([raw(1, "claude"), raw(2, chrome)], focused: 1)
    let launcher: FakeLauncher
    let library: AutomationLibrary
    let runner: AutomationRunner

    init(_ one: Automation, at date: Date = thursday(10)) {
        let launcher = FakeLauncher(system)
        self.launcher = launcher
        library = AutomationLibrary(file: file)
        _ = library.save(one)
        let engine = Engine(
            system: system, store: suite.store(), shapes: NoShapes(), launcher: launcher, pause: { _ in })
        runner = AutomationRunner(
            engine: engine, library: library, layouts: NoLayouts(), shapes: NoShapes(), system: system,
            launcher: launcher, sound: NoSound(), pause: { _ in }, now: { date }, calendar: utc)
    }
}

private func conditioned(_ conditions: [AutomationCondition]) -> Automation {
    var one = automation(steps: [.open(.app("notes"))])
    one.conditions = conditions
    return one
}

@Test func aStartWithAnUnmetConditionDoesNothingAndSaysWhich() async {
    let one = conditioned([.app(chrome, open: true), .app("missing", open: true)])
    let rig = Rig(one)
    let report = await rig.runner.handle(Firing(starts: [one.id], ends: [])).first
    #expect(report?.heldBack == .app("missing", open: true))
    #expect(rig.launcher.opened.isEmpty)
}

@Test func aStartWithEveryConditionMetRuns() async {
    let one = conditioned([.app(chrome, open: true), .hours(from: 0, to: 700)])
    let rig = Rig(one)
    let report = await rig.runner.handle(Firing(starts: [one.id], ends: [])).first
    #expect(report?.heldBack == nil)
    #expect(rig.launcher.opened == [.app("notes")])
}

@Test func tryingRunsWhateverTheConditions() async {
    let one = conditioned([.app("missing", open: true)])
    let rig = Rig(one)
    _ = await rig.runner.tryNow(one.id)
    #expect(rig.launcher.opened == [.app("notes")])
}

@Test func beingHeldBackAgainAndAgainDoesNotPushOutRealRuns() {
    let history = RunHistory(file: nil)
    let id = UUID()
    history.add(RunRecord(date: thursday(8), result: .ran), for: id)
    history.add(RunRecord(date: thursday(9), result: .heldBack), for: id)
    history.add(RunRecord(date: thursday(10), result: .heldBack), for: id)
    #expect(history.records(for: id).map(\.date) == [thursday(10), thursday(8)])
}

@Test func aLinkStartsOnlyTheAutomationItNames() {
    let one = automation("a", trigger: .link, steps: [.hideOthers(kept: [])])
    let other = automation("b", trigger: .link, steps: [.hideOthers(kept: [])])
    var off = automation("c", trigger: .link, steps: [.hideOthers(kept: [])])
    off.isOn = false
    let keyed = automation("d", trigger: .shortcut, steps: [.hideOthers(kept: [])])
    var triggers = Triggers(displays: [])
    let all = [one, other, off, keyed]
    #expect(triggers.firing(for: .link(one.id), in: all, now: thursday(10)).starts == [one.id])
    #expect(triggers.firing(for: .link(off.id), in: all, now: thursday(10)).starts.isEmpty)
    #expect(triggers.firing(for: .link(keyed.id), in: all, now: thursday(10)).starts.isEmpty)
}

@Test func aLinkCannotBeRepeatedAtOnce() {
    let one = automation(trigger: .link, steps: [.hideOthers(kept: [])])
    var triggers = Triggers(displays: [])
    _ = triggers.firing(for: .link(one.id), in: [one], now: thursday(10))
    let soon = thursday(10).addingTimeInterval(3)
    #expect(triggers.firing(for: .link(one.id), in: [one], now: soon).starts.isEmpty)
}

@Test func aRunLinkMapsToItsRoute() throws {
    let id = UUID()
    let address = try #require(URL(string: Route.link(running: id)))
    #expect(Route(url: address) == .run(id))
    for wrong in ["aright://run", "aright://run/desk", "aright://run/\(id.uuidString)/more"] {
        #expect(try Route(url: #require(URL(string: wrong))) == nil)
    }
}

@Test func aRestoreDoesNotSwitchOnOneWithFewerConditions() throws {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent("aright-cond-\(UUID().uuidString)")
    defer { try? FileManager.default.removeItem(at: folder) }
    let suite = Suite()
    let automations = AutomationLibrary(file: folder.appendingPathComponent("automations.json"))
    let backups = Backups(
        store: suite.store(), shapes: ShapeLibrary(file: folder.appendingPathComponent("shapes.json")),
        layouts: LayoutLibrary(file: folder.appendingPathComponent("layouts.json")), automations: automations,
        safety: folder.appendingPathComponent("before.json"))
    var one = automation(steps: [.hideOthers(kept: [])])
    _ = automations.save(one)
    #expect(backups.export(to: folder.appendingPathComponent("backup.json")))
    one.conditions = [.days([5])]
    _ = automations.save(one)
    let backup = try backups.read(folder.appendingPathComponent("backup.json")).get()
    #expect(backups.restore(backup))
    #expect(!automations.automations[0].isOn)
}
