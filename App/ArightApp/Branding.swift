import ArightCore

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
        static let waitingBehind = "Waiting behind"
        static let seats = "Seats"
        static let thisShape = "This shape"
        static let everyShape = "Every shape"
        static let mainWidth = "Main width"
        static let gap = "Gap between windows"
        static let makeMain = "Put in the big seat"
        static let inUse = "The window you are in"
        static let emptyDesktop = "Open a window and it appears here."
        static let noScreen = "Reading your screen"
        static let options = "Options for"

        static func shape(_ step: Int, of count: Int) -> String { "Shape \(step) of \(count)" }
        static func windows(_ group: Int, of groups: Int) -> String { "Windows \(group) of \(groups)" }
        static func more(_ count: Int) -> String { "and \(count) more" }
    }

    static let arrangeKeys = ["⌃", "⌥", "A"]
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

    var note: String? {
        switch self {
        case .tall: "Likes tall"
        case .small: "Likes small"
        case .either, .ignore: nil
        }
    }
}
