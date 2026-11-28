import ArightCore
import SwiftUI

/// One seat of a shape being edited: its number, and who sits there.
struct SeatPicture: View {
    let number: Int
    let rule: SeatRule
    let icons: any IconProviding
    var appName: (String) -> String = { $0 }
    var selected = false
    var refused = false

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: WindowTile.radius, style: .continuous)
        GeometryReader { proxy in
            let roomy = proxy.size.height >= 110 && proxy.size.width >= 110
            ZStack(alignment: .topLeading) {
                VStack(spacing: 8) {
                    if roomy { mark.frame(width: 44, height: 44) }
                    Text(Branding.Copy.who(rule, appName: appName))
                        .font(.system(size: roomy ? 14 : 11, weight: .semibold))
                    if roomy, let fallback = Branding.Copy.fallback(rule) {
                        Text(fallback).font(.system(size: 11)).foregroundStyle(Graphite.soft)
                    }
                }
                .lineLimit(1)
                .padding(.horizontal, 8)
                .frame(width: proxy.size.width, height: proxy.size.height)
                Text("\(number)")
                    .font(.system(size: 11, weight: .bold))
                    .monospacedDigit()
                    .foregroundStyle(rule == .inUse ? Graphite.ink : Graphite.text)
                    .frame(width: 22, height: 22)
                    .background(Circle().fill(rule == .inUse ? Graphite.mark : Graphite.chosen))
                    .padding(8)
            }
        }
        .background(shape.fill(rule == .empty ? Color.white.opacity(0.02) : Graphite.window))
        .overlay(
            shape.strokeBorder(
                refused ? Color(hex: 0xFF6B5E) : (selected ? Graphite.text : Graphite.rim),
                style: StrokeStyle(
                    lineWidth: selected || refused ? 2 : 1, dash: rule == .empty || refused ? [6, 5] : []))
        )
        .contentShape(shape)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Branding.Copy.seat(number, Branding.Copy.who(rule, appName: appName)))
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
        case .inUse: symbol("cursorarrow.rays", color: Graphite.mark)
        case .next: symbol("macwindow")
        case .empty: symbol("minus")
        case .kind(let kind, _): symbol(kind.symbol)
        }
    }

    private func symbol(_ name: String, color: Color = Graphite.soft) -> some View {
        Image(systemName: name).font(.system(size: 28, weight: .light)).foregroundStyle(color)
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
