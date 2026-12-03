import Foundation
import Observation

/// A group of the person's own things in the sidebar.
public enum SidebarKind: String, CaseIterable, Sendable {
    case layouts, automations, shapes
}

/// Something the sidebar can take the person to.
public enum SidebarTarget: Hashable, Sendable {
    case layout(UUID)
    case automation(UUID)
    case shape(UUID)
    case app(String)
    /// A part of General, by its name in the code.
    case part(String)
}

/// A thing that can be searched for.
public struct SidebarEntry: Equatable, Sendable {
    public let target: SidebarTarget
    public let name: String

    public init(target: SidebarTarget, name: String) {
        self.target = target
        self.name = name
    }
}

/// What the sidebar itself remembers: what is searched for, what is folded, how wide it is and whether it shows.
@MainActor
@Observable
public final class SidebarModel {
    public static let usualWidth: CGFloat = 224
    public static let widths: ClosedRange<CGFloat> = 200...280

    private enum Key {
        static let width = "sidebarWidth", hidden = "sidebarHidden", folded = "sidebarFolded"
    }

    public var query = "" {
        // A new search starts from its first find.
        didSet { place = 0 }
    }
    public var isHidden: Bool {
        didSet { defaults.set(isHidden, forKey: Key.hidden) }
    }
    public private(set) var width: CGFloat
    private var folded: Set<SidebarKind>
    private var place = 0
    @ObservationIgnored private let defaults: UserDefaults

    public init(defaults: UserDefaults) {
        self.defaults = defaults
        isHidden = defaults.bool(forKey: Key.hidden)
        let kept = defaults.double(forKey: Key.width)
        width = kept > 0 ? Self.within(kept) : Self.usualWidth
        folded = Set((defaults.stringArray(forKey: Key.folded) ?? []).compactMap(SidebarKind.init(rawValue:)))
    }

    private var wanted: String { query.trimmingCharacters(in: .whitespaces) }
    public var isSearching: Bool { !wanted.isEmpty }

    /// Nothing is folded away from a search.
    public func isFolded(_ kind: SidebarKind) -> Bool { !isSearching && folded.contains(kind) }

    public func fold(_ kind: SidebarKind) {
        if folded.remove(kind) == nil { folded.insert(kind) }
        defaults.set(folded.map(\.rawValue).sorted(), forKey: Key.folded)
    }

    public func setWidth(_ wide: CGFloat) {
        width = Self.within(wide)
        defaults.set(Double(width), forKey: Key.width)
    }

    private static func within(_ wide: CGFloat) -> CGFloat {
        min(max(wide, widths.lowerBound), widths.upperBound)
    }

    /// Those that match what is typed, in the order given.
    public func found(in entries: [SidebarEntry]) -> [SidebarEntry] {
        isSearching ? entries.filter { $0.name.localizedStandardContains(wanted) } : entries
    }

    /// The one Return would go to.
    public func highlighted(in entries: [SidebarEntry]) -> SidebarEntry? {
        guard isSearching else { return nil }
        let found = found(in: entries)
        return found.isEmpty ? nil : found[min(place, found.count - 1)]
    }

    public func moveHighlight(by step: Int, in entries: [SidebarEntry]) {
        place = min(max(place + step, 0), max(found(in: entries).count - 1, 0))
    }
}
