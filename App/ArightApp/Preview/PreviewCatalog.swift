import ArightCore
import SwiftUI

struct PreviewScene {
    let id: String
    let size: CGSize
    let view: AnyView

    init(_ id: String, width: CGFloat, height: CGFloat, @ViewBuilder view: () -> some View) {
        self.id = id
        size = CGSize(width: width, height: height)
        self.view = AnyView(view())
    }
}

/// Every screen and state, for `scripts/render-previews.sh`.
@MainActor
enum PreviewCatalog {
    static var all: [PreviewScene] {
        components + now + shapes + layouts + automations + settings + aim + panels
    }

    private static var components: [PreviewScene] {
        [
            PreviewScene("components", width: 760, height: 560) {
                ComponentSheet().padding(24).panelGlass()
            }
        ]
    }
}

private struct ComponentSheet: View {
    private let seats = [
        CGRect(x: 0, y: 0, width: 0.69, height: 1), CGRect(x: 0.69, y: 0, width: 0.31, height: 0.3),
        CGRect(x: 0.69, y: 0.3, width: 0.31, height: 0.7),
    ]

    var body: some View {
        let icons = PreviewIcons()
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                Button("Put back") {}.buttonStyle(TileButtonStyle())
                Button {
                } label: {
                    HStack {
                        Text("Arrange")
                        Keycaps(keys: ["⌃", "⌥", "A"], onLit: true)
                    }
                }
                .buttonStyle(TileButtonStyle(kind: .lit))
                Button("Disabled") {}.buttonStyle(TileButtonStyle()).disabled(true)
                Keycaps(keys: ["⌃", "⌥", "⇧", "A"])
            }
            MarkSlider(
                value: 0.69, range: 0.5...0.8, step: 0.01, label: "Main width",
                describe: { "\(Int(($0 * 100).rounded()))%" }, commit: { _ in }
            )
            .frame(width: 280)
            .padding(12)
            .tileSurface()
            HStack(spacing: 10) {
                Miniature(seats: seats, selected: true)
                Miniature(seats: seats)
                Miniature(seats: seats, size: CGSize(width: 52, height: 34))
            }
            HStack(alignment: .top, spacing: 10) {
                tile("com.anthropic.claudefordesktop", "Claude", lead: true, icons).frame(width: 220, height: 180)
                tile("com.apple.finder", "An application with a very long name", selected: true, icons)
                    .frame(width: 160, height: 130)
                tile("com.google.Chrome", "Chrome", icons).frame(width: 110, height: 80)
                tile("com.apple.Terminal", "Terminal", icons).frame(width: 60, height: 44)
            }
        }
        .foregroundStyle(Theme.text)
        .font(.system(size: 13))
    }

    private func tile(
        _ bundleID: String, _ name: String, lead: Bool = false, selected: Bool = false, _ icons: PreviewIcons
    ) -> some View {
        WindowTile(
            window: ManagedWindow(
                id: WindowID(raw: 1), bundleID: bundleID, appName: name, title: "Window title", frame: .zero),
            icon: icons.icon(for: bundleID), lead: lead, selected: selected)
    }
}
