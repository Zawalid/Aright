import SwiftUI

/// The main window: neutral macOS dark surfaces and one marigold accent for what is chosen or in use. Other colour
/// comes only from app icons.
enum Graphite {
    static let shell = Color(hex: 0x1E1E1F)
    static let desk = Color(hex: 0x121213)
    static let menuBar = Color(hex: 0x1A1A1B)
    static let window = Color(hex: 0x29292B)
    static let titleBar = Color(hex: 0x333335)
    static let card = Color(hex: 0x303033)
    static let hover = Color.white.opacity(0.07)
    static let chosen = Color.white.opacity(0.12)
    static let line = Color.white.opacity(0.08)
    static let rim = Color.white.opacity(0.13)
    static let text = Color(hex: 0xEDEDEE)
    static let soft = Color(hex: 0x9C9CA1)
    static let mark = Color(hex: 0xFFC247)
    static let ink = Color(hex: 0x1C1402)

    static let headerHeight: CGFloat = 52
    static let consoleHeight: CGFloat = 60

    /// Windows take their seats with a short spring, one after another.
    static func flight(_ order: Int, reduced: Bool) -> Animation? {
        reduced ? nil : .spring(response: 0.48, dampingFraction: 0.86).delay(Double(order) * 0.034)
    }
}

/// The smoked glass values from `docs/design/research.md`. Every surface takes its colors from here.
enum Theme {
    static let lit = Color(hex: 0xF4F6F8)
    static let ink = Color(hex: 0x14161A)
    /// Marigold: only for selection, drawing and switches.
    static let mark = Color(hex: 0xFFC53D)
    static let text = Color(hex: 0xF4F5F7)
    static let soft = Color(hex: 0xF4F5F7).opacity(0.62)
    static let faint = Color(hex: 0xF4F5F7).opacity(0.38)
    static let tile = Color.white.opacity(0.065)
    static let tileHover = Color.white.opacity(0.11)
    static let rim = Color.white.opacity(0.18)
    static let line = Color.white.opacity(0.10)
    static let smoke = Color(hex: 0x1A1C22)

    enum Radius {
        static let window: CGFloat = 22
        static let tile: CGFloat = 14
        static let control: CGFloat = 10
        static let menuTile: CGFloat = 22
    }

    /// Offscreen renders cannot draw a backdrop blur, native menus or system materials.
    static var offscreen: Bool { ProcessInfo.processInfo.environment["ARIGHT_NO_GLASS"] == "1" }
}

extension Color {
    init(hex: UInt32) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255)
    }
}
