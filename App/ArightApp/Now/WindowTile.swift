import ArightCore
import SwiftUI

/// One window on the desk, drawn as a window: its buttons and title on top, its app's icon in the body. Nothing is
/// captured from the screen. A narrow tile drops the title, then the name; a low one is only the icon.
struct WindowTile: View {
    let window: ManagedWindow
    let icon: Image?
    var lead = false
    var selected = false
    /// Steps back so that outlines drawn over it can be read.
    var dimmed = false

    static let radius: CGFloat = 8
    private static let barHeight: CGFloat = 28

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Self.radius, style: .continuous)
        GeometryReader { proxy in
            let barred = proxy.size.height >= 72 && proxy.size.width >= 72
            VStack(spacing: 0) {
                if barred { bar(proxy.size.width) }
                picture(proxy.size, barred: barred)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
        .background(shape.fill(Graphite.window))
        .overlay(shape.fill(Graphite.desk.opacity(dimmed ? 0.8 : 0)))
        .clipShape(shape)
        .overlay(
            shape.strokeBorder(border.opacity(dimmed ? 0.35 : 1), lineWidth: selected || lead ? 1.5 : 1)
        )
        .shadow(color: .black.opacity(0.4), radius: 12, y: 7)
        .contentShape(shape)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Branding.Copy.tile(window, lead: lead))
    }

    private var border: Color {
        if selected { return Graphite.text }
        return lead ? Graphite.mark : Graphite.rim
    }

    private func bar(_ width: CGFloat) -> some View {
        HStack(spacing: 10) {
            HStack(spacing: 5) {
                ForEach(Array([0xFF5F57, 0xFEBC2E, 0x28C840].enumerated()), id: \.offset) { _, hex in
                    Circle()
                        .fill(lead ? Color(hex: UInt32(hex)) : Color.white.opacity(0.18))
                        .frame(width: 8, height: 8)
                }
            }
            if width >= 130 {
                Text(window.appName)
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(lead ? Graphite.text : Graphite.soft)
                    .layoutPriority(1)
                // A title with room for only a few letters says nothing; the name is measured roughly.
                if width - CGFloat(window.appName.count) * 7 >= 150, !window.title.isEmpty {
                    Text(window.title).font(.system(size: 11.5)).foregroundStyle(Graphite.soft)
                }
            }
            Spacer(minLength: 0)
        }
        .lineLimit(1)
        .truncationMode(.middle)
        .padding(.horizontal, 10)
        .frame(height: Self.barHeight)
        .background(Graphite.titleBar)
        .overlay(alignment: .bottom) { Rectangle().fill(Color.black.opacity(0.35)).frame(height: 1) }
        .opacity(dimmed ? 0.2 : 1)
    }

    @ViewBuilder
    private func picture(_ size: CGSize, barred: Bool) -> some View {
        let room = min(size.width, size.height - (barred ? Self.barHeight : 0))
        let side = min(64, max(14, room * 0.42))
        if let icon {
            icon.resizable().interpolation(.high).frame(width: side, height: side).opacity(dimmed ? 0 : 1)
        } else {
            Text(window.appName).font(.system(size: 12, weight: .semibold)).lineLimit(1).opacity(dimmed ? 0 : 1)
        }
    }
}
