import ArightCore
import SwiftUI

/// One window on the desk: its buttons on top and who it is in the middle. Nothing is captured from the screen. As
/// the tile shrinks it drops the title, then the name, and keeps the icon.
struct WindowTile: View {
    let window: ManagedWindow
    let icon: Image?
    /// The app's colour, washed lightly over the picture.
    var tint: Color?
    var lead = false
    var selected = false
    /// Steps back so that outlines drawn over it can be read.
    var dimmed = false

    static let radius: CGFloat = 8
    private static let barHeight: CGFloat = 26

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Self.radius, style: .continuous)
        GeometryReader { proxy in
            let barred = proxy.size.height >= 72 && proxy.size.width >= 72
            VStack(spacing: 0) {
                if barred { bar }
                identity(in: proxy.size)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
        .background(shape.fill(tint?.opacity(Graphite.wash) ?? .clear))
        .background(shape.fill(Graphite.window))
        .overlay(shape.fill(Graphite.desk.opacity(dimmed ? 0.8 : 0)))
        .clipShape(shape)
        .overlay(
            shape.strokeBorder(border.opacity(dimmed ? 0.35 : 1), lineWidth: selected || lead ? 1.5 : 1)
        )
        .shadow(color: Graphite.shadow, radius: 12, y: 7)
        .contentShape(shape)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Branding.Copy.tile(window, lead: lead))
    }

    private var border: Color {
        if selected { return Graphite.text }
        return lead ? Graphite.text.opacity(0.55) : Graphite.rim
    }

    private var bar: some View {
        HStack(spacing: 6) {
            ForEach(Array([0xFF5F57, 0xFEBC2E, 0x28C840].enumerated()), id: \.offset) { _, hex in
                Circle()
                    .fill(lead ? Color(hex: UInt32(hex)) : Graphite.rim)
                    .frame(width: 9, height: 9)
            }
            Spacer(minLength: 0)
            if lead {
                Text(Branding.Copy.inUseShort).font(.system(size: 10.5, weight: .medium)).foregroundStyle(Graphite.soft)
            }
        }
        .padding(.horizontal, 10)
        .frame(height: Self.barHeight)
        .background(tint?.opacity(Graphite.wash + 0.1) ?? .clear)
        .background(Graphite.titleBar)
        .overlay(alignment: .bottom) { Rectangle().fill(Graphite.line).frame(height: 1) }
        .opacity(dimmed ? 0.2 : 1)
    }

    @ViewBuilder
    private func identity(in size: CGSize) -> some View {
        let short = size.height < 210 && size.width >= 220
        let side = short ? min(44, size.height * 0.45) : min(96, max(22, min(size.width, size.height) * 0.24))
        let showsName = short || (size.height >= 96 && size.width >= 84)
        let showsTitle = !window.title.isEmpty && (short ? size.height >= 70 : size.height >= 150 && size.width >= 110)
        let layout =
            short
            ? AnyLayout(HStackLayout(alignment: .center, spacing: 12))
            : AnyLayout(VStackLayout(spacing: 10))
        layout {
            if let icon {
                icon.resizable().interpolation(.high).frame(width: side, height: side)
            }
            if showsName || icon == nil {
                VStack(alignment: short ? .leading : .center, spacing: 2) {
                    Text(window.appName)
                        .font(.system(size: min(19, max(13, size.height * 0.05)), weight: .semibold))
                    if showsTitle {
                        Text(window.title).font(.system(size: 12)).foregroundStyle(Graphite.soft)
                    }
                }
                .lineLimit(1)
                .truncationMode(.middle)
            }
        }
        .padding(.horizontal, 14)
        .padding(.bottom, size.height >= 150 ? 18 : 0)
        .opacity(dimmed ? 0 : 1)
    }
}
