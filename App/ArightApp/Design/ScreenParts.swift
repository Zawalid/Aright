import SwiftUI

/// A picture of the screen at its own shape, as large as the room allows.
struct ScreenStage<Picture: View>: View {
    let aspect: CGFloat
    @ViewBuilder let picture: () -> Picture

    var body: some View {
        GeometryReader { proxy in
            let shape = max(aspect, 0.8)
            let width = min(proxy.size.width, proxy.size.height * shape)
            picture()
                .frame(width: max(width, 1), height: max(width / shape, 1))
                .shadow(color: Graphite.shadow, radius: 14, y: 8)
                .frame(width: proxy.size.width, height: proxy.size.height)
        }
    }
}

/// A shortcut as its key caps, waiting for new keys when pressed.
struct ShortcutButton: View {
    /// Nil when there is no shortcut.
    let keys: [String]?
    let listening: Bool
    let record: () -> Void

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 8, style: .continuous)
        Button(action: record) {
            Group {
                if listening {
                    Text(Branding.Copy.pressKeys).foregroundStyle(Graphite.markText)
                } else if let keys {
                    Keycaps(keys: keys)
                } else {
                    Text(Branding.Copy.setShortcut).foregroundStyle(Graphite.soft)
                }
            }
            .padding(.horizontal, 4)
            .frame(minWidth: 84, minHeight: 28)
            .background(shape.fill(Graphite.hover))
            .overlay(shape.strokeBorder(listening ? Graphite.markLine : .clear, lineWidth: 1.5))
            .contentShape(shape)
        }
        .buttonStyle(.plain)
    }
}
