import ArightCore
import SwiftUI

/// Where a new shape starts: the nearest ready made one, or the windows as they are.
struct ShapePicker: View {
    let state: ShapesScreen
    let icons: any IconProviding
    let actions: ShapesActions

    private static let columns = 4

    private struct Card: Identifiable {
        let id: Int
        let title: String
        let detail: String
        let shape: UserShape?
        let choose: () -> Void
    }

    private var orientation: Orientation {
        state.screen.map { Orientation(area: $0.usable) } ?? .landscape
    }

    private var cards: [Card] {
        let now = Card(
            id: 0, title: Branding.Copy.windowsNow,
            detail: state.captured == nil ? Branding.Copy.cannotUse(state.captureProblem) : Branding.Copy.copied,
            shape: state.captured, choose: actions.createFromWindows)
        // Turned on its side, "main on top" is no longer on top, and "main and side" already covers it.
        let templates = ShapeTemplate.allCases.filter { orientation == .landscape || $0 != .mainOnTop }
        let ready = templates.enumerated().map { index, template in
            Card(
                id: index + 1, title: template.title, detail: template.detail,
                shape: template.shape(name: template.title, orientation: orientation),
                choose: { actions.create(template) })
        }
        return [now] + ready
    }

    var body: some View {
        let all = cards
        let rows = stride(from: 0, to: all.count, by: Self.columns).map {
            Array(all.dropFirst($0).prefix(Self.columns))
        }
        VStack(alignment: .leading, spacing: 18) {
            Text(Branding.Copy.pickClosest).font(.system(size: 14)).foregroundStyle(Graphite.soft)
            ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                HStack(alignment: .top, spacing: 18) {
                    ForEach(row) { card in
                        PickerCard(
                            title: card.title, detail: card.detail, shape: card.shape, icons: icons,
                            aspect: state.screen.map { $0.frame.width / max($0.frame.height, 1) } ?? 1.55,
                            choose: card.choose)
                    }
                }
            }
            Button(Branding.Copy.drawOnScreen, action: actions.drawOnScreen)
                .buttonStyle(QuietButtonStyle(height: 32))
                .padding(.top, 6)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 40)
        .padding(.top, 8)
    }
}

private struct PickerCard: View {
    let title: String
    let detail: String
    /// Nil when this start cannot be used now.
    let shape: UserShape?
    let icons: any IconProviding
    let aspect: CGFloat
    let choose: () -> Void

    @State private var hovered = false

    var body: some View {
        Button(action: choose) {
            VStack(alignment: .leading, spacing: 3) {
                picture
                    .aspectRatio(max(aspect, 0.8), contentMode: .fit)
                    .padding(.bottom, 6)
                Text(title).font(.system(size: 13, weight: .semibold))
                Text(detail).font(.system(size: 12)).foregroundStyle(Graphite.soft)
            }
            .lineLimit(1)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(shape == nil)
        .opacity(shape == nil ? 0.5 : 1)
        .onHover { hovered = $0 }
        .help(detail)
    }

    private var picture: some View {
        let frame = RoundedRectangle(cornerRadius: 10, style: .continuous)
        return GeometryReader { proxy in
            if let shape {
                ForEach(Array(shape.partition.seats.enumerated()), id: \.offset) { index, seat in
                    box(shape.rules[index])
                        .padding(3)
                        .frame(width: seat.width * proxy.size.width, height: seat.height * proxy.size.height)
                        .offset(x: seat.minX * proxy.size.width, y: seat.minY * proxy.size.height)
                }
            }
        }
        .padding(5)
        .background(frame.fill(Graphite.desk))
        .overlay(frame.strokeBorder(hovered && shape != nil ? Graphite.mark : Graphite.line, lineWidth: 1.5))
    }

    private func box(_ rule: SeatRule) -> some View {
        let shape = RoundedRectangle(cornerRadius: 5, style: .continuous)
        return shape.fill(Graphite.window)
            .overlay(shape.strokeBorder(rule == .inUse ? Graphite.mark : Graphite.rim, lineWidth: 1.5))
            .overlay {
                if case .app(let bundleID, _) = rule, let icon = icons.icon(for: bundleID) {
                    icon.resizable().scaledToFit().frame(maxWidth: 28, maxHeight: 28).padding(3)
                }
            }
    }
}
