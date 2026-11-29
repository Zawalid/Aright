import ArightCore
import SwiftUI

/// What is shown over the real screen while the shortcut is held: where each window would go, and what the keys do.
/// It fills the screen's usable area.
struct AimOverlayView: View {
    let aim: AimView
    let icons: any IconProviding
    /// With VoiceOver on, Return applies instead of letting go.
    var confirms = false

    /// Close to the key bar's size, to place it clear of the names.
    private static let barSize = CGSize(width: 520, height: 150)

    var body: some View {
        ZStack(alignment: .topLeading) {
            // Enough to push the real windows back, so the outlines are what is read.
            Color.black.opacity(0.5)
            ForEach(aim.ghosts, id: \.number) { ghost in
                outline(ghost)
            }
            bar.position(
                x: aim.screen.usable.width / 2, y: aim.barCentre(height: Self.barSize.height, width: Self.barSize.width)
            )
        }
        .font(.system(size: 13))
        .foregroundStyle(Graphite.text)
        .environment(\.colorScheme, .dark)
    }

    private func outline(_ ghost: AimGhost) -> some View {
        let frame = ghost.frame.offsetBy(dx: -aim.screen.usable.minX, dy: -aim.screen.usable.minY)
        let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        let roomy = frame.height >= 200 && frame.width >= 200
        return ZStack(alignment: .topLeading) {
            identity(ghost, in: frame.size, roomy: roomy)
                .frame(width: max(frame.width, 1), height: max(frame.height, 1))
            Text("\(ghost.number)")
                .font(.system(size: 17, weight: .bold))
                .monospacedDigit()
                .foregroundStyle(ghost.isLead ? Graphite.ink : Graphite.text)
                .frame(width: 34, height: 34)
                .background(Circle().fill(ghost.isLead ? Graphite.mark : Graphite.card))
                .padding(12)
        }
        .frame(width: max(frame.width, 1), height: max(frame.height, 1))
        .background(shape.fill(ghost.isLead ? Graphite.mark.opacity(0.14) : Graphite.desk.opacity(0.5)))
        .overlay(
            shape.strokeBorder(
                ghost.isLead ? Graphite.mark : Color.white.opacity(0.75),
                style: StrokeStyle(lineWidth: ghost.isLead ? 3 : 2, dash: [9, 7]))
        )
        .offset(x: frame.minX, y: frame.minY)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Branding.Copy.box(ghost.number, Branding.Copy.window(ghost.window)))
    }

    /// Who goes here, on its own solid card: whatever lies behind, it can be read.
    private func identity(_ ghost: AimGhost, in size: CGSize, roomy: Bool) -> some View {
        VStack(spacing: 8) {
            icons.icon(for: ghost.window.bundleID)?
                .resizable().interpolation(.high)
                .frame(width: roomy ? 64 : 32, height: roomy ? 64 : 32)
            if size.height >= 120 {
                Text(ghost.window.appName).font(.system(size: roomy ? 18 : 13, weight: .semibold))
            }
            if roomy, !ghost.window.title.isEmpty {
                Text(ghost.window.title).foregroundStyle(Graphite.soft)
            }
        }
        .lineLimit(1)
        .padding(.horizontal, roomy ? 22 : 10)
        .padding(.vertical, roomy ? 18 : 8)
        .frame(minWidth: roomy ? 180 : nil)
        .modifier(Raised(radius: 14))
        .frame(maxWidth: max(size.width - 24, 1))
    }

    /// The shapes, then the keys.
    private var bar: some View {
        let map = aim.map
        let shown = MapWindow.visible(count: map.entries.count, current: map.current, limit: 7)
        let current = map.entries.indices.contains(map.current) ? map.entries[map.current].title : ""
        return VStack(spacing: 10) {
            HStack(spacing: 4) {
                ForEach(shown, id: \.self) { index in
                    let on = index == map.current
                    ShapeThumb(seats: map.entries[index].seats, on: on, hovered: false)
                        .frame(width: 60, height: 42)
                        .background(
                            RoundedRectangle(cornerRadius: 6, style: .continuous).fill(on ? Graphite.chosen : .clear))
                }
            }
            HStack(spacing: 8) {
                Text(Branding.Copy.aimTitle(current, map.current + 1, of: map.entries.count))
                    .font(.system(size: 15, weight: .semibold))
                if map.groups > 1 {
                    Text(Branding.Copy.group(map.group, of: map.groups)).foregroundStyle(Graphite.soft)
                }
            }
            HStack(spacing: 18) {
                hint(["←", "→"], Branding.Copy.aimShape)
                if aim.ghosts.count > 1 {
                    hint([Branding.Copy.aimNumbers(aim.ghosts.count)], Branding.Copy.aimBig)
                }
                hint(["esc"], Branding.Copy.aimCancel)
                if confirms {
                    hint(["return"], Branding.Copy.aimConfirm)
                } else {
                    Text(Branding.Copy.aimRelease).foregroundStyle(Graphite.mark).fontWeight(.semibold)
                }
            }
        }
        .lineLimit(1)
        .padding(.horizontal, 22)
        .padding(.vertical, 14)
        .modifier(Raised(radius: 16))
        .fixedSize()
    }

    private func hint(_ keys: [String], _ meaning: String) -> some View {
        HStack(spacing: 6) {
            ForEach(keys, id: \.self) { key in
                Text(key)
                    .font(.system(size: 12, weight: .semibold))
                    .padding(.horizontal, 7)
                    .frame(minWidth: 24, minHeight: 22)
                    .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(Graphite.chosen))
            }
            Text(meaning).foregroundStyle(Graphite.soft)
        }
        .fixedSize()
    }
}
