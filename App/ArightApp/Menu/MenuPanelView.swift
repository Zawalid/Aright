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

/// The menu bar panel: the key first, then everything else as rows.
struct MenuPanelView: View {
    let state: CanvasState?
    var actions = MenuActions()
    var keys = Branding.standardKeys
    var layouts: [MenuLayout] = []
    var drawKeys: [String]?

    /// A longer list is in the window.
    private static let most = 5

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            if state?.trusted == false {
                permission
            } else {
                arrange
                current
                if !layouts.isEmpty {
                    divider
                    saved
                }
                divider
                MenuRow(symbol: "arrow.uturn.backward", title: Branding.Copy.putBack, action: actions.putBack)
                    .disabled(state?.canPutBack != true)
                if let drawKeys {
                    MenuRow(
                        symbol: "pencil.and.outline", title: Branding.Copy.drawShape, keys: drawKeys,
                        action: actions.draw)
                }
            }
            divider
            MenuRow(symbol: "macwindow", title: Branding.Copy.open, action: actions.open)
            MenuRow(symbol: "power", title: Branding.Copy.quit, action: actions.quit)
        }
        .padding(8)
        .frame(width: 300)
        .font(.system(size: 13))
        .foregroundStyle(Graphite.text)
        .modifier(Raised(radius: 14))
    }

    private var arrange: some View {
        let empty = state?.seats.isEmpty != false
        return Button(action: actions.arrange) {
            HStack {
                Text(Branding.Copy.arrange)
                Spacer()
                Keycaps(keys: keys, onLit: true)
            }
        }
        .buttonStyle(KeyButtonStyle(wide: true))
        .disabled(empty)
        .padding(.horizontal, 2)
        .padding(.top, 4)
        .padding(.bottom, 6)
    }

    /// What the key would do now.
    @ViewBuilder
    private var current: some View {
        if let map = state?.map, map.entries.indices.contains(map.current), state?.seats.isEmpty == false {
            let entry = map.entries[map.current]
            HStack(spacing: 12) {
                ShapeThumb(seats: entry.seats, on: true, hovered: false)
                Text(entry.title).fontWeight(.semibold).lineLimit(1)
                Spacer(minLength: 8)
                Text(Branding.Copy.shape(map.current + 1, of: map.entries.count))
                    .font(.system(size: 12))
                    .foregroundStyle(Graphite.soft)
                    .monospacedDigit()
            }
            .padding(.horizontal, 8)
            .frame(height: 38)
        } else {
            Text(Branding.Copy.emptyDesktop)
                .font(.system(size: 12))
                .foregroundStyle(Graphite.soft)
                .padding(.horizontal, 8)
                .frame(height: 38)
        }
    }

    private var saved: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(Branding.Copy.menuLayouts)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(Graphite.soft)
                .padding(.horizontal, 8)
                .padding(.vertical, 2)
            ForEach(layouts.prefix(Self.most)) { layout in
                MenuRow(seats: layout.seats, title: layout.name, keys: layout.keys) {
                    actions.openLayout(layout.id)
                }
            }
            if layouts.count > Self.most {
                MenuRow(symbol: "ellipsis", title: Branding.Copy.more(layouts.count - Self.most)) {
                    actions.openLayouts()
                }
            }
        }
    }

    private var permission: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(Branding.Copy.permissionTitle).font(.system(size: 15, weight: .semibold))
            Text(Branding.Copy.permissionBody)
                .foregroundStyle(Graphite.soft)
                .fixedSize(horizontal: false, vertical: true)
            Button(Branding.Copy.openSettings, action: actions.openPermission)
                .buttonStyle(AccentButtonStyle())
                .padding(.top, 4)
        }
        .padding(8)
    }

    private var divider: some View {
        Rectangle().fill(Graphite.line).frame(height: 1).padding(.horizontal, 8).padding(.vertical, 4)
    }
}

/// One line of the panel, lit while the pointer is on it.
private struct MenuRow: View {
    var symbol: String?
    /// A shape in place of the symbol.
    var seats: [CGRect]?
    let title: String
    var keys: [String] = []
    let action: () -> Void

    @Environment(\.isEnabled) private var enabled
    @State private var hovered = false

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 7, style: .continuous)
        Button(action: action) {
            HStack(spacing: 12) {
                Group {
                    if let seats {
                        ShapeThumb(seats: seats, on: false, hovered: hovered)
                    } else if let symbol {
                        Image(systemName: symbol).foregroundStyle(Graphite.soft)
                    }
                }
                .frame(width: 44)
                Text(title).lineLimit(1)
                Spacer(minLength: 8)
                if !keys.isEmpty { Keycaps(keys: keys) }
            }
            .padding(.horizontal, 8)
            .frame(height: seats == nil ? 30 : 38)
            .background(shape.fill(hovered && enabled ? Graphite.chosen : .clear))
            .contentShape(shape)
            .opacity(enabled ? 1 : 0.4)
        }
        .buttonStyle(.plain)
        .onHover { hovered = $0 }
    }
}
