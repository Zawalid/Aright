import SwiftUI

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
        static let seat: CGFloat = 10
        static let menuTile: CGFloat = 22
    }

    static let seatInset: CGFloat = 3
    static let inspectorWidth: CGFloat = 316

    /// Offscreen renders cannot draw a backdrop blur, native menus or system materials.
    static var offscreen: Bool { ProcessInfo.processInfo.environment["ARIGHT_NO_GLASS"] == "1" }

    /// Stage and seats move in 180 ms.
    static func motion(reduced: Bool) -> Animation? {
        reduced ? nil : .easeOut(duration: 0.18)
    }
}

extension Color {
    init(hex: UInt32) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255)
    }
}
