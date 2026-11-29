import CoreGraphics
import Foundation
import Testing

@testable import ArightCore

private let chrome = "com.google.Chrome"
private let claudeApp = "claude"
private let notesApp = "com.apple.Notes"
private let start = CGRect(x: 10, y: 10, width: 400, height: 300)
private let left = CGRect(x: 4, y: 4, width: 494, height: 992)
private let right = CGRect(x: 502, y: 4, width: 494, height: 992)

private final class Box: @unchecked Sendable {
    private let lock = NSLock()
    private var kept: Task<Outcome, Never>?
    var task: Task<Outcome, Never>? {
        get { lock.withLock { kept } }
        set { lock.withLock { kept = newValue } }
    }
}

private final class OneShape: ShapeProviding, @unchecked Sendable {
    let shape = userShape([.inUse, .next], seats: [unit(0, 0, 0.5, 1), unit(0.5, 0, 0.5, 1)])
    var shapes: [UserShape] { [shape] }
}

private struct Desk {
    let suite = Suite()
    let system: FakeWindowSystem
    let launcher: FakeLauncher
    let clock = FakeClock()
    let own = OneShape()
    let engine: Engine

    init(_ windows: [RawWindow] = [raw(1, claudeApp), raw(2, chrome)], focused: UInt32? = 1) {
        let system = FakeWindowSystem(windows, focused: focused)
        let launcher = FakeLauncher(system)
        let clock = self.clock
        self.system = system
        self.launcher = launcher
        engine = Engine(
            system: system, store: suite.store(), shapes: own, launcher: launcher,
            pause: { await clock.pause($0) })
    }
}

private func two(
    _ seats: [String?] = [chrome, claudeApp], hides: Bool = false, screen: String = "Built-in"
) -> Layout {
    layout(seats: seats, hidesOthers: hides, screen: screen)
}

private func settle() async {
    for _ in 0..<50 { await Task.yield() }
}

@Test func endingReturnsWindowsStillWhereTheyWereLeft() async {
    let (desk, record) = (Desk(), UUID())
    _ = await desk.engine.apply(two(), record: record)
    #expect(desk.system.frame(2) == left)
    #expect(await desk.engine.end(record) == .restored)
    #expect(desk.system.frame(1) == start && desk.system.frame(2) == start)
    #expect(await desk.engine.end(record) == .nothingToPutBack)
    #expect(await desk.engine.putBack() == .nothingToPutBack)
}

@Test func endingAnArrangedShapeUndoesIt() async {
    let (desk, record) = (Desk(), UUID())
    _ = await desk.engine.arrange(screen: nil, shape: desk.own.shape.id, record: record)
    #expect(desk.system.frame(1) != start)
    #expect(await desk.engine.end(record) == .restored)
    #expect(desk.system.frame(1) == start && desk.system.frame(2) == start)
}

@Test func aWindowMovedByHandStaysPut() async {
    let (desk, record) = (Desk(), UUID())
    _ = await desk.engine.apply(two(), record: record)
    let moved = CGRect(x: 100, y: 100, width: 300, height: 300)
    desk.system.change(1) { $0.window.frame = moved }
    _ = await desk.engine.end(record)
    #expect(desk.system.frame(1) == moved && desk.system.frame(2) == start)
}

@Test func aWindowThePersonRearrangedStaysPut() async {
    let (desk, record) = (Desk(), UUID())
    _ = await desk.engine.apply(two(), record: record)
    _ = await desk.engine.arrange()
    let arranged = desk.system.frame(1)
    #expect(await desk.engine.end(record) == .nothingToPutBack)
    #expect(desk.system.frame(1) == arranged)
}

@Test func endingShowsOnlyWhatItHid() async {
    let (desk, record) = (
        Desk([raw(1, claudeApp), raw(2, chrome), raw(3, "mine") { $0.isHidden = true }, raw(4, notesApp)]), UUID()
    )
    _ = await desk.engine.apply(two(hides: true), record: record)
    #expect(desk.launcher.hidden == [notesApp, "mine"].sorted())
    _ = await desk.engine.end(record)
    #expect(desk.launcher.hidden == ["mine"])
}

