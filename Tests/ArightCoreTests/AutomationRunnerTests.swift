import CoreGraphics
import Foundation
import Testing

@testable import ArightCore

private let chrome = "com.google.Chrome"
private let claudeApp = "claude"
private let notesApp = "com.apple.Notes"
private let start = CGRect(x: 10, y: 10, width: 400, height: 300)
private let left = CGRect(x: 4, y: 4, width: 494, height: 992)

private final class Speakers: SoundSwitching, @unchecked Sendable {
    private let lock = NSLock()
    private var chosen = "built-in"
    func outputs() -> [SoundOutput] {
        [SoundOutput(uid: "built-in", name: "Speakers"), SoundOutput(uid: "studio", name: "Studio")]
    }
    func current() -> String? { lock.withLock { chosen } }
    func choose(_ uid: String) -> Bool {
        lock.withLock { chosen = uid }
        return true
    }
}

private final class Saved: LayoutProviding, ShapeProviding, @unchecked Sendable {
    let layout = ArightCoreTests.layout(seats: [chrome, claudeApp])
    var layouts: [Layout] { [layout] }
    var isComplete: Bool { true }
    var removed: Set<UUID> { [] }
    var shapes: [UserShape] { [] }
}

private final class Moments: @unchecked Sendable {
    private let lock = NSLock()
    private var kept: [Duration] = []
    var all: [Duration] { lock.withLock { kept } }
    func add(_ moment: Duration) { lock.withLock { kept.append(moment) } }
}

private final class Collected: @unchecked Sendable {
    private let lock = NSLock()
    private var kept: [[RunReport]] = []
    var all: [[RunReport]] { lock.withLock { kept } }
    func add(_ reports: [RunReport]) { lock.withLock { kept.append(reports) } }
}

/// The ending asked for in the middle of a run, so that the test can wait until it is done.
private final class Ending: @unchecked Sendable {
    private let lock = NSLock()
    private var task: Task<[RunReport], Never>?
    func keep(_ task: Task<[RunReport], Never>) { lock.withLock { self.task = task } }
    func finish() async { _ = await lock.withLock { task }?.value }
}

private struct Rig {
    let suite = Suite()
    let file = FileManager.default.temporaryDirectory.appendingPathComponent("aright-run-\(UUID().uuidString).json")
    let system: FakeWindowSystem
    let launcher: FakeLauncher
    let clock = FakeClock()
    let waits = FakeClock()
    let sound = Speakers()
    let saved = Saved()
    let library: AutomationLibrary
    let engine: Engine
    let runner: AutomationRunner

    init(_ automations: [Automation], windows: [RawWindow] = [raw(1, claudeApp), raw(2, chrome)]) {
        let system = FakeWindowSystem(windows, focused: windows.first?.window.id.raw)
        let launcher = FakeLauncher(system)
        let clock = self.clock
        self.system = system
        self.launcher = launcher
        library = AutomationLibrary(file: file)
        for automation in automations { _ = library.save(automation) }
        engine = Engine(
            system: system, store: suite.store(), shapes: saved, launcher: launcher,
            pause: { await clock.pause($0) })
        let waits = self.waits
        runner = AutomationRunner(
            engine: engine, library: library, layouts: saved, shapes: saved, system: system, launcher: launcher,
            sound: sound, pause: { await waits.pause($0) })
    }

    func start(_ automation: Automation) async -> [RunReport] {
        await runner.handle(Firing(starts: [automation.id], ends: []))
    }

    func end(_ automation: Automation) async -> [RunReport] {
        await runner.handle(Firing(starts: [], ends: [automation.id]))
    }
}

private func page(_ path: String) -> OpenItem {
    .web(URL(string: "https://example.com/\(path)") ?? URL(fileURLWithPath: "/"))
}

