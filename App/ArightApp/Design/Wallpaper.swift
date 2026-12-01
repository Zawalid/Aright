import SwiftUI

/// The surface behind a picture of the screen: the real wallpaper when it can be read, otherwise a quiet, even tone.
struct Wallpaper: View {
    var image: Image?

    @Environment(\.colorScheme) private var scheme

    var body: some View {
        if let image {
            Color.clear.overlay { image.resizable().scaledToFill() }.clipped()
        } else {
            LinearGradient(
                colors: scheme == .dark
                    ? [Color(hex: 0x2A2B32), Color(hex: 0x1B1C21)] : [Color(hex: 0xE9EAF0), Color(hex: 0xD6D8E1)],
                startPoint: .topLeading, endPoint: .bottomTrailing)
        }
    }
}
