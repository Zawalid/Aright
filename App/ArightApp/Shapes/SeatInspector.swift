import ArightCore
import SwiftUI

/// Who sits in the selected seat, and the settings of the whole shape.
struct SeatInspector: View {
    let editor: ShapeEditor
    var appName: (String) -> String = { $0 }

    static let width: CGFloat = 236

    private enum Choice: CaseIterable {
        case inUse, next, app, kind, empty

        var title: String {
            switch self {
            case .inUse: Branding.Copy.choiceInUse
            case .next: Branding.Copy.choiceNext
            case .app: Branding.Copy.choiceApp
            case .kind: Branding.Copy.choiceKind
            case .empty: Branding.Copy.choiceEmpty
            }
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let seat = editor.selected, editor.shape.rules.indices.contains(seat) {
                who(editor.shape.rules[seat], seat: seat)
            } else {
                Text(Branding.Copy.pickASeat)
                    .foregroundStyle(Graphite.soft)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 16)
            Rectangle().fill(Graphite.line).frame(height: 1).padding(.bottom, 12)
            HStack {
                Text(Branding.Copy.inCycle)
                Spacer()
                OnOff(on: editor.shape.inCycle)
            }
            .padding(.bottom, 12)
            HStack(spacing: 8) {
                Button(Branding.Copy.duplicate) {}.buttonStyle(QuietButtonStyle())
                Button(Branding.Copy.delete) {}.buttonStyle(QuietButtonStyle())
            }
        }
        .frame(width: Self.width, alignment: .leading)
        .frame(maxHeight: .infinity, alignment: .top)
    }

    private func who(_ rule: SeatRule, seat: Int) -> some View {
        let chosen: Choice =
            switch rule {
            case .inUse: .inUse
            case .next: .next
            case .app: .app
            case .kind: .kind
            case .empty: .empty
            }
        return VStack(alignment: .leading, spacing: 2) {
            Text(Branding.Copy.seatHeading(seat + 1))
                .font(.system(size: 15, weight: .semibold))
                .padding(.bottom, 2)
            Text(Branding.Copy.whoSitsHere)
                .font(.system(size: 12))
                .foregroundStyle(Graphite.soft)
                .padding(.bottom, 8)
            ForEach(Choice.allCases, id: \.self) { choice in
                row(choice.title, on: choice == chosen)
                if choice == chosen { detail(rule).padding(.leading, 28) }
            }
        }
    }

    private func row(_ title: String, on: Bool) -> some View {
        HStack(spacing: 10) {
            Circle()
                .strokeBorder(on ? Graphite.mark : Color.white.opacity(0.3), lineWidth: on ? 5 : 1.5)
                .frame(width: 16, height: 16)
            Text(title).font(.system(size: 13, weight: on ? .semibold : .regular))
            Spacer(minLength: 0)
        }
        .frame(height: 28)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    @ViewBuilder
    private func detail(_ rule: SeatRule) -> some View {
        switch rule {
        case .app(let bundleID, let orNext): picker(appName(bundleID), orNext: orNext)
        case .kind(let kind, let orNext): picker(kind.title, orNext: orNext)
        case .inUse, .next, .empty: EmptyView()
        }
    }

    private func picker(_ value: String, orNext: Bool) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(value).lineLimit(1)
                Spacer()
                Image(systemName: "chevron.up.chevron.down").font(.system(size: 10)).foregroundStyle(Graphite.soft)
            }
            .padding(.horizontal, 10)
            .frame(height: 28)
            .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(Graphite.hover))
            Text(Branding.Copy.ifNobody).font(.system(size: 11)).foregroundStyle(Graphite.soft)
            Segments(
                options: [(true, Branding.Copy.takeNext), (false, Branding.Copy.stayEmpty)], selection: orNext
            ) { _ in }
        }
        .padding(.vertical, 4)
    }
}

/// A switch that also draws offscreen.
struct OnOff: View {
    let on: Bool

    var body: some View {
        Capsule()
            .fill(on ? Graphite.mark : Color.white.opacity(0.18))
            .frame(width: 34, height: 20)
            .overlay(alignment: on ? .trailing : .leading) { Circle().fill(.white).padding(2) }
    }
}
