import ArightCore
import SwiftUI

/// One box of a shape: what goes in it, said large.
struct SeatPicture: View {
    let rule: SeatRule
    let icons: any IconProviding
    let appName: (String) -> String
    var selected = false
    var hovered = false

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: WindowTile.radius, style: .continuous)
        GeometryReader { proxy in
            let size = proxy.size
            let low = size.height < 170 && size.width >= 240
            let layout =
                low ? AnyLayout(HStackLayout(spacing: 12)) : AnyLayout(VStackLayout(spacing: 8))
            let side = min(56, max(20, min(size.width, size.height) * (low ? 0.4 : 0.22)))
            layout {
                if size.height >= 56 { mark.frame(width: side, height: side) }
                VStack(alignment: low ? .leading : .center, spacing: 2) {
                    Text(Branding.Copy.who(rule, appName: appName))
                        .font(.system(size: size.width < 180 ? 12 : 15, weight: .semibold))
                    if size.width >= 150, low || size.height >= 150 {
                        Text(Branding.Copy.detail(rule)).font(.system(size: 12)).foregroundStyle(Graphite.soft)
                    }
                    if size.height >= 190, size.width >= 150 {
                        Text(Branding.Copy.clickToChange)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(Graphite.markText)
                            .padding(.top, 4)
                            .opacity(hovered ? 1 : 0)
                    }
                }
                .lineLimit(1)
            }
            .padding(.horizontal, 8)
            .frame(width: size.width, height: size.height)
        }
        .background(shape.fill(rule == .empty ? Graphite.panel.opacity(0.7) : Graphite.window.opacity(0.9)))
        .overlay(
            shape.strokeBorder(
                border, style: StrokeStyle(lineWidth: selected ? 2 : 1.5, dash: rule == .empty ? [6, 5] : []))
        )
        .contentShape(shape)
    }

    private var border: Color {
        if selected { return Graphite.text }
        if rule == .inUse { return Graphite.markLine }
        return hovered ? Graphite.soft : Graphite.rim
    }

    @ViewBuilder
    private var mark: some View {
        switch rule {
        case .app(let bundleID, _):
            if let icon = icons.icon(for: bundleID) {
                icon.resizable().interpolation(.high)
            } else {
                symbol("app.dashed")
            }
        case .inUse: symbol("star", color: Graphite.markText)
        case .next: symbol("macwindow")
        case .empty: symbol("minus")
        case .kind(let kind, _): symbol(kind.symbol)
        }
    }

    private func symbol(_ name: String, color: Color = Graphite.soft) -> some View {
        Image(systemName: name).resizable().scaledToFit().fontWeight(.light).foregroundStyle(color).padding(6)
    }
}

extension AppKind {
    var symbol: String {
        switch self {
        case .browser: "globe"
        case .editor: "chevron.left.forwardslash.chevron.right"
        case .aiChat: "bubble.left.and.text.bubble.right"
        case .terminal: "terminal"
        case .filesAndNotes: "folder"
        }
    }
}
