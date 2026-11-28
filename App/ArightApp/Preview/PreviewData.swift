import SwiftUI

/// Drawn stand-ins for app icons, so previews do not depend on what is installed.
@MainActor
struct PreviewIcons: IconProviding {
    func icon(for bundleID: String) -> Image? {
        let known: [String: (UInt32, String)] = [
            "claude": (0xD9825F, "asterisk"), "com.apple.finder": (0x3D9DF6, "face.smiling"),
            "com.google.Chrome": (0x2F9E58, "globe"), "com.apple.Terminal": (0x23262D, "terminal"),
            "com.apple.Notes": (0xC99B14, "note.text"), "net.whatsapp.WhatsApp": (0x28A85C, "message.fill"),
        ]
        let (color, symbol) = known[bundleID] ?? (0x6B7280, "app")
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
