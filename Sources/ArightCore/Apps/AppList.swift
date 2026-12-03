import CoreGraphics
import Foundation

/// Something the person made that names an app.
public enum AppUse: Equatable, Hashable, Sendable {
    case shape(UUID, String)
    case layout(UUID, String)
    case automation(UUID, String)
}

/// One app on the Apps page.
public struct AppRow: Equatable, Sendable, Identifiable {
    public var id: String { bundleID }
    public let bundleID: String
    public let name: String
    public let preference: AppPreference
    public let kind: AppKind?
    public let isOpen: Bool
    /// Whether the person has chosen anything for it.
    public let isChanged: Bool
    /// How many windows of it are open.
    public let windows: Int
    /// The smallest its window has been found to go.
    public let smallest: CGSize?
    public let uses: [AppUse]
    /// The screen its windows are always arranged on.
    public let home: String?

    public init(
        bundleID: String, name: String, preference: AppPreference, kind: AppKind?, isOpen: Bool, isChanged: Bool,
        windows: Int = 0, smallest: CGSize? = nil, uses: [AppUse] = [], home: String? = nil
    ) {
        self.home = home
        self.windows = windows
        self.smallest = smallest
        self.uses = uses
        self.bundleID = bundleID
        self.name = name
        self.preference = preference
        self.kind = kind
        self.isOpen = isOpen
        self.isChanged = isChanged
    }
}

public enum AppList {
    /// What the person made, for saying which of it names an app.
    public struct Made: Sendable {
        public var shapes: [UserShape]
        public var layouts: [Layout]
        public var automations: [Automation]

        public init(shapes: [UserShape] = [], layouts: [Layout] = [], automations: [Automation] = []) {
            self.shapes = shapes
            self.layouts = layouts
            self.automations = automations
        }
    }

    /// The apps with a window open, then the others something was chosen for or that were `added`, each group by
    /// name. `name` finds the name of an app that is not open.
    public static func rows(
        open: [ManagedWindow], store: any ChoiceStore, added: Set<String> = [], made: Made = Made(),
        name: (String) -> String?
    ) -> [AppRow] {
        var seen: Set<String> = []
        let running = open.filter { seen.insert($0.bundleID).inserted }.map { ($0.bundleID, $0.appName, true) }
        let homes = store.savedHomes
        let chosen = Set(store.savedPreferences.keys).union(store.savedKinds.keys).union(homes.keys)
        let remembered = chosen.union(added).subtracting(seen).map { bundleID in
            let last = bundleID.split(separator: ".").last.map(String.init) ?? bundleID
            return (bundleID, name(bundleID) ?? last, false)
        }
        let byName = { (a: (String, String, Bool), b: (String, String, Bool)) in
            let order = a.1.localizedCaseInsensitiveCompare(b.1)
            return order == .orderedSame ? a.0 < b.0 : order == .orderedAscending
        }
        return (running.sorted(by: byName) + remembered.sorted(by: byName)).map { app in
            AppRow(
                bundleID: app.0, name: app.1, preference: store.preference(for: app.0),
                kind: store.kind(for: app.0), isOpen: app.2, isChanged: chosen.contains(app.0),
                windows: open.filter { $0.bundleID == app.0 }.count, smallest: store.minimumSize(for: app.0),
                uses: uses(of: app.0, in: made), home: homes[app.0])
        }
    }

    private static func uses(of app: String, in made: Made) -> [AppUse] {
        let shapes = made.shapes.filter { shape in
            shape.rules.contains { rule in
                switch rule {
                case .app(let wanted, _), .opening(let wanted, _): wanted == app
                case .inUse, .next, .empty, .kind: false
                }
            }
        }
        let layouts = made.layouts.filter { layout in
            layout.seats.contains(app) || layout.kept.contains(app) || layout.items.contains(.app(app))
        }
        let automations = made.automations.filter { automation in
            if automation.trigger == .appOpens(app) || automation.trigger == .appQuits(app) { return true }
            if automation.conditions.contains(.app(app, open: true))
                || automation.conditions.contains(.app(app, open: false))
            {
                return true
            }
            return automation.steps.contains { step in
                switch step {
                case .open(let item): item == .app(app)
                case .hideOthers(let kept): kept.contains(app)
                case .layout, .shape, .link, .sound, .wait: false
                }
            }
        }
        return shapes.map { .shape($0.id, $0.name) } + layouts.map { .layout($0.id, $0.name) }
            + automations.map { .automation($0.id, $0.name) }
    }
}
