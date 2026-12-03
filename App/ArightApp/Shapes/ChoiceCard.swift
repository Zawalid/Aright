import ArightCore
import SwiftUI

/// "What goes here?", opened on the box itself over the screen, or set into the page's right column.
struct ChoiceCard: View {
    let rule: SeatRule
    let apps: [SeatApp]
    let icons: any IconProviding
    let appName: (String) -> String
    let choose: (SeatRule) -> Void
    var close: () -> Void = {}
    /// The box's number when the choices sit in the right column.
    var box: Int?

    static let width: CGFloat = 300

    /// Close to the card's height, to keep it inside the picture.
    static func height(for rule: SeatRule) -> CGFloat {
        switch rule {
        case .inUse: 150
        case .app, .kind, .opening: 380
        case .next, .empty: 346
        }
    }

    /// The open apps, and the one already asked for even when it is closed.
    private var offered: [SeatApp] {
        guard case .app(let bundleID, _) = rule, !apps.contains(where: { $0.bundleID == bundleID }) else {
            return Array(apps.prefix(10))
        }
        return [SeatApp(bundleID: bundleID, name: appName(bundleID))] + apps.prefix(9)
    }

    private var orNext: Bool {
        switch rule {
        case .app(_, let orNext), .kind(_, let orNext): orNext
        case .inUse, .next, .empty, .opening: true
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(box.map(Branding.Copy.whatGoesInBox) ?? Branding.Copy.whatGoesHere)
                    .font(.system(size: box == nil ? 13 : 12.5, weight: box == nil ? .semibold : .bold))
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Button(action: close) { Image(systemName: "xmark").font(.system(size: 11, weight: .bold)) }
                    .buttonStyle(.touch(.halo))
                    .foregroundStyle(Graphite.soft)
                    .accessibilityLabel(Branding.Copy.close)
            }
            .padding(.horizontal, 6)
            .padding(.bottom, 4)
            row(.inUse, symbol: "star", title: Branding.Copy.choiceInUse)
            if rule == .inUse {
                note(Branding.Copy.moveCurrentWindow)
            } else {
                row(.next, symbol: "macwindow", title: Branding.Copy.choiceNext)
                if !offered.isEmpty {
                    note(Branding.Copy.choiceApp)
                    appGrid
                }
                note(Branding.Copy.choiceKind)
                kinds
                if hasFallback { fallback }
                row(.empty, symbol: "minus", title: Branding.Copy.choiceEmpty)
            }
        }
        .foregroundStyle(Graphite.text)
        .padding(10)
        .frame(width: box == nil ? Self.width : Graphite.sideCard)
        .modifier(Floating(on: box == nil))
    }

    private var hasFallback: Bool {
        switch rule {
        case .app, .kind: true
        case .inUse, .next, .empty, .opening: false
        }
    }

    private func note(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 11))
            .foregroundStyle(Graphite.soft)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 6)
            .padding(.top, 6)
    }

    private func row(_ choice: SeatRule, symbol: String, title: String) -> some View {
        let on = choice == rule
        let shape = RoundedRectangle(cornerRadius: 8, style: .continuous)
        return Button {
            choose(choice)
        } label: {
            HStack(spacing: 10) {
                Image(systemName: symbol).frame(width: 18)
                Text(title).font(.system(size: 13, weight: on ? .semibold : .regular))
                Spacer()
                if on { Image(systemName: "checkmark").foregroundStyle(Graphite.markText) }
            }
            .padding(.horizontal, 8)
            .frame(height: 34)
            .background(shape.fill(on ? Graphite.chosen : .clear))
            .contentShape(shape)
        }
        .buttonStyle(.touch(.wash(8)))
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private var appGrid: some View {
        let rows = stride(from: 0, to: offered.count, by: 5).map { Array(offered.dropFirst($0).prefix(5)) }
        return VStack(alignment: .leading, spacing: 4) {
            ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                HStack(spacing: 4) {
                    ForEach(row) { app in
                        appButton(app)
                    }
                }
            }
        }
    }

    private func appButton(_ app: SeatApp) -> some View {
        let on = if case .app(app.bundleID, _) = rule { true } else { false }
        let shape = RoundedRectangle(cornerRadius: 9, style: .continuous)
        return Button {
            choose(.app(app.bundleID, orNext: orNext))
        } label: {
            Group {
                if let icon = icons.icon(for: app.bundleID) {
                    icon.resizable().interpolation(.high)
                } else {
                    Image(systemName: "app.dashed").resizable()
                }
            }
            .frame(width: 32, height: 32)
            .frame(width: box == nil ? 52 : 48, height: 44)
            .background(shape.fill(on ? Graphite.chosen : .clear))
            .overlay(shape.strokeBorder(on ? Graphite.markLine : .clear, lineWidth: 1.5))
            .contentShape(shape)
        }
        .buttonStyle(.touch(.wash(9)))
        .help(app.name)
        .accessibilityLabel(app.name)
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private var kinds: some View {
        let all = AppKind.allCases
        let rows = [Array(all.prefix(3)), Array(all.dropFirst(3))]
        return VStack(alignment: .leading, spacing: 4) {
            ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                HStack(spacing: 4) {
                    ForEach(row, id: \.self) { kind in
                        let on = if case .kind(kind, _) = rule { true } else { false }
                        let shape = RoundedRectangle(cornerRadius: 7, style: .continuous)
                        Button {
                            choose(.kind(kind, orNext: orNext))
                        } label: {
                            Text(kind.title)
                                .font(.system(size: 12))
                                .padding(.horizontal, 10)
                                .frame(height: 28)
                                .background(shape.fill(on ? Graphite.chosen : Graphite.hover))
                                .overlay(shape.strokeBorder(on ? Graphite.markLine : .clear, lineWidth: 1.5))
                                .contentShape(shape)
                        }
                        .buttonStyle(.touch(.wash(7)))
                        .accessibilityAddTraits(on ? .isSelected : [])
                    }
                }
            }
        }
    }

    private var fallback: some View {
        Button {
            switch rule {
            case .app(let bundleID, let on): choose(.app(bundleID, orNext: !on))
            case .kind(let kind, let on): choose(.kind(kind, orNext: !on))
            case .inUse, .next, .empty, .opening: break
            }
        } label: {
            HStack(spacing: 9) {
                OnOff(on: orNext)
                Text(Branding.Copy.elseAnyWindow).font(.system(size: 12))
                Spacer()
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 6)
            .contentShape(Rectangle())
        }
        .buttonStyle(.touch(.wash(10)))
        .accessibilityAddTraits(orNext ? .isSelected : [])
    }
}

private struct Floating: ViewModifier {
    let on: Bool

    func body(content: Content) -> some View {
        if on { content.modifier(Raised(radius: 18)) } else { content.glassCard() }
    }
}

/// A switch that also draws offscreen.
struct OnOff: View {
    let on: Bool
    var small = false

    @Environment(\.accessibilityReduceMotion) private var reduced

    var body: some View {
        let width: CGFloat = small ? 28 : 34
        let height: CGFloat = small ? 17 : 20
        Capsule()
            .fill(on ? Graphite.mark : Graphite.rim)
            .frame(width: width, height: height)
            .overlay(alignment: .leading) {
                Circle().fill(.white)
                    .shadow(color: .black.opacity(0.25), radius: 1, y: 0.5)
                    .padding(2)
                    .frame(width: height, height: height)
                    .offset(x: on ? width - height : 0)
            }
            .animation(Motion.snap(reduced), value: on)
    }
}
