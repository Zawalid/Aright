import ArightCore
import SwiftUI

/// Where a new shape starts: the nearest ready made one, or the windows as they are.
struct ShapePicker: View {
    let state: ShapesScreen
    let icons: any IconProviding
    let actions: ShapesActions

    private static let columns = 5

    @State private var across = 3
    @State private var down = 2

    private struct Card {
        let id: Int
        let title: String
        let detail: String
        let shape: UserShape?
        let choose: () -> Void
    }

    private var cards: [Card] {
        let orientation = state.orientation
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
        let recipes = ShapeRecipe.allCases.enumerated().map { index, recipe in
            Card(
                id: templates.count + index + 1, title: recipe.title, detail: recipe.detail,
                shape: recipe.shape(name: recipe.title, orientation: orientation),
                choose: { actions.createRecipe(recipe) })
        }
        return [now] + ready + recipes
    }

    private var aspect: CGFloat {
        state.screen.map { $0.frame.width / max($0.frame.height, 1) } ?? 1.55
    }

    var body: some View {
        let all = cards
        // One place is left for the grid, which follows the last card.
        let rows = stride(from: 0, to: all.count + 1, by: Self.columns).map { start in
            (start..<start + Self.columns).map { $0 }
        }
        VStack(alignment: .leading, spacing: 14) {
            ForEach(rows, id: \.self) { row in
                HStack(alignment: .top, spacing: 14) {
                    ForEach(row, id: \.self) { place in
                        if place < all.count {
                            let card = all[place]
                            PickerCard(
                                title: card.title, detail: card.detail, shape: card.shape, icons: icons,
                                aspect: aspect, choose: card.choose)
                        } else if place == all.count {
                            grid
                        } else {
                            Color.clear.frame(maxWidth: .infinity, maxHeight: 1)
                        }
                    }
                }
            }
            HStack(spacing: 8) {
                Button(Branding.Copy.drawOnScreen, action: actions.drawOnScreen)
                Button(Branding.Copy.importShapes, action: actions.importShapes)
                if !state.shapes.isEmpty {
                    Button(Branding.Copy.exportAll) { actions.exportShape(nil) }
                }
            }
            .buttonStyle(QuietButtonStyle(height: 32))
            .padding(.top, 4)
            Spacer(minLength: 0)
        }
        .padding(18)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .glassCard()
    }

    /// Equal boxes, as many across and down as asked for.
    private var grid: some View {
        let shape = Partition.grid(columns: across, rows: down).map { partition in
            UserShape(
                id: UUID(), name: "", partition: partition,
                rules: partition.seats.indices.map { $0 == 0 ? .inUse : .next }, inCycle: true,
                orientation: state.orientation)
        }
        return VStack(alignment: .leading, spacing: 3) {
            PickerCard(
                title: Branding.Copy.gridTitle(across, down), detail: nil, shape: shape, icons: icons, aspect: aspect
            ) { actions.createGrid(across, down) }
            HStack(spacing: 4) {
                count($across, other: down, Branding.Copy.gridAcross)
                Text("x").font(.system(size: 11)).foregroundStyle(Graphite.soft)
                count($down, other: across, Branding.Copy.gridDown)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func count(_ value: Binding<Int>, other: Int, _ what: String) -> some View {
        HStack(spacing: 2) {
            step("minus", Branding.Copy.fewer(what), value.wrappedValue > 1) { value.wrappedValue -= 1 }
            Text("\(value.wrappedValue)").font(.system(size: 12, weight: .semibold)).monospacedDigit().frame(width: 12)
            step("plus", Branding.Copy.extra(what), (value.wrappedValue + 1) * other <= Partition.maximumSeats) {
                value.wrappedValue += 1
            }
        }
    }

    private func step(_ symbol: String, _ label: String, _ enabled: Bool, _ act: @escaping () -> Void) -> some View {
        Button(action: act) {
            Image(systemName: symbol)
                .font(.system(size: 9, weight: .bold))
                .frame(width: 22, height: 20)
                .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(Graphite.chosen))
                .contentShape(Rectangle())
        }
        .buttonStyle(.touch(.wash(6)))
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.35)
        .help(label)
        .accessibilityLabel(label)
    }
}

private struct PickerCard: View {
    let title: String
    let detail: String?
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
                    .frame(maxHeight: 104, alignment: .leading)
                    .padding(.bottom, 6)
                Text(title).font(.system(size: 13, weight: .semibold))
                if let detail {
                    Text(detail).font(.system(size: 11.5)).foregroundStyle(Graphite.soft)
                }
            }
            .lineLimit(1)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.touch(.grow))
        .disabled(shape == nil)
        .opacity(shape == nil ? 0.5 : 1)
        .onHover { hovered = $0 }
        .help(detail ?? title)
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
        .overlay(frame.strokeBorder(hovered && shape != nil ? Graphite.markLine : Graphite.line, lineWidth: 1.5))
    }

    private func box(_ rule: SeatRule) -> some View {
        let shape = RoundedRectangle(cornerRadius: 5, style: .continuous)
        return shape.fill(Graphite.window)
            .overlay(shape.strokeBorder(rule == .inUse ? Graphite.text.opacity(0.55) : Graphite.rim, lineWidth: 1.5))
            .overlay {
                if case .app(let bundleID, _) = rule, let icon = icons.icon(for: bundleID) {
                    icon.resizable().scaledToFit().frame(maxWidth: 28, maxHeight: 28).padding(3)
                } else if case .kind(let kind, _) = rule {
                    Image(systemName: kind.symbol).font(.system(size: 12)).foregroundStyle(Graphite.soft)
                }
            }
    }
}
