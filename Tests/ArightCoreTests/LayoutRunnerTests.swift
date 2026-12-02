import CoreGraphics
import Foundation
import Testing

@testable import ArightCore

private let chrome = "com.google.Chrome"
private let claudeApp = "claude"
private let notesApp = "com.apple.Notes"
private let finderApp = "com.apple.finder"

private let start = CGRect(x: 10, y: 10, width: 400, height: 300)
private let left = CGRect(x: 4, y: 4, width: 494, height: 992)
private let right = CGRect(x: 502, y: 4, width: 494, height: 992)

struct Shown: Equatable {
    let app: String
    let item: OpenItem
}

/// Opens nothing, but remembers what it was asked and hides windows of the desktop in memory.
final class FakeLauncher: Launching, @unchecked Sendable {
    private let lock = NSLock()
    private let system: FakeWindowSystem
    private var asked: [OpenItem] = []
    private var refused: [OpenItem] = []

    init(_ system: FakeWindowSystem) { self.system = system }

    var opened: [OpenItem] { lock.withLock { asked } }
    var hidden: [String] { system.all.filter(\.isHidden).map(\.window.bundleID).sorted() }
    func isRunning(_ app: String) async -> Bool { system.all.contains { $0.window.bundleID == app } }

    func opener(of item: OpenItem) async -> String? {
        switch item {
        case .app(let app): app
        case .command: "com.apple.Terminal"
        case .web: "browser"
        case .folder, .file: "com.apple.finder"
        }
    }

    private var inApps: [Shown] = []
    var shown: [Shown] { lock.withLock { inApps } }

    func open(_ item: OpenItem, with app: String) async -> Bool {
        lock.withLock {
            inApps.append(Shown(app: app, item: item))
            return !refused.contains(item)
        }
    }

    func refuse(_ item: OpenItem) { lock.withLock { refused.append(item) } }
    private var slow: (waits: Int, clock: FakeClock)?
    /// The next windows shown again appear only after this many more waits.
    func showAgain(after waits: Int, on clock: FakeClock) { lock.withLock { slow = (waits, clock) } }

    private var during: (@Sendable (OpenItem) async -> Void)?
    /// Something that happens while an item is being opened.
    func whileOpening(_ work: @escaping @Sendable (OpenItem) async -> Void) { lock.withLock { during = work } }

    func open(_ item: OpenItem) async -> Bool {
        await lock.withLock({ during })?(item)
        return lock.withLock {
            asked.append(item)
            return !refused.contains(item)
        }
    }

    func hide(except kept: Set<String>) async -> [String] {
        let others = system.all.filter { !kept.contains($0.window.bundleID) && !$0.isHidden && !$0.isOwn }
        for window in others { system.change(window.window.id.raw) { $0.isHidden = true } }
        return Array(Set(others.map(\.window.bundleID))).sorted()
    }

    func unhide(_ apps: [String]) async {
        let system = self.system
        let show: @Sendable () async -> Void = {
            for window in system.all where apps.contains(window.window.bundleID) {
                system.change(window.window.id.raw) { $0.isHidden = false }
            }
        }
        if let slow = lock.withLock({ slow }) {
            slow.clock.after(slow.waits, show)
        } else {
            await show()
        }
    }
}

/// Time that passes only when the engine waits. Something can be made to happen at a given wait.
final class FakeClock: @unchecked Sendable {
    private let lock = NSLock()
    private var waited = Duration.zero
    private var count = 0
    private var due: [Int: @Sendable () async -> Void] = [:]

    var elapsed: Duration { lock.withLock { waited } }
    func at(_ wait: Int, _ work: @escaping @Sendable () async -> Void) { lock.withLock { due[wait] = work } }

    func after(_ waits: Int, _ work: @escaping @Sendable () async -> Void) {
        lock.withLock { due[count + waits] = work }
    }

    func pause(_ time: Duration) async {
        let work = lock.withLock {
            waited += time
            count += 1
            return due.removeValue(forKey: count)
        }
        await work?()
    }
}

