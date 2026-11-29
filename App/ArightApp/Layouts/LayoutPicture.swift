import ArightCore
import SwiftUI

/// A layout as its screen will look: every seat with its app.
struct LayoutPicture: View {
    let layout: Layout
    let icons: any IconProviding
    let appName: (String) -> String
    /// Names under the icons, for the large picture.
    var named = false
    var chosen: Int?
    var choose: ((Int) -> Void)?

    var body: some View {
        let frame = RoundedRectangle(cornerRadius: 10, style: .continuous)
        GeometryReader { proxy in
            ForEach(Array(layout.partition.seats.enumerated()), id: \.offset) { index, seat in
                box(index)
                    .padding(named ? 4 : 3)
                    .frame(width: seat.width * proxy.size.width, height: seat.height * proxy.size.height)
                    .offset(x: seat.minX * proxy.size.width, y: seat.minY * proxy.size.height)
            }
        }
        .padding(named ? 6 : 5)
        .background {
            if named { Wallpaper().clipShape(frame) } else { frame.fill(Graphite.desk) }
        }
        .overlay(frame.strokeBorder(Graphite.rim))
    }

    private func app(_ index: Int) -> String? {
        layout.seats.indices.contains(index) ? layout.seats[index] : nil
    }

    @ViewBuilder
    private func box(_ index: Int) -> some View {
        let face = face(index)
        if let choose {
            Button {
                choose(index)
            } label: {
                face
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Branding.Copy.box(index + 1, app(index).map(appName) ?? Branding.Copy.emptySeat))
        } else {
            face
        }
    }

    private func face(_ index: Int) -> some View {
        let bundleID = app(index)
        let shape = RoundedRectangle(cornerRadius: named ? WindowTile.radius : 5, style: .continuous)
        let on = chosen == index
        return GeometryReader { proxy in
            let size = proxy.size
            let side =
                named
                ? min(56, max(22, min(size.width, size.height) * 0.3)) : min(30, size.height * 0.6)
            VStack(spacing: size.height < 130 ? 4 : 8) {
                if let bundleID {
                    Group {
                        if let icon = icons.icon(for: bundleID) {
                            icon.resizable().interpolation(.high)
                        } else {
                            Image(systemName: "app.dashed").resizable().foregroundStyle(Graphite.soft)
                        }
                    }
                    .frame(width: side, height: side)
                }
                if named, size.height >= 64 {
                    Text(bundleID.map(appName) ?? Branding.Copy.emptySeat)
                        .font(.system(size: size.width < 180 ? 12 : 15, weight: .semibold))
                        .foregroundStyle(bundleID == nil ? Graphite.soft : Graphite.text)
                        .lineLimit(1)
                }
            }
            .padding(.horizontal, 6)
            .frame(width: size.width, height: size.height)
        }
        .background(shape.fill(bundleID.flatMap(icons.tint)?.opacity(Graphite.wash) ?? .clear))
        .background(shape.fill(bundleID == nil ? Graphite.panel.opacity(0.7) : Graphite.window))
        .overlay(
            shape.strokeBorder(
                on ? Graphite.markLine : Graphite.rim,
                style: StrokeStyle(lineWidth: on ? 2 : 1.5, dash: bundleID == nil && !on ? [5, 4] : []))
        )
        .contentShape(shape)
    }
}

extension OpenItem {
    var symbol: String {
        switch self {
        case .app: "macwindow"
        case .folder: "folder"
        case .file: "doc"
        case .web: "globe"
        case .command: "terminal"
        }
    }
}