@Test func anAppTwoRecordsHidStaysHiddenUntilBothEnd() async {
    let desk = Desk([raw(1, claudeApp), raw(4, notesApp)])
    let (first, second) = (UUID(), UUID())
    await desk.engine.hide(except: [claudeApp], record: first)
    await desk.engine.hide(except: [claudeApp], record: second)
    #expect(await desk.engine.end(first) == .nothingToPutBack)
    #expect(desk.launcher.hidden == [notesApp])
    #expect(await desk.engine.end(second) == .restored)
    #expect(desk.launcher.hidden == [])
}

@Test func putBackStillUndoesAnAutomation() async {
    let (desk, record) = (Desk([raw(1, claudeApp), raw(2, chrome), raw(4, notesApp)]), UUID())
    _ = await desk.engine.apply(two(hides: true), record: record)
    #expect(await desk.engine.putBack() == .restored)
    #expect(desk.system.frame(1) == start && desk.launcher.hidden == [])
    #expect(await desk.engine.end(record) == .nothingToPutBack)
}

@Test func aPressStopsAnAutomationThatIsWaiting() async {
    let desk = Desk([raw(2, chrome)], focused: 2)
    let engine = desk.engine
    desk.clock.at(2) { _ = await engine.arrange() }
    #expect(await engine.apply(two(), record: UUID()) == .superseded)
}

@Test func anAutomationDoesNotStopThePersonsLayout() async {
    let desk = Desk([raw(2, chrome)], focused: 2)
    let (engine, system, box) = (desk.engine, desk.system, Box())
    let other = two([chrome, nil])
    desk.clock.at(1) {
        box.task = Task { await engine.apply(other, record: UUID()) }
        await settle()
    }
    desk.clock.at(3) { system.add(raw(1, claudeApp)) }
    guard case .laidOut(let report) = await engine.apply(two()) else {
        Issue.record("the person's layout was stopped")
        return
    }
    #expect(report.missing == [])
    guard case .laidOut = await box.task?.value else {
        Issue.record("the automation did not run after")
        return
    }
}

@Test func anAutomationWaitsWhileThePersonAims() async {
    let desk = Desk()
    let engine = desk.engine
    _ = await engine.beginAim()
    let mine = two()
    let task = Task { await engine.apply(mine, record: UUID()) }
    await settle()
    #expect(desk.system.applyCalls.isEmpty)
    await engine.cancelAim()
    guard case .laidOut = await task.value else {
        Issue.record("it never ran")
        return
    }
}

@Test func aLayoutCanBeSentToAScreen() async {
    let desk = Desk()
    _ = await desk.engine.apply(two(), on: sideScreen.id, record: UUID())
    #expect(desk.system.frame(2) == left.offsetBy(dx: 1000, dy: 0))
    #expect(desk.system.frame(1) == right.offsetBy(dx: 1000, dy: 0))
}

/// When a screen goes, the system moves its windows itself before the ending is heard of.
@Test func windowsOfAScreenThatWentStillReturn() async {
    let (desk, record) = (Desk(), UUID())
    _ = await desk.engine.apply(two(), on: sideScreen.id, record: record)
    desk.system.setScreens([mainScreen])
    desk.system.change(1) { $0.window.frame = CGRect(x: 300, y: 50, width: 494, height: 900) }
    desk.system.change(2) { $0.window.frame = CGRect(x: 200, y: 80, width: 494, height: 900) }
    #expect(await desk.engine.end(record) == .restored)
    #expect(desk.system.frame(1) == start && desk.system.frame(2) == start)
}

@Test func aWindowThatCameFromTheScreenThatWentIsLeftWhereItLanded() async {
    let (desk, record) = (Desk(), UUID())
    let there = CGRect(x: 1100, y: 100, width: 400, height: 300)
    desk.system.change(1) { $0.window.frame = there }
    _ = await desk.engine.apply(two(), on: sideScreen.id, record: record)
    desk.system.setScreens([mainScreen])
    let landed = CGRect(x: 300, y: 50, width: 494, height: 900)
    desk.system.change(1) { $0.window.frame = landed }
    _ = await desk.engine.end(record)
    #expect(desk.system.frame(1) == landed)
}
