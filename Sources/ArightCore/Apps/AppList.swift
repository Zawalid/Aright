import Foundation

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

    public init(
        bundleID: String, name: String, preference: AppPreference, kind: AppKind?, isOpen: Bool, isChanged: Bool
    ) {
        self.bundleID = bundleID
        self.name = name
        self.preference = preference
        self.kind = kind
        self.isOpen = isOpen
        self.isChanged = isChanged
    }
}

public enum AppList {
    /// The apps with a window open, then the others something was chosen for, each group by name. `name` finds the
    /// name of an app that is not open.
    public static func rows(
        open: [ManagedWindow], store: any ChoiceStore, name: (String) -> String?
    ) -> [AppRow] {
        var seen: Set<String> = []
        let running = open.filter { seen.insert($0.bundleID).inserted }.map { ($0.bundleID, $0.appName, true) }
        let chosen = Set(store.savedPreferences.keys).union(store.savedKinds.keys)
        let remembered = chosen.subtracting(seen).map { bundleID in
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
                kind: store.kind(for: app.0), isOpen: app.2, isChanged: chosen.contains(app.0))
        }
    }
}
