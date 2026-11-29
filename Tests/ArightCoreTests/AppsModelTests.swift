import Foundation
import Testing

@testable import ArightCore

private let chrome = "com.google.Chrome"

private final class Counter: @unchecked Sendable {
    private let lock = NSLock()
    private var count = 0
    func add() { lock.withLock { count += 1 } }
    var value: Int { lock.withLock { count } }
}

@MainActor
private struct Desk {
    let suite = Suite()
    let store: DefaultsStore
    let system: FakeWindowSystem
    let changes = Counter()
    let model: AppsModel

    init(_ windows: [RawWindow]) {
        store = suite.store()
        system = FakeWindowSystem(windows, focused: 1)
        let changes = self.changes
        model = AppsModel(system: system, store: store, name: { _ in nil }, changed: { changes.add() })
    }
}

@MainActor @Test func openAppsOnEveryScreenAreListedButNotAright() async {
    let desk = Desk([
        raw(1, "claude"), raw(2, chrome, screen: sideScreen), raw(3, "aright") { $0.isOwn = true },
        raw(4, "palette") { $0.isStandard = false },
    ])
    await desk.model.refresh()
    // By name, which for these windows is their identifier.
    #expect(desk.model.rows.map(\.bundleID) == ["claude", chrome])
}

@MainActor @Test func aChoiceShowsAtOnceAndIsTold() async {
    let desk = Desk([raw(1, chrome)])
    await desk.model.refresh()
    await desk.model.setPreference(.ignore, for: chrome)
    #expect(desk.model.rows.first?.preference == .ignore)
    await desk.model.setKind(.some(nil), for: chrome)
    #expect(desk.model.rows.first?.kind == nil && desk.model.rows.first?.isChanged == true)
    #expect(desk.changes.value == 2)
}

@MainActor @Test func backToTheUsualForgetsBoth() async {
    let desk = Desk([raw(1, chrome)])
    await desk.model.setPreference(.small, for: chrome)
    await desk.model.setKind(.some(.editor), for: chrome)
    await desk.model.reset(chrome)
    #expect(desk.store.savedPreferences.isEmpty && desk.store.savedKinds.isEmpty)
    #expect(desk.model.rows.first?.preference == .tall && desk.model.rows.first?.isChanged == false)
}
