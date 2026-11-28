import ArightCore
import SwiftUI

/// Drawn stand-ins for app icons, so previews do not depend on what is installed.
@MainActor
struct PreviewIcons: IconProviding {
    private static let known: [String: (UInt32, String)] = [
        "com.anthropic.claudefordesktop": (0xD9714F, "asterisk"), "com.apple.finder": (0x2F8FF0, "face.smiling"),
        "com.google.Chrome": (0xDB4A3F, "globe"), "com.apple.Terminal": (0x23262D, "terminal"),
        "com.apple.Notes": (0xD9AA1E, "note.text"), "net.whatsapp.WhatsApp": (0x25C45A, "message.fill"),
        "com.apple.systempreferences": (0x8B909C, "gearshape"),
    ]

    /// The installed apps' own icons when asked for, to judge the real look on this Mac.
    static func chosen() -> any IconProviding {
        ProcessInfo.processInfo.environment["ARIGHT_REAL_ICONS"] == "1" ? SystemIcons() : PreviewIcons()
    }

    func tint(for bundleID: String) -> IconTint.Color {
        let color = Self.known[bundleID]?.0 ?? 0x6B7280
        return IconTint.dominant([
            IconTint.Pixel(
                red: Double((color >> 16) & 0xFF) / 255, green: Double((color >> 8) & 0xFF) / 255,
                blue: Double(color & 0xFF) / 255, alpha: 1)
        ])
    }

    func icon(for bundleID: String) -> Image? {
        let (color, symbol) = Self.known[bundleID] ?? (0x6B7280, "app")
        let tile = ZStack {
            RoundedRectangle(cornerRadius: 17, style: .continuous).fill(Color(hex: color))
            Image(systemName: symbol).font(.system(size: 30, weight: .semibold)).foregroundStyle(.white)
        }
        .frame(width: 64, height: 64)
        let renderer = ImageRenderer(content: tile)
        renderer.scale = 2
        return renderer.nsImage.map { Image(nsImage: $0) }
    }
}
