import AppKit
import ArightCore

extension AppearanceChoice {
    /// Nil follows the Mac.
    var appearance: NSAppearance? {
        switch self {
        case .matchMac: nil
        case .light: NSAppearance(named: .aqua)
        case .dark: NSAppearance(named: .darkAqua)
        }
    }

    var title: String {
        switch self {
        case .matchMac: Branding.Copy.matchMac
        case .light: Branding.Copy.light
        case .dark: Branding.Copy.dark
        }
    }

    /// Every window and panel takes it, since none sets one of its own.
    @MainActor
    func apply() {
        NSApp.appearance = appearance
    }
}
