import ArightCore
import SwiftUI

/// The parts of the window a tour can point at. Each is tagged where it is drawn with `.tourTarget`.
enum TourTarget: Hashable {
    case sidebar, now, shapes, layouts, automations, apps, general, replay
}

/// Where each frame is, in the window's own coordinates.
struct TourFramesKey: PreferenceKey {
    static let defaultValue: [TourTarget: CGRect] = [:]

    static func reduce(value: inout [TourTarget: CGRect], nextValue: () -> [TourTarget: CGRect]) {
        value.merge(nextValue()) { _, new in new }
    }
}

enum TourSpace {
    static let name = "tour"
}

extension View {
    /// Lets a tour point at this view.
    func tourTarget(_ target: TourTarget) -> some View {
        background {
            GeometryReader { proxy in
                Color.clear.preference(
                    key: TourFramesKey.self, value: [target: proxy.frame(in: .named(TourSpace.name))])
            }
        }
    }
}

/// A small moving picture on a card, for the stops that are easier to see than to read.
enum TourPicture {
    case desk, shapes, layouts, automations
}

extension TourStop {
    /// The part this stop points at; nil for one that speaks to the whole app.
    var target: TourTarget? {
        switch self {
        case .welcome, .menuBar: nil
        case .sidebar: .sidebar
        case .now: .now
        case .shapes: .shapes
        case .layouts: .layouts
        case .automations: .automations
        case .apps: .apps
        case .general: .general
        case .comeBack: .replay
        }
    }

    /// The page that has to be showing for the stop.
    var page: Page {
        switch self {
        case .welcome, .sidebar, .now, .menuBar: .now
        case .shapes: .shapes
        case .layouts: .layouts
        case .automations: .automations
        case .apps: .apps
        case .general, .comeBack: .settings
        }
    }

    var general: GeneralSection? {
        switch self {
        case .general: .keys
        case .comeBack: .about
        default: nil
        }
    }

    var picture: TourPicture? {
        switch self {
        case .welcome: .desk
        case .shapes: .shapes
        case .layouts: .layouts
        case .automations: .automations
        default: nil
        }
    }
}

extension Page {
    /// What a tour points at for a page's row in the sidebar.
    var tourTarget: TourTarget {
        switch self {
        case .now: .now
        case .shapes: .shapes
        case .layouts: .layouts
        case .automations: .automations
        case .apps: .apps
        case .settings: .general
        }
    }
}

extension SidebarKind {
    var tourTarget: TourTarget { page.tourTarget }
}
