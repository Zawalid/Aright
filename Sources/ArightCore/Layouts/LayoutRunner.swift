import CoreGraphics
import Foundation

/// Opening and hiding, as the Mac does it.
public protocol Launching: Sendable {
    /// Opens without bringing anything forward, so the person stays on their desktop. False when it could not be opened.
    func open(_ item: OpenItem) async -> Bool
    /// Opens a folder, file or page with this app, also without bringing it forward.
    func open(_ item: OpenItem, with app: String) async -> Bool
    func isRunning(_ app: String) async -> Bool
    /// The app that shows the item.
    func opener(of item: OpenItem) async -> String?
    /// Hides every other ordinary app, and says which ones it hid.
    func hide(except: Set<String>) async -> [String]
    func unhide(_ apps: [String]) async
}

public struct NoLauncher: Launching {
    public init() {}
    public func open(_ item: OpenItem) async -> Bool { false }
    public func open(_ item: OpenItem, with app: String) async -> Bool { false }
    public func isRunning(_ app: String) async -> Bool { false }
    public func opener(of item: OpenItem) async -> String? { nil }
    public func hide(except: Set<String>) async -> [String] { [] }
    public func unhide(_ apps: [String]) async {}
}

/// What came of applying a layout.
public struct LayoutReport: Equatable, Sendable {
    /// Nil when no window could be placed.
    public let map: ShapeMap?
    /// What was not opened, or opened no window in time.
    public let missing: [OpenItem]
    /// Apps whose window would not fit its seat, left where it was.
    public let tooLarge: [String]
    /// Apps already running that showed no window here: it is on another desktop, full screen, or there is none.
    public let elsewhere: [String]
    /// What was not opened because the person has not allowed it yet.
    public let waiting: [OpenItem]

    public init(
        map: ShapeMap?, missing: [OpenItem], tooLarge: [String], elsewhere: [String] = [], waiting: [OpenItem] = []
    ) {
        self.waiting = waiting
        self.elsewhere = elsewhere
        self.map = map
        self.missing = missing
        self.tooLarge = tooLarge
    }
}

/// The decisions of applying a layout that need no window system.
enum LayoutRunner {
    /// Windows of the current desktop that a layout may place, front to back.
    static func usable(_ snapshot: SystemSnapshot) -> [RawWindow] {
        snapshot.windows.filter {
            $0.isStandard && $0.isResizable && !$0.isMinimized && !$0.isHidden && !$0.isFullScreen && !$0.isOwn
        }
    }

    static func seatApps(_ layout: Layout) -> [String] {
        var seen: Set<String> = []
        return layout.seats.compactMap { $0 }.filter { seen.insert($0).inserted }
    }

    /// What to open: apps with no window, then the other things. A folder, file, page or command is opened each time,
    /// since there is no telling whether it is already there.
    static func toOpen(_ layout: Layout, present: Set<String>) -> [OpenItem] {
        var apps = seatApps(layout)
        for case .app(let app) in layout.items where !apps.contains(app) { apps.append(app) }
        let others = layout.items.filter { if case .app = $0 { false } else { true } }
        return apps.filter { !present.contains($0) }.map { .app($0) } + others
    }

    /// A box whose app is still to be asked for something.
    struct BoxOpening: Hashable {
        let app: String
        let item: OpenItem
    }

    /// Whether the window's title says it is showing the folder or file. A page's title says nothing of its address.
    /// Titles are only compared here, never kept.
    static func isShowing(_ window: ManagedWindow, _ item: OpenItem) -> Bool {
        let name: String
        switch item {
        case .folder(let path), .file(let path):
            name = ((path as NSString).expandingTildeInPath as NSString).lastPathComponent
        case .app, .web, .command: return false
        }
        let part = "[\\p{L}\\p{N}_-]"
        let pattern = "(?<!\(part))\(NSRegularExpression.escapedPattern(for: name))(?!\(part))"
        return window.title.range(of: pattern, options: [.regularExpression, .caseInsensitive]) != nil
    }

    /// The boxes whose app has no window showing what they ask for.
    static func boxesToOpen(_ layout: Layout, windows: [ManagedWindow]) -> [BoxOpening] {
        var left = windows
        return layout.shows.sorted { $0.key < $1.key }.compactMap { box, item in
            guard layout.seats.indices.contains(box), let app = layout.seats[box] else { return nil }
            if let index = left.firstIndex(where: { $0.bundleID == app && isShowing($0, item) }) {
                left.remove(at: index)
                return nil
            }
            return BoxOpening(app: app, item: item)
        }
    }

    static func mayRun(_ opening: BoxOpening, in layout: Layout) -> Bool {
        mayRun(opening.item, in: layout) && ItemCheck.mayShow(opening.item, in: opening.app)
    }

    static func mayRun(_ item: OpenItem, in layout: Layout) -> Bool {
        if Layout.needsApproval(item), !layout.approved.contains(item) { return false }
        return ItemCheck.mayOpen(item)
    }

    /// Its own screen while connected, otherwise the one the person is on.
    static func screen(for layout: Layout, in snapshot: SystemSnapshot) -> ScreenInfo? {
        if let saved = snapshot.screens.first(where: { $0.name == layout.screenName }) { return saved }
        let focused = snapshot.windows.first { $0.window.id == snapshot.focused }
        let leader =
            focused.flatMap { $0.isOwn ? nil : $0 }
            ?? snapshot.windows.first { $0.window.id == snapshot.previousFocused }
        let wanted = leader?.screen ?? snapshot.pointerScreen
        return snapshot.screens.first { $0.id == wanted } ?? snapshot.screens.first
    }

    /// A window showing what a box asks for goes there. Then each app's windows, most recent first, into its other
    /// seats in seat order.
    static func seating(_ layout: Layout, windows: [ManagedWindow]) -> [(seat: Int, window: ManagedWindow)] {
        var left = windows
        var found: [Int: ManagedWindow] = [:]
        for (seat, item) in layout.shows.sorted(by: { $0.key < $1.key }) where layout.seats.indices.contains(seat) {
            let app = layout.seats[seat]
            guard let index = left.firstIndex(where: { $0.bundleID == app && isShowing($0, item) }) else { continue }
            found[seat] = left.remove(at: index)
        }
        for (seat, app) in layout.seats.enumerated() where found[seat] == nil {
            guard let index = left.firstIndex(where: { $0.bundleID == app }) else { continue }
            found[seat] = left.remove(at: index)
        }
        return found.sorted { $0.key < $1.key }.map { ($0.key, $0.value) }
    }
}