private struct Desk {
    let suite = Suite()
    let system: FakeWindowSystem
    let launcher: FakeLauncher
    let clock = FakeClock()
    let engine: Engine

    init(_ windows: [RawWindow] = [raw(1, claudeApp), raw(2, chrome)], focused: UInt32? = 1) {
        let system = FakeWindowSystem(windows, focused: focused)
        let launcher = FakeLauncher(system)
        let clock = self.clock
        self.system = system
        self.launcher = launcher
        engine = Engine(
            system: system, store: suite.store(), launcher: launcher, pause: { await clock.pause($0) })
    }
}

private func report(_ outcome: Outcome) -> LayoutReport? {
    if case .laidOut(let report) = outcome { report } else { nil }
}

private func two(
    _ seats: [String?] = [chrome, claudeApp], items: [OpenItem] = [], hides: Bool = false, kept: [String] = [],
    screen: String = "Built-in", approved: Set<String> = []
) -> Layout {
    layout(seats: seats, items: items, hidesOthers: hides, kept: kept, screen: screen, approved: approved)
}

@Test func aLayoutPlacesItsAppsWithoutWaitingWhenAllAreThere() async {
    let desk = Desk()
    let result = report(await desk.engine.apply(two()))
    #expect(desk.system.frame(2) == left && desk.system.frame(1) == right)
    #expect(desk.launcher.opened.isEmpty && desk.clock.elapsed == .zero)
    #expect(result?.missing == [] && result?.tooLarge == [])
    #expect(result?.map?.entries.first?.name == "Shipping")
    #expect(result?.map?.windows == [id(2), id(1)])
    #expect(desk.system.focus == id(2))
    #expect(Array(desk.system.order.prefix(2)) == [id(2), id(1)])
}

@Test func onlyWhatIsMissingIsOpenedAndWaitedFor() async {
    let desk = Desk([raw(2, chrome)], focused: 2)
    let folder = OpenItem.folder("/tmp")
    let system = desk.system
    desk.clock.at(3) { system.add(raw(1, claudeApp)) }
    let result = report(await desk.engine.apply(two(items: [folder, .app(chrome)])))
    #expect(desk.launcher.opened == [.app(claudeApp), folder])
    #expect(desk.system.frame(1) == right && result?.missing == [])
    #expect(desk.clock.elapsed < .seconds(2))
}

@Test func whatWasOpenedGetsAMomentToShow() async {
    let desk = Desk()
    _ = await desk.engine.apply(two(items: [.folder("/tmp")]))
    #expect(desk.clock.elapsed >= .seconds(1) && desk.clock.elapsed < .seconds(2))
}

@Test func afterTenSecondsTheRestIsPlaced() async {
    let desk = Desk([raw(2, chrome)], focused: 2)
    let result = report(await desk.engine.apply(two()))
    #expect(desk.clock.elapsed == .seconds(10))
    #expect(desk.system.frame(2) == left)
    #expect(result?.missing == [.app(claudeApp)])
}

@Test func anAppThatWillNotOpenIsNamedAndNotWaitedFor() async {
    let desk = Desk([raw(2, chrome)], focused: 2)
    desk.launcher.refuse(.app(claudeApp))
    let result = report(await desk.engine.apply(two()))
    #expect(result?.missing == [.app(claudeApp)] && desk.clock.elapsed == .zero)
}

@Test func aFullScreenWindowIsLeftAlone() async {
    let desk = Desk([raw(1, claudeApp) { $0.isFullScreen = true }, raw(2, chrome)], focused: 2)
    let result = report(await desk.engine.apply(two()))
    #expect(result?.elsewhere == [claudeApp] && result?.missing == [])
    #expect(desk.clock.elapsed == .seconds(3))
    #expect(desk.system.applyCalls.allSatisfy { $0[id(1)] == nil })
}

