import ArightCore
import SwiftUI

/// Who sits in the selected seat, and the settings of the whole shape.
struct SeatInspector: View {
    let editor: ShapeEditor
    var apps: [SeatApp] = []
    var appName: (String) -> String = { $0 }
    var actions = ShapesActions()
    var askToDelete: () -> Void = {}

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
                Button {
                    actions.setInCycle(!editor.shape.inCycle)
                } label: {
                    OnOff(on: editor.shape.inCycle)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Branding.Copy.inCycle)
                .accessibilityAddTraits(editor.shape.inCycle ? .isSelected : [])
            }
            .padding(.bottom, 12)
            HStack(spacing: 8) {
                Button(Branding.Copy.duplicate, action: actions.duplicate).buttonStyle(QuietButtonStyle())
                Button(Branding.Copy.delete, action: askToDelete).buttonStyle(QuietButtonStyle())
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
                Button {
                    guard choice != chosen, let next = starting(choice) else { return }
                    actions.edit { editor in
                        editor.setRule(next, for: seat)
                        return nil
                    }
                } label: {
                    row(choice.title, on: choice == chosen)
                }
                .buttonStyle(.plain)
                // The seat in use moves only by choosing it for another seat.
                .disabled(chosen == .inUse && choice != .inUse)
                .opacity(chosen == .inUse && choice != .inUse ? 0.4 : 1)
                if choice == chosen { detail(rule, seat: seat).padding(.leading, 28) }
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
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    /// What a seat asks for when a choice is first picked. Nil when there is no app to ask for.
    private func starting(_ choice: Choice) -> SeatRule? {
        switch choice {
        case .inUse: .inUse
        case .next: .next
        case .empty: .empty
        case .app: apps.first.map { .app($0.bundleID, orNext: true) }
        case .kind: .kind(.browser, orNext: true)
        }
    }

    @ViewBuilder
    private func detail(_ rule: SeatRule, seat: Int) -> some View {
        let set = { (rule: SeatRule) in
            actions.edit { editor in
                editor.setRule(rule, for: seat)
                return nil
            }
        }
        switch rule {
        case .app(let bundleID, let orNext):
            picker(
                appName(bundleID), orNext: orNext, fallback: { set(.app(bundleID, orNext: $0)) },
                items: {
                    ForEach(apps) { app in
                        Button(app.name) { set(.app(app.bundleID, orNext: orNext)) }
                    }
                })
        case .kind(let kind, let orNext):
            picker(
                kind.title, orNext: orNext, fallback: { set(.kind(kind, orNext: $0)) },
                items: {
                    ForEach(AppKind.allCases, id: \.self) { other in
                        Button(other.title) { set(.kind(other, orNext: orNext)) }
                    }
                })
        case .inUse, .next, .empty: EmptyView()
        }
    }

    private func picker(
        _ value: String, orNext: Bool, fallback: @escaping (Bool) -> Void, @ViewBuilder items: @escaping () -> some View
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            GlassMenu(items: items) {
                HStack {
                    Text(value).lineLimit(1)
                    Spacer()
                    Image(systemName: "chevron.up.chevron.down").font(.system(size: 10))
                        .foregroundStyle(Graphite.soft)
                }
                .padding(.horizontal, 10)
                .frame(width: Self.width - 28, height: 28)
                .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(Graphite.hover))
                .contentShape(Rectangle())
            }
            Text(Branding.Copy.ifNobody).font(.system(size: 11)).foregroundStyle(Graphite.soft)
            Segments(
                options: [(true, Branding.Copy.takeNext), (false, Branding.Copy.stayEmpty)], selection: orNext,
                choose: fallback)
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
