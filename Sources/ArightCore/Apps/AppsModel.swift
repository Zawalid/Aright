import Foundation
import Observation

/// The state behind the Apps page. Every choice is kept at once.
@MainActor
@Observable
public final class AppsModel {
    public private(set) var rows: [AppRow] = []
    /// The app picked in the list.
    public private(set) var selected: String?

    /// The one on show: the picked one, or the first.
    public var editing: AppRow? { rows.first { $0.id == selected } ?? rows.first }
    /// Those picked together, to be set at once. Empty unless there are two or more.
    public var several: [AppRow] { picked.count > 1 ? rows.filter { picked.contains($0.id) } : [] }
    private var picked: Set<String> = []
    /// What is typed to find an app.
    public private(set) var query = ""
    /// The rows that match what is typed.
    public var listed: [AppRow] {
        let wanted = query.trimmingCharacters(in: .whitespaces)
        return wanted.isEmpty ? rows : rows.filter { $0.name.localizedStandardContains(wanted) }
    }
    /// The screens that are there, by name.
    public private(set) var screens: [String] = []
    /// The person's shapes, to picture an app in.
    public private(set) var shapesMade: [UserShape] = []

    private let system: any WindowSystem
    private let store: any ChoiceStore
    private let name: (String) -> String?
    private let changed: @Sendable () async -> Void
    private var open: [ManagedWindow] = []
    private let layouts: any LayoutProviding
    private let shapes: any ShapeProviding
    private let automations: any AutomationProviding
    /// Listed because the person picked them, whether or not anything is chosen for them.
    private var added: Set<String> = []

    public init(
        system: any WindowSystem, store: any ChoiceStore, name: @escaping (String) -> String?,
        layouts: any LayoutProviding = NoLayouts(), shapes: any ShapeProviding = NoShapes(),
        automations: any AutomationProviding = NoAutomations(), changed: @escaping @Sendable () async -> Void = {}
    ) {
        self.layouts = layouts
        self.shapes = shapes
        self.automations = automations
        self.system = system
        self.store = store
        self.name = name
        self.changed = changed
    }

    public func refresh() async {
        let snapshot = await system.snapshot()
        var seen: Set<String> = []
        screens = snapshot.screens.map(\.name).filter { seen.insert($0).inserted }
        if system.isTrusted {
            open = snapshot.windows.filter { !$0.isOwn && $0.isStandard }.map(\.window)
        }
        list()
        // Held on to, so that apps opening and closing do not change what is on show.
        selected = editing?.id
    }

    public func select(_ bundleID: String) {
        picked = []
        selected = bundleID
    }

    /// Adds one to those picked together, or takes it out.
    public func toggle(_ bundleID: String) {
        if picked.count < 2 { picked = Set([editing?.id].compactMap { $0 }) }
        if picked.remove(bundleID) == nil { picked.insert(bundleID) }
        if picked.count < 2 {
            selected = picked.first ?? selected
            picked = []
        }
        list()
    }

    public func search(_ text: String) {
        query = text
    }

    public func setPreference(_ preference: AppPreference, for apps: [String]) async {
        for app in apps { store.setPreference(preference, for: app) }
        await apply()
    }

    public func setKind(_ kind: AppKind??, for apps: [String]) async {
        for app in apps { store.setKind(kind, for: app) }
        await apply()
    }

    public func setHome(_ screen: String?, for apps: [String]) async {
        for app in apps {
            // Nothing chosen for it any more is no reason to take it off the page.
            added.insert(app)
            store.setHomeScreen(screen, for: app)
        }
        await apply()
    }

    public func reset(_ apps: [String]) async {
        for app in apps {
            added.insert(app)
            store.setPreference(nil, for: app)
            store.setKind(nil, for: app)
            store.setHomeScreen(nil, for: app)
        }
        await apply()
    }

    /// Lists an app that is neither open nor changed, and shows it.
    public func add(_ bundleID: String) {
        added.insert(bundleID)
        picked = []
        query = ""
        selected = bundleID
        list()
    }

    public func forgetSize(_ bundleID: String) async {
        store.forgetMinimum(for: bundleID)
        await apply()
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
        added.insert(bundleID)
        store.setPreference(nil, for: bundleID)
        store.setKind(nil, for: bundleID)
        store.setHomeScreen(nil, for: bundleID)
        await apply()
    }

    private func apply() async {
        // The choice shows at once; the windows are looked at after.
        list()
        await refresh()
        await changed()
    }

    private func list() {
        let made = AppList.Made(shapes: shapes.shapes, layouts: layouts.layouts, automations: automations.automations)
        shapesMade = made.shapes
        // Those picked stay listed while they are.
        rows = AppList.rows(open: open, store: store, added: added.union(picked), made: made, name: name)
    }
}