@Test func onlyAgreedCommandsRun() async {
    let desk = Desk()
    let result = report(
        await desk.engine.apply(two(items: [.command("make"), .command("make run")], approved: ["make run"])))
    #expect(desk.launcher.opened == [.command("make run")])
    #expect(result?.waiting == [.command("make")] && result?.missing == [])
}

@Test func anItemThatWouldRunSomethingIsNeverOpened() async throws {
    let desk = Desk()
    let web = OpenItem.web(try #require(URL(string: "file:///usr/bin/true")))
    let result = report(await desk.engine.apply(two(items: [web, .file("/usr/bin/true")])))
    #expect(desk.launcher.opened.isEmpty)
    #expect(result?.missing == [web] && result?.waiting == [.file("/usr/bin/true")])
}

@Test func anAppsMostRecentWindowsFillItsSeats() async {
    let desk = Desk([raw(3, chrome), raw(1, chrome), raw(2, chrome)], focused: 3)
    _ = await desk.engine.apply(two([chrome, chrome]))
    #expect(desk.system.frame(3) == left && desk.system.frame(1) == right)
    #expect(desk.system.frame(2) == start)
    #expect(desk.launcher.opened.isEmpty && desk.clock.elapsed == .zero)
}

@Test func anEmptySeatStaysEmpty() async {
    let desk = Desk()
    _ = await desk.engine.apply(two([nil, chrome]))
    #expect(desk.system.frame(2) == right && desk.system.frame(1) == start)
}

@Test func aLayoutGoesToItsOwnScreenWhileConnected() async {
    let desk = Desk()
    _ = await desk.engine.apply(two(screen: "Side"))
    #expect(desk.system.frame(2) == left.offsetBy(dx: 1000, dy: 0))
}

@Test func withoutItsScreenALayoutGoesWhereThePersonIs() async {
    let desk = Desk([raw(1, claudeApp, screen: sideScreen), raw(2, chrome)], focused: 1)
    _ = await desk.engine.apply(two(screen: "Gone"))
    #expect(desk.system.frame(2) == left.offsetBy(dx: 1000, dy: 0))
}

@Test func everythingElseIsHiddenButWhatIsKept() async {
    let desk = Desk([raw(1, claudeApp), raw(2, chrome), raw(3, finderApp), raw(4, notesApp)])
    _ = await desk.engine.apply(two(hides: true, kept: [finderApp]))
    #expect(desk.launcher.hidden == [notesApp])
}

@Test func nothingIsHiddenWhenNothingCouldBePlaced() async {
    let desk = Desk([raw(4, notesApp)], focused: 4)
    let result = report(await desk.engine.apply(two(hides: true)))
    #expect(desk.launcher.hidden.isEmpty && result?.map == nil)
}

@Test func putBackReturnsWindowsAndShowsWhatWasHidden() async {
    let desk = Desk([raw(1, claudeApp), raw(2, chrome), raw(4, notesApp)])
    _ = await desk.engine.apply(two(hides: true))
    #expect(await desk.engine.putBack() == .restored)
    #expect(desk.system.frame(1) == start && desk.system.frame(2) == start)
    #expect(desk.launcher.hidden.isEmpty && desk.system.all.count == 3)
    #expect(await desk.engine.putBack() == .nothingToPutBack)
}

@Test(arguments: [0, 1, 2])
func aNewerPressStopsALayoutThatIsStillWaiting(_ kind: Int) async {
    let desk = Desk([raw(2, chrome), raw(3, notesApp)], focused: 2)
    let engine = desk.engine
    let other = two([chrome, notesApp])
    desk.clock.at(2) {
        switch kind {
        case 0: _ = await engine.arrange()
        case 1: _ = await engine.putBack()
        default: _ = await engine.apply(other)
        }
    }
    #expect(await engine.apply(two(hides: true)) == .superseded)
    #expect(desk.clock.elapsed < .seconds(1))
    #expect(desk.launcher.hidden.isEmpty)
    #expect(desk.system.applyCalls.count == (kind == 1 ? 0 : 1))
}

@Test func aRefusingWindowDoesNotCauseOverlap() async throws {
    let desk = Desk()
    desk.system.setMinimum(CGSize(width: 700, height: 100), 1)
    _ = await desk.engine.apply(two())
    let first = try #require(desk.system.frame(1))
    let second = try #require(desk.system.frame(2))
    #expect(first.width >= 700 && !first.intersects(second))
}

@Test func aWindowTooLargeForTheLayoutIsLeftWhereItWas() async {
    let desk = Desk()
    desk.system.setMinimum(CGSize(width: 800, height: 100), 1)
    desk.system.setMinimum(CGSize(width: 600, height: 100), 2)
    let result = report(await desk.engine.apply(two()))
    #expect(result?.tooLarge == [claudeApp])
    #expect(desk.system.frame(1)?.origin == start.origin)
    #expect(result?.map?.windows == [id(2)])
}

@Test func aLayoutNeedsPermissionBeforeItOpensAnything() async {
    let desk = Desk([], focused: nil)
    desk.system.distrust()
    #expect(await desk.engine.apply(two()) == .needsPermission)
    #expect(desk.launcher.opened.isEmpty)
}

/// Apps take a moment to show their windows again, and until then the desktop does not list them.
@Test func putBackWaitsForHiddenWindowsToShowAgain() async {
    let desk = Desk([raw(1, claudeApp), raw(2, chrome), raw(4, notesApp)])
    _ = await desk.engine.apply(two())
    _ = await desk.engine.apply(two([notesApp, nil], hides: true))
    #expect(desk.launcher.hidden == [claudeApp, chrome])
    desk.launcher.showAgain(after: 2, on: desk.clock)
    #expect(await desk.engine.putBack() == .restored)
    #expect(desk.system.frame(1) == start && desk.system.frame(2) == start && desk.system.frame(4) == start)
}

@Test func hidingSparesWhatTheLayoutOpened() async throws {
    let desk = Desk([
        raw(1, claudeApp), raw(2, chrome), raw(3, finderApp), raw(4, notesApp), raw(5, "browser"),
        raw(6, "com.apple.Terminal"), raw(7, "extra"),
    ])
    let web = OpenItem.web(try #require(URL(string: "https://example.com")))
    let items: [OpenItem] = [.app("extra"), web, .folder("/tmp"), .command("make")]
    _ = await desk.engine.apply(two(items: items, hides: true, approved: ["make"]))
    #expect(desk.launcher.hidden == [notesApp])
}

@Test func whatIsNotAllowedDoesNotSpareItsOpener() async {
    let desk = Desk([raw(1, claudeApp), raw(2, chrome), raw(6, "com.apple.Terminal")])
    _ = await desk.engine.apply(two(items: [.command("make")], hides: true))
    #expect(desk.launcher.hidden == ["com.apple.Terminal"])
}

@Test func aFileNotYetAllowedIsNotOpened() async {
    let desk = Desk()
    let result = report(await desk.engine.apply(two(items: [.file("/etc/hosts")])))
    #expect(desk.launcher.opened.isEmpty && result?.waiting == [.file("/etc/hosts")] && result?.missing == [])
}

@Test func pressingALayoutAgainWhileItWaitsDoesNotOpenItsThingsTwice() async {
    let desk = Desk([raw(2, chrome)], focused: 2)
    let engine = desk.engine
    let folder = OpenItem.folder("/tmp")
    let mine = two(items: [folder, .command("make")], approved: ["make"])
    desk.clock.at(1) { _ = await engine.apply(mine) }
    #expect(await engine.apply(mine) == .superseded)
    #expect(desk.launcher.opened.filter { $0 == folder }.count == 1)
    #expect(desk.launcher.opened.filter { $0 == .command("make") }.count == 1)
    // Once it is over, opening it again opens everything again.
    _ = await engine.apply(mine)
    #expect(desk.launcher.opened.filter { $0 == folder }.count == 2)
}
