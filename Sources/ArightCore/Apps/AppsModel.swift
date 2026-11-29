import Observation

/// The state behind the Apps page. Every choice is kept at once.
@MainActor
@Observable
public final class AppsModel {
    public private(set) var rows: [AppRow] = []

    private let system: any WindowSystem
    private let store: any ChoiceStore
    private let name: (String) -> String?
    private let changed: @Sendable () async -> Void
    private var open: [ManagedWindow] = []

    public init(
        system: any WindowSystem, store: any ChoiceStore, name: @escaping (String) -> String?,
        changed: @escaping @Sendable () async -> Void = {}
    ) {
        self.system = system
        self.store = store
        self.name = name
        self.changed = changed
    }

    public func refresh() async {
        if system.isTrusted {
            open = await system.snapshot().windows.filter { !$0.isOwn && $0.isStandard }.map(\.window)
        }
        list()
    }

    public func setPreference(_ preference: AppPreference, for bundleID: String) async {
        store.setPreference(preference, for: bundleID)
        await apply()
    }

    public func setKind(_ kind: AppKind??, for bundleID: String) async {
        store.setKind(kind, for: bundleID)
        await apply()
    }

    /// Back to what Aright would guess.
    public func reset(_ bundleID: String) async {
        store.setPreference(nil, for: bundleID)
        store.setKind(nil, for: bundleID)
        await apply()
    }

    private func apply() async {
        // The choice shows at once; the windows are looked at after.
        list()
        await refresh()
        await changed()
    }

    private func list() {
        rows = AppList.rows(open: open, store: store, name: name)
    }
}