@Test func stepsRunInOrder() async throws {
    let link = try #require(URL(string: "veil://on"))
    let saved = Saved()
    let one = automation(steps: [.open(page("a")), .link(link), .open(page("b"))])
    let rig = Rig([one])
    let reports = await rig.start(one)
    #expect(rig.launcher.opened == [page("a"), .web(link), page("b")])
    #expect(reports == [RunReport(automation: one.id, skipped: [], stopped: false, outcome: nil)])
    #expect(saved.layouts.count == 1)
}

@Test func aLayoutStepAppliesIt() async {
    let rig = Rig([])
    let one = automation(steps: [.layout(rig.saved.layout.id)])
    _ = rig.library.save(one)
    let reports = await rig.start(one)
    #expect(rig.system.frame(2) == left)
    guard case .laidOut = reports.first?.outcome else {
        Issue.record("no layout applied")
        return
    }
}

@Test func whatIsGoneIsSkippedAndNamedAndTheRestRuns() async throws {
    let file = try #require(URL(string: "file:///etc/hosts"))
    let gone: [AutomationStep] = [
        .layout(UUID()), .shape(UUID()), .sound(uid: "unplugged", name: "Headset"), .link(file),
        .open(.file("/usr/bin/true")),
    ]
    let one = automation(steps: gone + [.open(page("a"))])
    let rig = Rig([one])
    let report = await rig.start(one).first
    #expect(report?.skipped == gone && report?.stopped == false)
    #expect(rig.launcher.opened == [page("a")] && rig.sound.current() == "built-in")
}

@Test func nothingRunsWithoutPermission() async {
    let one = automation(steps: [.open(page("a")), .sound(uid: "studio", name: "Studio")])
    let rig = Rig([one])
    rig.system.distrust()
    #expect(await rig.start(one).first?.outcome == .needsPermission)
    #expect(rig.launcher.opened.isEmpty && rig.sound.current() == "built-in")
}

@Test func aPersonsPressStopsItAndThoseBehind() async {
    let first = automation("a", steps: [.open(page("a")), .open(page("b"))])
    let second = automation("b", steps: [.open(page("c"))])
    let rig = Rig([first, second])
    let engine = rig.engine
    rig.launcher.whileOpening { item in
        if item == page("a") { _ = await engine.arrange() }
    }
    let reports = await rig.runner.handle(Firing(starts: [first.id, second.id], ends: []))
    #expect(reports.map(\.stopped) == [true, true])
    #expect(rig.launcher.opened == [page("a")])
}

@Test func openingTheWatchedAppDoesNotStartItAgain() async {
    let one = automation(trigger: .appOpens(chrome), steps: [.open(.app(chrome))])
    let rig = Rig([one])
    let runner = rig.runner
    let again = Collected()
    rig.launcher.whileOpening { _ in
        again.add(await runner.handle(Firing(starts: [one.id], ends: [])))
    }
    _ = await rig.start(one)
    #expect(rig.launcher.opened == [.app(chrome)])
    #expect(again.all == [[]])
}

@Test func aDisplayRunAppliesToThatDisplay() async {
    let rig = Rig([])
    let one = automation(trigger: .display("Side"), steps: [.layout(rig.saved.layout.id)])
    _ = rig.library.save(one)
    _ = await rig.start(one)
    #expect(rig.system.frame(2) == left.offsetBy(dx: 1000, dy: 0))
}

@Test func endingPutsBackWindowsAppsAndSound() async {
    let rig = Rig([], windows: [raw(1, claudeApp), raw(2, chrome), raw(4, notesApp)])
    let one = automation(
        trigger: .appOpens(chrome),
        steps: [
            .layout(rig.saved.layout.id), .hideOthers(kept: [claudeApp, chrome]), .sound(uid: "studio", name: "S"),
        ],
        putsBack: true)
    _ = rig.library.save(one)
    _ = await rig.start(one)
    #expect(rig.sound.current() == "studio" && rig.launcher.hidden == [notesApp])
    #expect(await rig.end(one).first?.outcome == .restored)
    #expect(rig.system.frame(2) == start && rig.launcher.hidden.isEmpty && rig.sound.current() == "built-in")
    #expect(await rig.end(one) == [])
}

