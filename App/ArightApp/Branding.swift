import ArightCore
import CoreGraphics

/// Everything that names the app. The URL scheme is also declared in `project.yml`.
enum Branding {
    static let name = "Aright"
    static let menuBarSymbol = "rectangle.split.2x1"
    static let arrangeShortcut = "Control-Option-A"

    enum Copy {
        static let arrange = "Arrange"
        static let putBack = "Put Back"
        static let open = "Open Aright"
        static let quit = "Quit Aright"
        static let permissionTitle = "Let Aright move your windows"
        static let permissionBody =
            "macOS asks for the Accessibility permission before one app can move another app's windows. "
            + "Aright uses it for nothing else, and nothing leaves your Mac."
        static let openSettings = "Open Accessibility Settings"
        static let grantedTitle = "Ready"
        static let grantedBody = "Press \(Branding.arrangeShortcut) to arrange your windows."
        static let shortcutTaken = "A shortcut is already used by another app"
        static let mainWidth = "Main width"
        static let gap = "Gap between windows"
        static let makeMain = "Put in the big seat"
        static let inUse = "The window you are in"
        static let inUseShort = "In use"
        static let asItIs = "As it is"
        static let waiting = "Waiting"
        static let makeMainShort = "Make main"
        static let likes = "Likes to be"
        static let emptyDesktop = "Open a window and it appears here."
        static let noScreen = "Reading your screen"

        static func shape(_ step: Int, of count: Int) -> String { "Shape \(step) of \(count)" }
        static func windows(_ group: Int, of groups: Int) -> String { "Windows \(group) of \(groups)" }
        static func group(_ group: Int, of groups: Int) -> String { "windows \(group) of \(groups)" }
        static func more(_ count: Int) -> String { "\(count) more" }
        static func openWindows(_ count: Int) -> String { count == 1 ? "1 window open" : "\(count) windows open" }
        static func percent(_ share: CGFloat) -> String { "\(Int((share * 100).rounded()))%" }
        static func points(_ value: CGFloat) -> String { "\(Int(value.rounded())) pt" }
        static func cannotShrink(_ app: String) -> String { "\(app) cannot be narrower than this" }
        static func bringIn(_ window: String) -> String { "Bring in \(window)" }
        static func window(_ window: ManagedWindow) -> String {
            window.title.isEmpty ? window.appName : "\(window.appName), \(window.title)"
        }
        static func tile(_ window: ManagedWindow, lead: Bool) -> String {
            lead ? "\(Self.window(window)), \(inUseShort)" : Self.window(window)
        }
    }

    static let arrangeKeys = ["⌃", "⌥", "A"]
}

extension MapEntry {
    /// The person's own name for a shape, or what Aright calls it.
    var title: String { name ?? shape.builtInID?.title ?? "" }
}

extension ShapeID {
    var title: String {
        switch self {
        case .oneFull: "Full"
        case .oneCentered: "Centered"
        case .twoDefault: "Main and side"
        case .twoHalves: "Halves"
        case .twoMirrored, .threeMirrored: "Mirrored"
        case .threeDefault: "Main and two"
        case .threeColumns: "Columns"
        case .threeTop, .fourTop, .portraitTop: "Main on top"
        case .fourDefault: "Main and three"
        case .fourHalf: "Half and three"
        case .fourGrid: "Grid"
        case .portraitBottom: "Main below"
        case .portraitBands: "Bands"
        case .fiveGrid: "Main and four"
        case .fiveMiddle: "Middle and four"
        case .fiveTop, .sixTop: "Main on top"
        case .sixMiddle: "Middle and five"
        case .sixGrid: "Grid"
        }
    }
}

extension AppPreference {
    var title: String {
        switch self {
        case .tall: "Tall"
        case .small: "Small"
        case .either: "Either"
        case .ignore: "Ignore"
        }
    }

}
