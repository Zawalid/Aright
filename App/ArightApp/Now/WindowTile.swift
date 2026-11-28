import ArightCore
import SwiftUI

/// One window on the desk: a calm surface tinted from its app's icon, with who it is in the middle. Nothing is
/// captured from the screen. As the tile shrinks it drops the title, then the name, and keeps the icon.
struct WindowTile: View {
    let window: ManagedWindow
    let icon: Image?
    let tint: IconTint.Color
    var lead = false
    var selected = false
    /// Steps back so that outlines drawn over it can be read.
    var dimmed = false

    static let radius: CGFloat = 11

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Self.radius, style: .continuous)
        GeometryReader { proxy in
            VStack(spacing: 0) {
                bar(proxy.size)
                identity(in: proxy.size)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .opacity(dimmed ? 0 : 1)
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
        .background(
            shape.fill(
                LinearGradient(
                    colors: [blend(0.25, over: (31, 33, 39)), blend(0.09, over: (27, 29, 34))], startPoint: .top,
                    endPoint: .bottom))
        )
        .overlay(shape.fill(Graphite.well.opacity(dimmed ? 0.82 : 0)))
        .clipShape(shape)
        .overlay(border(shape))
        .shadow(color: .black.opacity(0.4), radius: 14, y: 9)
        .contentShape(shape)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Branding.Copy.tile(window, lead: lead))
    }

    private func border(_ shape: RoundedRectangle) -> some View {
        let color = selected ? Graphite.text : (lead ? Graphite.mark : blend(0.3, over: (62, 64, 70)))
        return shape.strokeBorder(color.opacity(dimmed ? 0.3 : 1), lineWidth: selected || lead ? 2 : 1)
    }

    private func blend(_ amount: Double, over base: (Double, Double, Double)) -> Color {
        let mix = { (own: Double, under: Double) in own * amount + under / 255 * (1 - amount) }
        return Color(red: mix(tint.red, base.0), green: mix(tint.green, base.1), blue: mix(tint.blue, base.2))
    }

    @ViewBuilder
    private func bar(_ size: CGSize) -> some View {
        if size.height >= 64, size.width >= 64 {
            HStack(spacing: 6) {
                ForEach(Array([0xFF5F57, 0xFEBC2E, 0x28C840].enumerated()), id: \.offset) { _, hex in
                    Circle()
                        .fill(lead ? Color(hex: UInt32(hex)) : Color.white.opacity(0.17))
                        .frame(width: 9, height: 9)
                }
                Spacer(minLength: 0)
                if lead, size.width >= 130 {
                    Text(Branding.Copy.inUseShort)
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(Graphite.ink)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(RoundedRectangle(cornerRadius: 5, style: .continuous).fill(Graphite.mark))
                        .opacity(dimmed ? 0 : 1)
                }
            }
            .padding(.horizontal, 12)
            .frame(height: 30)
        }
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
            : AnyLayout(VStackLayout(spacing: 8))
        layout {
            if let icon {
                icon.resizable().interpolation(.high).frame(width: side, height: side)
                    .shadow(color: .black.opacity(0.25), radius: 6, y: 4)
            }
            if showsName || icon == nil {
                VStack(alignment: short ? .leading : .center, spacing: 2) {
                    Text(window.appName)
                        .font(.system(size: min(19, max(13, size.height * 0.05)), weight: .semibold))
                    if showsTitle {
                        Text(window.title).font(.system(size: 12)).foregroundStyle(Graphite.text.opacity(0.6))
                    }
                }
                .lineLimit(1)
                .truncationMode(.middle)
            }
        }
        .padding(.horizontal, 14)
        .padding(.bottom, size.height >= 150 ? 22 : 4)
    }
}
