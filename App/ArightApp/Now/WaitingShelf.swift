import ArightCore
import SwiftUI

/// The windows that wait for a later press, each by name. A click brings one into the last seat.
struct WaitingShelf: View {
    let waiting: [ManagedWindow]
    let lastSeat: WindowID?
    let icons: any IconProviding
    let actions: NowActions
    @Binding var ui: DeskUI

    static let height: CGFloat = 48
    private static let shown = 4

    var body: some View {
        let rest = waiting.dropFirst(Self.shown)
        HStack(spacing: 8) {
            Text(Branding.Copy.waiting)
                .font(.system(size: 12))
                .foregroundStyle(Graphite.soft)
                .padding(.trailing, 6)
                .fixedSize()
            ForEach(waiting.prefix(Self.shown), id: \.id.raw) { window in
                WaitingCard(window: window, icon: icons.icon(for: window.bundleID)) { bring(window.id) }
                    .windowDrag(window.id) { actions.swap($0, window.id) }
                    .contextMenu { Button(Branding.Copy.makeMain) { actions.makeMain(window.id) } }
            }
            if !rest.isEmpty {
                GlassMenu {
                    ForEach(rest, id: \.id.raw) { window in
                        Button(Branding.Copy.window(window)) { bring(window.id) }
                    }
                } label: {
                    Text(Branding.Copy.more(rest.count))
                        .font(.system(size: 12))
                        .foregroundStyle(Graphite.soft)
                        .padding(.horizontal, 8)
                        .frame(height: Self.height)
                        .contentShape(Rectangle())
                }
                .fixedSize()
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: Self.height)
    }

    private func bring(_ window: WindowID) {
        guard let lastSeat else { return }
        ui.mode = .arranged
        actions.swap(window, lastSeat)
    }
}

private struct WaitingCard: View {
    let window: ManagedWindow
    let icon: Image?
    let bring: () -> Void

    @State private var hovered = false

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 8, style: .continuous)
        Button(action: bring) {
            HStack(spacing: 10) {
                if let icon {
                    icon.resizable().interpolation(.high).frame(width: 30, height: 30)
                } else {
                    Image(systemName: "macwindow").frame(width: 30, height: 30)
                }
                VStack(alignment: .leading, spacing: 1) {
                    Text(window.appName).font(.system(size: 12, weight: .semibold))
                    if !window.title.isEmpty {
                        Text(window.title).font(.system(size: 11)).foregroundStyle(Graphite.soft)
                    }
                }
                .lineLimit(1)
                .truncationMode(.middle)
            }
            .padding(.leading, 9)
            .padding(.trailing, 12)
            .frame(height: Self.height)
            .frame(maxWidth: 190, alignment: .leading)
            .fixedSize(horizontal: false, vertical: true)
            .background(shape.fill(hovered ? Graphite.chosen : Color.white.opacity(0.05)))
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .onHover { hovered = $0 }
        .help(Branding.Copy.window(window))
        .accessibilityLabel(Branding.Copy.bringIn(Branding.Copy.window(window)))
    }

    private static let height: CGFloat = 46
}