@Test func withoutPuttingBackAnEndingDoesNothing() async {
    let rig = Rig([])
    let one = automation(trigger: .appOpens(chrome), steps: [.layout(rig.saved.layout.id)])
    _ = rig.library.save(one)
    _ = await rig.start(one)
    #expect(await rig.end(one) == [])
    #expect(rig.system.frame(2) == left)
}

@Test func soundChangedByThePersonIsLeftAlone() async {
    let one = automation(
        trigger: .appOpens(chrome), steps: [.sound(uid: "studio", name: "Studio")], putsBack: true)
    let rig = Rig([one])
    _ = await rig.start(one)
    _ = rig.sound.choose("headphones")
    _ = await rig.end(one)
    #expect(rig.sound.current() == "headphones")
}

@Test func anEndingWhileStillRunningStopsItAndPutsBack() async {
    let one = automation(
        trigger: .appOpens(chrome),
        steps: [.sound(uid: "studio", name: "Studio"), .open(page("a")), .open(page("b"))], putsBack: true)
    let rig = Rig([one])
    let runner = rig.runner
    let ending = Ending()
    rig.launcher.whileOpening { item in
        guard item == page("a") else { return }
        ending.keep(Task { await runner.handle(Firing(starts: [], ends: [one.id])) })
        // The run goes on only once the ending has been heard. The bound is far beyond need: should the ending never
        // be heard, the test fails below and does not hang.
        for _ in 0..<1_000_000 {
            if await runner.isStopping(one.id) { break }
            await Task.yield()
        }
    }
    let report = await rig.start(one).first
    await ending.finish()
    #expect(report?.stopped == true && rig.launcher.opened == [page("a")])
    #expect(rig.sound.current() == "built-in")
}

@Test func tryingItRunsEvenWhenSwitchedOff() async {
    let one = automation(on: false, steps: [.open(page("a"))])
    let rig = Rig([one])
    #expect(await rig.runner.tryNow(one.id)?.stopped == false)
    #expect(rig.launcher.opened == [page("a")])
    #expect(await rig.runner.tryNow(UUID()) == nil)
}

@Test func hidingSparesWhatTheRunPlacedAndWhatStartedIt() async {
    let rig = Rig(
        [], windows: [raw(1, claudeApp), raw(2, chrome), raw(4, notesApp), raw(5, "starter")])
    let one = automation(trigger: .appOpens("starter"), steps: [.layout(rig.saved.layout.id), .hideOthers(kept: [])])
    _ = rig.library.save(one)
    _ = await rig.start(one)
    #expect(rig.launcher.hidden == [notesApp])
}

@Test func tryingLeavesNothingToHappenLater() async {
    let rig = Rig([])
    let one = automation(
        trigger: .appOpens(chrome), steps: [.layout(rig.saved.layout.id), .sound(uid: "studio", name: "S")],
        putsBack: true)
    _ = rig.library.save(one)
    _ = await rig.runner.tryNow(one.id)
    #expect(await rig.end(one) == [])
    #expect(rig.system.frame(2) == left && rig.sound.current() == "studio")
    #expect(await rig.engine.putBack() == .restored)
}

@Test func anEndingWithNothingToUndoSaysNothing() async {
    let one = automation(trigger: .appOpens(chrome), steps: [.open(page("a"))], putsBack: true)
    let rig = Rig([one])
    _ = await rig.start(one)
    #expect(await rig.end(one) == [])
}

@Test func anEndingIsReportedAsOne() async {
    let one = automation(trigger: .appOpens(chrome), steps: [.sound(uid: "studio", name: "S")], putsBack: true)
    let rig = Rig([one])
    _ = await rig.start(one)
    let report = await rig.end(one).first
    #expect(report?.ending == true && report?.outcome == .restored)
}

