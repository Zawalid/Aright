import SwiftUI

enum Page: CaseIterable, Hashable {
    /// In the order the sidebar has them, which is the order their number keys go in.
    case now, layouts, automations, shapes, apps, settings

    var title: String {
        switch self {
        case .now: Branding.Copy.pageNow
        case .shapes: Branding.Copy.pageShapes
        case .layouts: Branding.Copy.pageLayouts
        case .automations: Branding.Copy.pageAutomations
        case .apps: Branding.Copy.pageApps
        case .settings: Branding.Copy.pageSettings
        }
    }

    var symbol: String {
        switch self {
        case .now: "macwindow"
        case .shapes: "rectangle.split.2x1"
        case .layouts: "square.stack"
        case .automations: "bolt"
        case .apps: "square.grid.2x2"
        case .settings: "gearshape"
        }
    }
}

/// Whether a press would work, said at the right of the title bar.
enum ShellStatus: Equatable {
    case ready, needsPermission, keysTaken

    var title: String {
        switch self {
        case .ready: Branding.Copy.statusReady
        case .needsPermission: Branding.Copy.statusNeedsPermission
        case .keysTaken: Branding.Copy.statusKeysTaken
        }
    }
}
