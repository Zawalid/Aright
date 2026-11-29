import ArightCore
import SwiftUI

struct MenuActions {
    var arrange: () -> Void = {}
    var putBack: () -> Void = {}
    var open: () -> Void = {}
    var quit: () -> Void = {}
    var openPermission: () -> Void = {}
    var openLayout: (UUID) -> Void = { _ in }
    var draw: () -> Void = {}
    var openLayouts: () -> Void = {}
}

/// A layout as the menu lists it.
struct MenuLayout: Identifiable {
    let id: UUID
    let name: String
    /// Unit rectangles.
    let seats: [CGRect]
    var keys: [String] = []
}

/// The menu bar panel: a column of glass tiles.
struct MenuPanelView: View {
    let state: CanvasState?
    var actions = MenuActions()
    var keys = Branding.standardKeys
    var layouts: [MenuLayout] = []
    var drawKeys: [String]?

    /// A longer list is in the window.
    private static let most = 5

    var body: some View {
        VStack(spacing: 8) {
            if state?.trusted == false {
                permission
            } else {
                arrange
                current
                if !layouts.isEmpty { saved }
                putBack
                if let drawKeys { draw(drawKeys) }
            }
            HStack(spacing: 8) {
                small(Branding.Copy.open, action: actions.open)
                small(nil, symbol: "power", label: Branding.Copy.quit, action: actions.quit)
            }
        }
        .frame(width: 316)
        .font(.system(size: 13))
    }

    private var arrange: some View {
        Button(action: actions.arrange) {
            HStack(spacing: 12) {
                Image(systemName: "play.fill")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(Theme.ink)
                    .frame(width: 38, height: 38)
                    .background(Circle().fill(Theme.mark))
                Text(Branding.Copy.arrange).font(.system(size: 14, weight: .semibold))
                Spacer()
                Keycaps(keys: keys, onLit: true)
            }
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, 14)
            .frame(height: 64)
            .background(tileShape.fill(Theme.lit))
            .contentShape(tileShape)
        }
        .buttonStyle(.plain)
        .disabled(state?.seats.isEmpty != false)
        .opacity(state?.seats.isEmpty != false ? 0.55 : 1)
    }

    @ViewBuilder
    private var current: some View {
        if let map = state?.map, map.entries.indices.contains(map.current) {
            let entry = map.entries[map.current]
            HStack(spacing: 14) {
                Miniature(seats: entry.seats, size: CGSize(width: 108, height: 70))
                VStack(alignment: .leading, spacing: 2) {
                    Text(entry.title).font(.system(size: 13, weight: .semibold)).lineLimit(1)
                    Text(Branding.Copy.shape(map.current + 1, of: map.entries.count))
                        .font(.system(size: 11.5))
                        .foregroundStyle(Theme.soft)
                        .monospacedDigit()
                }
                Spacer(minLength: 0)
            }
            .padding(14)
            .foregroundStyle(Theme.text)
            .panelGlass(radius: Theme.Radius.menuTile)
        } else {
            Text(Branding.Copy.emptyDesktop)
                .foregroundStyle(Theme.soft)
                .frame(maxWidth: .infinity, minHeight: 56)
                .panelGlass(radius: Theme.Radius.menuTile)
        }
    }

    private var saved: some View {
        VStack(spacing: 2) {
            ForEach(layouts.prefix(Self.most)) { layout in
                Button {
                    actions.openLayout(layout.id)
                } label: {
                    HStack(spacing: 12) {
                        ShapeThumb(seats: layout.seats, on: false, hovered: false)
                        Text(layout.name).fontWeight(.semibold).lineLimit(1)
                        Spacer(minLength: 8)
                        if !layout.keys.isEmpty { Keycaps(keys: layout.keys) }
                    }
                    .padding(.horizontal, 10)
                    .frame(height: 38)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            if layouts.count > Self.most {
                Button(Branding.Copy.more(layouts.count - Self.most), action: actions.openLayouts)
                    .buttonStyle(.plain)
                    .foregroundStyle(Theme.soft)
                    .frame(height: 26)
            }
        }
        .foregroundStyle(Theme.text)
        .padding(6)
        .frame(maxWidth: .infinity)
        .panelGlass(radius: Theme.Radius.menuTile)
    }

    private func draw(_ keys: [String]) -> some View {
        Button(action: actions.draw) {
            HStack(spacing: 10) {
                Image(systemName: "pencil.and.outline")
                Text(Branding.Copy.drawShape).fontWeight(.semibold)
                Spacer()
                if !keys.isEmpty { Keycaps(keys: keys) }
            }
            .foregroundStyle(Theme.text)
            .padding(.horizontal, 16)
            .frame(height: 46)
            .panelGlass(radius: Theme.Radius.menuTile)
            .contentShape(tileShape)
        }
        .buttonStyle(.plain)
    }

    private var putBack: some View {
        Button(action: actions.putBack) {
            HStack(spacing: 10) {
                Image(systemName: "arrow.uturn.backward")
                Text(Branding.Copy.putBack).fontWeight(.semibold)
                Spacer()
            }
            .foregroundStyle(Theme.text)
            .padding(.horizontal, 16)
            .frame(height: 46)
            .panelGlass(radius: Theme.Radius.menuTile)
            .contentShape(tileShape)
        }
        .buttonStyle(.plain)
        .disabled(state?.canPutBack != true)
        .opacity(state?.canPutBack == true ? 1 : 0.55)
    }

    private var permission: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(Branding.Copy.permissionTitle).font(.system(size: 15, weight: .semibold))
            Text(Branding.Copy.permissionBody)
                .foregroundStyle(Theme.soft)
                .fixedSize(horizontal: false, vertical: true)
            Button(Branding.Copy.openSettings, action: actions.openPermission)
                .buttonStyle(TileButtonStyle(kind: .lit))
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .foregroundStyle(Theme.text)
        .panelGlass(radius: Theme.Radius.menuTile)
    }

    private func small(
        _ title: String?, symbol: String? = nil, label: String? = nil, action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Group {
                if let title { Text(title) } else if let symbol { Image(systemName: symbol) }
            }
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(Theme.text)
            .padding(.horizontal, 14)
            .frame(height: 30)
            .panelGlass(radius: Theme.Radius.control)
            .contentShape(RoundedRectangle(cornerRadius: Theme.Radius.control))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label ?? title ?? "")
    }

    private var tileShape: RoundedRectangle {
        RoundedRectangle(cornerRadius: Theme.Radius.menuTile, style: .continuous)
    }
}