@Test func anEndingWithoutPermissionChangesNothingAndStaysToBeEnded() async {
    let one = automation(
        trigger: .appOpens(chrome), steps: [.sound(uid: "studio", name: "S")], putsBack: true)
    let rig = Rig([one])
    _ = await rig.start(one)
    rig.system.distrust()
    #expect(await rig.end(one).first?.outcome == .needsPermission)
    #expect(rig.sound.current() == "studio")
    rig.system.trust()
    #expect(await rig.end(one).first?.outcome == .restored)
    #expect(rig.sound.current() == "built-in")
}

@Test func aDeletedAutomationCanStillBeEnded() async {
    let rig = Rig([])
    let one = automation(trigger: .appOpens(chrome), steps: [.layout(rig.saved.layout.id)], putsBack: true)
    _ = rig.library.save(one)
    _ = await rig.start(one)
    _ = rig.library.delete(one.id)
    #expect(await rig.runner.forget(one.id)?.outcome == .restored)
    #expect(rig.system.frame(2) == start)
    #expect(await rig.runner.forget(one.id) == nil)
}

@Test func aWaitHoldsBackTheStepsAfterIt() async {
    let one = automation(steps: [.wait(seconds: 5), .open(page("a"))])
    let rig = Rig([one])
    let waits = rig.waits
    let waited = Moments()
    rig.launcher.whileOpening { _ in waited.add(waits.elapsed) }
    let report = await rig.start(one).first
    #expect(report?.skipped == [] && waited.all == [.seconds(5)])
}

@Test func anEndingDuringAWaitStopsTheRest() async {
    let one = automation(trigger: .appOpens(chrome), steps: [.wait(seconds: 30), .open(page("a"))], putsBack: true)
    let rig = Rig([one])
    let runner = rig.runner
    let ending = Collected()
    rig.waits.at(2) {
        Task { ending.add(await runner.handle(Firing(starts: [], ends: [one.id]))) }
        for _ in 0..<200 { await Task.yield() }
    }
    let report = await rig.start(one).first
    #expect(report?.stopped == true && rig.launcher.opened == [])
    #expect(rig.waits.elapsed < .seconds(2))
}

@Test func aRequestDuringAWaitStopsTheRest() async {
    let one = automation(steps: [.wait(seconds: 30), .open(page("a"))])
    let rig = Rig([one])
    let engine = rig.engine
    rig.waits.at(2) { _ = await engine.arrange() }
    let report = await rig.start(one).first
    #expect(report?.stopped == true && rig.launcher.opened == [])
}

@Test func whatATryDidCanBePutBack() async {
    let rig = Rig([])
    let one = automation(
        on: false, steps: [.layout(rig.saved.layout.id), .sound(uid: "studio", name: "Studio")])
    _ = rig.library.save(one)
    let report = await rig.runner.tryNow(one.id)
    #expect(report?.undoable == true && rig.system.frame(2) == left)
    let back = await rig.runner.putBackTry(one.id)
    #expect(back?.outcome == .restored && back?.ending == true)
    #expect(rig.system.frame(2) == start && rig.sound.current() == "built-in")
    #expect(await rig.runner.putBackTry(one.id) == nil)
}

@Test func aTryThatMovedNothingHasNothingToPutBack() async {
    let one = automation(steps: [.open(page("a"))])
    let rig = Rig([one])
    #expect(await rig.runner.tryNow(one.id)?.undoable == false)
    #expect(await rig.runner.putBackTry(one.id) == nil)
}

@Test func aRunOfItsOwnOffersNoPuttingBackOfATry() async {
    let rig = Rig([])
    let one = automation(trigger: .wake, steps: [.layout(rig.saved.layout.id)])
    _ = rig.library.save(one)
    #expect(await rig.start(one).first?.undoable == false)
    #expect(await rig.runner.putBackTry(one.id) == nil)
}
