import AppKit
import SwiftUI

/// Glass surfaces in light and dark, and one marigold accent for what is chosen or in use. Other colour comes
/// from app icons, green for a state that is fine and red for a problem.
enum Graphite {
    /// The window behind everything.
    static let shell = pair(0xF5F5F7, 0x1E1E21)
    /// The list at the left, a little apart from the page.
    static let sidebar = dynamic(color(0x000000, 0.025), color(0x000000, 0.2))
    /// Laid over the blur of the desktop, so that words stay readable on any wallpaper.
    static let veil = dynamic(color(0xFFFFFF, 0.45), color(0x000000, 0.35))
    /// A tile of the menu bar panel, which lies on the desktop itself and has no window behind it to soften it.
    static let tile = dynamic(color(0xF7F7F9, 0.72), color(0x1F2024, 0.66))
    /// The window, and what floats on it, where surfaces are solid. In the dark both sit well under `shell` and
    /// `card`, which read as grey once nothing shows through them.
    static let solidShell = pair(0xF5F5F7, 0x0F0F11)
    static let solidCard = pair(0xFFFFFF, 0x1B1B1E)
    /// Stands in for that blur where it cannot be drawn.
    static let backdrop = pair(0xE8E9EE, 0x26272C)
    /// A card floating on the glass, its sheen and the two ends of its rim.
    static let frost = dynamic(color(0xFFFFFF, 0.62), color(0x1F2024, 0.62))
    static let sheen = dynamic(color(0xFFFFFF, 0.45), color(0xFFFFFF, 0.07))
    static let rimTop = dynamic(color(0xFFFFFF, 0.95), color(0xFFFFFF, 0.22))
    static let rimBottom = dynamic(color(0x000000, 0.07), color(0xFFFFFF, 0.05))
    /// A card or a control raised from the page.
    static let panel = dynamic(color(0xFFFFFF, 0.72), color(0xFFFFFF, 0.065))
    /// What a screen picture or a typing field is cut into.
    static let desk = dynamic(color(0x000000, 0.065), color(0x000000, 0.28))
    static let menuBar = pair(0xF1F1F5, 0x202023)
    /// The body of a window picture, and its title strip.
    static let window = pair(0xFBFBFC, 0x2C2C30)
    static let titleBar = pair(0xE7E7EB, 0x38383D)
    /// A surface floating above the page.
    static let card = pair(0xFFFFFF, 0x323236)
    static let hover = tint(light: 0.045, dark: 0.055)
    static let chosen = tint(light: 0.08, dark: 0.12)
    /// Laid over a thing under the pointer, and under a press.
    static let glow = tint(light: 0.065, dark: 0.07)
    static let press = tint(light: 0.13, dark: 0.13)
    /// The same for what deletes.
    static let dangerGlow = dynamic(color(0xB4372A, 0.12), color(0xFF7A6B, 0.18))
    static let dangerPress = dynamic(color(0xB4372A, 0.22), color(0xFF7A6B, 0.3))
    static let line = tint(light: 0.08, dark: 0.075)
    static let rim = tint(light: 0.15, dark: 0.15)
    /// The picked segment of a choice.
    static let thumb = dynamic(NSColor.white, NSColor(white: 1, alpha: 0.17))
    static let text = pair(0x1C1C1F, 0xF2F2F4)
    static let soft = tint(light: 0.6, dark: 0.56)
    /// Marigold as a fill, as a line, as a symbol on a surface and as a wash behind one.
    static let mark = pair(0xF4AE1C, 0xFFC247)
    static let markLine = pair(0xD8930A, 0xFFC247)
    static let markText = pair(0x8A5800, 0xFFC247)
    static let markWash = dynamic(color(0xF4AE1C, 0.2), color(0xFFC247, 0.17))
    /// What is written on marigold.
    static let ink = pair(0x241800, 0x1C1402)
    static let fine = pair(0x137A43, 0x5BD58F)
    static let danger = pair(0xB4372A, 0xFF7A6B)
    /// A thing worth a look, short of a problem.
    static let warn = pair(0xA96A00, 0xF2A33A)
    static let shadow = dynamic(color(0x000000, 0.14), color(0x000000, 0.42))
    /// How strongly a window picture takes its app's colour.
    static let wash = 0.0

    /// Offscreen renders cannot draw native menus or text fields.
    static var offscreen: Bool { ProcessInfo.processInfo.environment["ARIGHT_NO_GLASS"] == "1" }

    /// The strip at the top where the window buttons sit and the window is dragged.
    static let titleBand: CGFloat = 28
    static let navWidth: CGFloat = 220
    static let sideWidth: CGFloat = 288
    static let gutter: CGFloat = 16
    static let radius: CGFloat = 14
    static let cardRadius: CGFloat = 22
    /// The room around the cards of the right column.
    static let sideInset: CGFloat = 10
    static let sideCard = sideWidth - sideInset * 2

    /// Windows take their seats with a short spring, one after another.
    static func flight(_ order: Int, reduced: Bool) -> Animation? {
        reduced ? nil : .spring(response: 0.48, dampingFraction: 0.86).delay(Double(order) * 0.034)
    }

    private static func pair(_ light: UInt32, _ dark: UInt32) -> Color {
        dynamic(color(light, 1), color(dark, 1))
    }

    /// Black over light surfaces, white over dark ones.
    private static func tint(light: CGFloat, dark: CGFloat) -> Color {
        dynamic(color(0x000000, light), color(0xFFFFFF, dark))
    }

    private static func dynamic(_ light: NSColor, _ dark: NSColor) -> Color {
        Color(
            nsColor: NSColor(name: nil) { appearance in
                appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light
            })
    }

    private static func color(_ hex: UInt32, _ alpha: CGFloat) -> NSColor {
        NSColor(
            srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
    }
}

extension Color {
    init(hex: UInt32) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255)
    }
}
